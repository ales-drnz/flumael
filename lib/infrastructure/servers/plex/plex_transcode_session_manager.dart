import 'dart:async';

import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// Owns the lifecycle of Plex audio transcode sessions.
///
/// Plex's transcoding pipeline is more delicate than a single URL
/// build: the client must
///   1. **register** a logical playback session up-front,
///   2. call `/music/:/transcode/universal/decision` lazily (when mpv
///      opens the track, or the next one ahead of its time), and
///   3. **ping** the server every ~30 s while the player is paused so
///      Plex doesn't reap the session.
///
/// This class encapsulates that whole machinery so [PlexMusicService]
/// can stay focused on its `MusicService` contract. The public surface:
///
/// | Method | When it fires |
/// | --- | --- |
/// | [register] | from `PlexMusicService.getStreamUrl` when bitrate>0 — builds the `plex-transcode://{session}` marker URL handed to mpv. |
/// | [resolve] | from the player's source resolver — turns the marker into a real `start.m3u8` / `start.mpd` URL via `/decision`. |
/// | [ping] | from the player's `QueueStreams` while paused — keeps the session warm. |
/// | [stopLeft] | from `QueueStreams`, as the player goes on — ends the sessions of the tracks it left. |
/// | [extractMarker] | static parser for `plex-transcode://…` URLs. |
/// | [buildDownloadUrl] | from `PlexMusicService.getDownloadUrl` when bitrate>0 — produces the HTTP-protocol transcoded download URL. |
///
/// The manager is **stateful**: it remembers registered sessions and
/// memoises resolved URLs so a re-open of the same marker URL doesn't
/// re-run `/decision`. A session lives as long as its track is in the
/// play queue — see [retainOnly].
class PlexTranscodeSessionManager {
  PlexTranscodeSessionManager(this._client);

  final PlexClient _client;

  /// Streaming container targeted at Plex's transcoder.
  ///
  /// `'dash'` → `start.mpd` + fMP4 segments (gapless and TCP keep-alive
  /// need the patched ffmpeg that `mpv_audio_kit` ships).
  /// `'hls'`  → `start.m3u8` + MPEG-TS segments (uses ffmpeg's built-in
  /// `http_persistent`).
  ///
  /// `MusicServiceController` pushes this from the user setting; we
  /// keep the field mutable rather than constructor-injected so
  /// toggling the setting doesn't require re-creating the manager
  /// (and dropping the pending-transcode map mid-playback).
  String preferredProtocol = 'dash';

  /// `plex-transcode://{session}` → pending entry.
  ///
  /// Entries are kept after the first resolution because mpv may re-open
  /// the same marker URL multiple times (prefetch + actual play,
  /// retries, repeat-one). Memoising the resolved URL keeps
  /// `/decision` from being hammered. Pruned by [retainOnly].
  final Map<String, _PendingTranscode> _pending = {};

  static const _markerPrefix = 'plex-transcode://';

  // ─── Registration ─────────────────────────────────────────────────

  /// Register a new transcode session for [itemId].
  ///
  /// Returns the `plex-transcode://{session}` marker URL to hand to
  /// mpv. The actual `/decision` call is deferred until mpv opens the
  /// URL — see [resolve].
  ///
  /// [bitrateKbps] is in kilobits per second. [codec] is the audio
  /// codec the user picked (`'aac'`, `'mp3'`, `'opus'`, …).
  /// [playSessionId] becomes the X-Plex-Session-Identifier; pass a
  /// distinct value per playback so Plex books each track as an
  /// independent session (avoids gapless-prefetch teardown).
  String register({
    required String itemId,
    required String partKey,
    required int bitrateKbps,
    required String codec,
    String? playSessionId,
  }) {
    final session =
        playSessionId ?? DateTime.now().millisecondsSinceEpoch.toString();
    final clientId = _client.credentials.clientIdentifier;

    _pending[session] = _PendingTranscode(
      params: <String, dynamic>{
        'path': '/library/metadata/$itemId',
        'mediaIndex': 0,
        'partIndex': 0,
        'protocol': preferredProtocol,
        'directPlay': 0,
        'directStream': 0,
        'audioCodec': codec,
        'maxAudioBitrate': bitrateKbps,
        'musicBitrate': bitrateKbps,
        'session': session,
        'X-Plex-Client-Identifier': clientId,
        'X-Plex-Session-Identifier': session,
      },
      fallbackUrl:
          '${_client.baseUrl}$partKey?download=0&X-Plex-Token=${_client.token}',
    );
    return '$_markerPrefix$session';
  }

  // ─── Lazy resolution ──────────────────────────────────────────────

  /// Turn a `plex-transcode://{session}` marker URL into a real HLS or
  /// DASH manifest URL, or `null` if the session is unknown.
  ///
  /// The player asks when it opens the track, and ahead of that for the
  /// next one, so two sessions can be live at once: each track has its own
  /// session identifier, and [ping] keeps both warm. Calls that overlap
  /// share one `/decision`.
  ///
  /// What the server decided is memoised, so that mpv can re-open the same
  /// marker without asking again. With [isRetry] the last URL did not open:
  /// the track gets a new Plex session, and so a new URL.
  ///
  /// Throws when the server could not be reached: the player waits for the
  /// network and asks again. Any other failure plays the original file, for
  /// this open alone.
  Future<String?> resolve(String markerUrl, {bool isRetry = false}) async {
    final session = markerUrl.replaceFirst(_markerPrefix, '');
    final pending = _pending[session];
    if (pending == null) {
      debugPrint(
        'PlexTranscodeSessionManager: no pending session for $session',
      );
      return null;
    }

    if (isRetry) pending.renewSession();
    pending.givenAt = DateTime.now();

    final cached = pending.resolved;
    if (cached != null) {
      debugPrint(
        'PlexTranscodeSessionManager: reusing cached resolution for $session',
      );
      return cached;
    }

    final running = pending.deciding;
    if (running != null) return running;
    final decision = _decide(pending);
    pending.deciding = decision;
    try {
      return await decision;
    } finally {
      if (identical(pending.deciding, decision)) pending.deciding = null;
    }
  }

  /// Asks the server for [pending]'s stream, and memoises its answer unless
  /// a retry gave the track another session meanwhile.
  Future<String> _decide(_PendingTranscode pending) async {
    // A copy: a retry can renew the session while the server is asked.
    final params = Map.of(pending.params);
    final session = params['session'] as String;
    final fallbackUrl = pending.fallbackUrl;
    final codec = params['audioCodec'] as String? ?? 'aac';
    final token = _client.token ?? '';

    // Override the global X-Plex-Client-Profile-Extra with the codec
    // the user actually selected. Without this, Plex always picks the
    // first codec in the global profile list (AAC), ignoring the
    // audioCodec query parameter.
    //
    // maxAudioBitrate in the query params is ignored by Plex for the
    // music profile — bitrate must be enforced via add-limitation in
    // the profile.
    final bitrateKbps = params['maxAudioBitrate'] as int?;
    final bitrateLimit = bitrateKbps != null
        ? '+add-limitation(scope=musicCodec&scopeName=$codec'
              '&type=upperBound&name=audio.bitrate&value=$bitrateKbps'
              '&isRequired=false&reason=)'
        : '';
    // The one the track was queued with: the setting may have changed since.
    final isHls = params['protocol'] == 'hls';
    final protocolParam = isHls ? 'hls' : 'dash';
    final containerParam = isHls ? 'mpegts' : 'mp4';
    final manifestExt = isHls ? 'm3u8' : 'mpd';

    final profileHeaders = <String, String>{
      'X-Plex-Client-Profile-Extra':
          'add-transcode-target(type=musicProfile&context=streaming'
          '&protocol=$protocolParam&container=$containerParam'
          '&audioCodec=$codec)$bitrateLimit',
    };

    try {
      // 1. Call /decision via the typed sub-API on dart_plex.
      final decision = await _client.streaming.decisionUniversal(
        params: params,
        extraHeaders: profileHeaders,
      );

      if (!decision.isPlayable) {
        debugPrint(
          'PlexTranscodeSessionManager: decision=${decision.code}'
          ' for session $session, falling back to direct play.',
        );
        pending.memoise(session, fallbackUrl);
        return fallbackUrl;
      }

      // 2. Build the manifest URL (start.mpd for DASH, start.m3u8 for
      //    HLS). Token and profile are embedded in the query string so
      //    they reach ffmpeg/lavf, which opens the manifest directly
      //    and does not inherit http-header-fields set for the
      //    entry. Plex requires X-Plex-Client-Profile-Extra here too —
      //    it uses it to select the correct output codec/container
      //    for the stream.
      final profileValue =
          'add-transcode-target(type=musicProfile&context=streaming'
          '&protocol=$protocolParam&container=$containerParam'
          '&audioCodec=$codec)$bitrateLimit';
      final queryString = params.entries
          .map(
            (e) =>
                '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value.toString())}',
          )
          .join('&');
      // Include all X-Plex-* device/platform headers as query params
      // so that ffmpeg/lavf (which opens the HLS URL directly) carries
      // the same client identity as the `dart_plex` call that made the
      // /decision request. Without these, Plex cannot find a matching
      // client profile and returns 400: "Unable to find client profile
      // for device".
      final creds = _client.credentials;
      final manifestUrl =
          '${_client.baseUrl}/music/:/transcode/universal/start.$manifestExt?$queryString'
          '&X-Plex-Token=${Uri.encodeQueryComponent(token)}'
          '&X-Plex-Client-Profile-Extra=${Uri.encodeQueryComponent(profileValue)}'
          '&X-Plex-Platform=${Uri.encodeQueryComponent(creds.platform)}'
          '&X-Plex-Device=${Uri.encodeQueryComponent(creds.deviceName)}'
          '&X-Plex-Device-Name=${Uri.encodeQueryComponent(creds.deviceName)}'
          '&X-Plex-Product=${Uri.encodeQueryComponent(creds.product)}'
          '&X-Plex-Version=${Uri.encodeQueryComponent(creds.version)}';

      debugPrint(
        'PlexTranscodeSessionManager: resolved transcode session $session'
        ' (decision=${decision.code})',
      );

      pending.memoise(session, manifestUrl);
      return manifestUrl;
    } catch (e, s) {
      if (isNetworkFailure(e)) rethrow;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'plex',
        key: 'transcode-decision',
        context: 'resolving transcode session $session',
      );
      // The server answered with an error: degrade to direct play. It uses
      // the existing token; if that has expired the HTTP request fails with
      // a clear error instead of "no protocol handler". Not memoised, since
      // the next open may get a decision.
      return fallbackUrl;
    }
  }

  // ─── Heartbeat ────────────────────────────────────────────────────

  /// Ping an active Plex transcode session to keep it alive.
  ///
  /// Plex reaps transcode sessions that have been stagnant for ~2
  /// minutes (no segment fetches). When a user pauses playback, or
  /// the app idles in the background, mpv's HLS demuxer stops
  /// fetching segments — nothing keeps the session warm. Once Plex
  /// reaps it, any subsequent fetch (e.g., a seek into a non-cached
  /// part of the track) returns HTTP 404 for every segment, and the
  /// player ends up skipping the track. The ping keeps the session
  /// alive without depending on playback activity.
  ///
  /// Accepts the **marker** session ID (the suffix after
  /// `plex-transcode://`). Looks up the actually-registered Plex
  /// session ID inside [_pending] so the ping always targets the live
  /// session.
  Future<void> ping(String markerSessionId, {DateTime? now}) async {
    if (_client.baseUrl == null || markerSessionId.isEmpty) return;
    final pending = _pending[markerSessionId];
    final plexSessionId =
        pending?.params['session'] as String? ?? markerSessionId;
    try {
      await _client.streaming.pingUniversal(session: plexSessionId);
    } on PlexException catch (e) {
      // Plex closed it, as it does with one nobody asked about for two minutes:
      // a phone that slept. The next open starts another.
      if (e.isNotFound) pending?.sessionGone(plexSessionId, now: now);
    } catch (_) {
      // Silent failure — the next tick will retry. Logging every miss
      // would spam the console during transient network hiccups.
    }
  }

  // ─── The end of a session ─────────────────────────────────────────

  /// How long a session just given to the player is left alone, whatever is
  /// said of it: the player may open it before its queue says so, and Plex
  /// knows a DASH one only from its first segment.
  static const openingGrace = Duration(seconds: 30);

  /// Ends on the server the sessions that the player opened and left, all but
  /// those of [inUse] (marker session ids). One left open can make Plex ignore
  /// the bitrate asked for the next. A track played again gets a new one.
  void stopLeft(Set<String> inUse, {DateTime? now}) {
    for (final MapEntry(key: marker, value: entry) in _pending.entries) {
      if (inUse.contains(marker) || entry.isOpening(now)) continue;
      if (!entry.hasSession) continue;
      unawaited(_stop(entry.params['session'] as String));
      entry.renewSession();
    }
  }

  Future<void> _stop(String session) async {
    try {
      await _client.streaming.stopUniversal(session: session);
    } catch (_) {
      // Best effort: Plex closes by itself one that nobody asks about.
    }
  }

  // ─── Marker URL parser ────────────────────────────────────────────

  /// Extract the marker session ID from a `plex-transcode://…` URL,
  /// or return `null` if [url] is not a Plex transcode marker.
  static String? extractMarker(String url) {
    if (!url.startsWith(_markerPrefix)) return null;
    final sid = url.substring(_markerPrefix.length);
    return sid.isEmpty ? null : sid;
  }

  // ─── Transcoded downloads ─────────────────────────────────────────

  /// Build a transcoded-download URL via `/decision`.
  ///
  /// Returns `(url, extension)`. Falls back to ([directFallbackUrl],
  /// [directFallbackExt]) on `/decision` refusal or any error — the
  /// caller treats both branches the same way.
  ///
  /// [bitrateKbps] is in kbps. [codec] is the requested output codec.
  Future<(String url, String extension)> buildDownloadUrl({
    required String itemId,
    required int bitrateKbps,
    required String codec,
    required String directFallbackUrl,
    required String directFallbackExt,
  }) async {
    if (_client.baseUrl == null || _client.token == null) {
      return (directFallbackUrl, directFallbackExt);
    }

    final session = 'dl-$itemId-${DateTime.now().millisecondsSinceEpoch}';
    final clientId = _client.credentials.clientIdentifier;
    final token = _client.token ?? '';

    // Map codec → Plex container name (for the profile) and URL
    // extension. AAC uses 'adts' not 'mp4' — the segment muxer Plex
    // uses internally requires a non-seekable-friendly container; MP4
    // needs seekable output and fails with "muxer does not support
    // non seekable output". ADTS is a raw AAC stream format that
    // works fine with the segment muxer.
    final (plexContainer, urlExt) = switch (codec) {
      'mp3' => ('mp3', 'mp3'),
      'aac' => ('adts', 'aac'),
      'opus' => ('ogg', 'ogg'),
      _ => ('mp3', 'mp3'),
    };

    // Bitrate must be enforced via add-limitation — maxAudioBitrate in
    // query params alone is ignored by Plex for the music profile
    // (same as streaming).
    final bitrateLimit =
        '+add-limitation(scope=musicCodec&scopeName=$codec'
        '&type=upperBound&name=audio.bitrate&value=$bitrateKbps'
        '&isRequired=false&reason=)';
    // replace=true instructs Plex to replace any existing (type,
    // context, protocol) target instead of failing with "music
    // transcode target already exists for streaming http".
    final downloadPlatform = _client.credentials.platform;
    final profileValue =
        'add-transcode-target(type=musicProfile&context=streaming'
        '&protocol=http&container=$plexContainer&audioCodec=$codec'
        '&replace=true)'
        '$bitrateLimit';

    final params = <String, dynamic>{
      'path': '/library/metadata/$itemId',
      'mediaIndex': 0,
      'partIndex': 0,
      'protocol': 'http',
      'directPlay': 0,
      'directStream': 0,
      'audioCodec': codec,
      'maxAudioBitrate': bitrateKbps,
      'musicBitrate': bitrateKbps,
      'session': session,
      'X-Plex-Client-Identifier': clientId,
    };

    // Pre-initialise the transcode session via /decision.
    //
    // The answer may name another container when the client's profile already
    // has an http target; it is ignored, and the URL below always uses
    // urlExt (derived from the requested codec).
    try {
      final decision = await _client.streaming.decisionUniversal(
        params: params,
        extraHeaders: {'X-Plex-Client-Profile-Extra': profileValue},
      );
      if (!decision.isPlayable) {
        debugPrint(
          'PlexTranscodeSessionManager: download decision=${decision.code}'
          ' for $itemId, falling back to direct download.',
        );
        return (directFallbackUrl, directFallbackExt);
      }
    } catch (e, s) {
      // Out of reach, or busy: the download waits. The original in its place
      // would be many times what was asked for.
      if (isNetworkFailure(e) || isServerError(e) || isRequestCancelled(e)) {
        rethrow;
      }
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'plex',
        key: 'download-decision',
        context: 'download decision for $itemId (falling back to direct)',
      );
      return (directFallbackUrl, directFallbackExt);
    }

    // Build the transcoded download URL. All X-Plex-* headers are
    // embedded as query params, because `DownloadTransfer` opens the URL
    // with a plain HttpClient that sends none.
    final queryString = params.entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}='
              '${Uri.encodeQueryComponent(e.value.toString())}',
        )
        .join('&');

    final creds = _client.credentials;
    final url =
        '${_client.baseUrl}/music/:/transcode/universal/start.$urlExt'
        '?$queryString'
        '&X-Plex-Token=${Uri.encodeQueryComponent(token)}'
        '&X-Plex-Client-Profile-Extra=${Uri.encodeQueryComponent(profileValue)}'
        '&X-Plex-Platform=${Uri.encodeQueryComponent(downloadPlatform)}'
        '&X-Plex-Device=${Uri.encodeQueryComponent(creds.deviceName)}'
        '&X-Plex-Device-Name=${Uri.encodeQueryComponent(creds.deviceName)}'
        '&X-Plex-Product=${Uri.encodeQueryComponent(creds.product)}'
        '&X-Plex-Version=${Uri.encodeQueryComponent(creds.version)}';

    debugPrint(
      'PlexTranscodeSessionManager: transcoded download for $itemId'
      ' ($codec @ ${bitrateKbps}kbps → start.$urlExt)',
    );
    return (url, urlExt);
  }

  /// Drop every pending session (e.g. on logout).
  void clear() {
    _pending.clear();
  }

  /// How long a fresh registration survives [retainOnly] without being in
  /// the queue it was given. A queue is published only once every track
  /// in it has been registered, so while one queue build is still in
  /// flight another, older queue can land first; its prune must not take
  /// the newer build's sessions with it.
  static const registrationGrace = Duration(minutes: 2);

  /// Forgets every session that is neither in [queuedSessions] (marker
  /// session ids, as [extractMarker] returns them) nor younger than
  /// [registrationGrace].
  ///
  /// What is queued decides, not a cap on the number of entries: a cap would
  /// evict sessions still queued in a long transcoded queue, [resolve] would
  /// return null for them, and mpv would be left to open a
  /// `plex-transcode://` URL it has no handler for.
  void retainOnly(Set<String> queuedSessions, {DateTime? now}) {
    final cutoff = (now ?? DateTime.now()).subtract(registrationGrace);
    _pending.removeWhere((session, entry) {
      if (queuedSessions.contains(session) ||
          !entry.registeredAt.isBefore(cutoff)) {
        return false;
      }
      if (entry.hasSession) {
        unawaited(_stop(entry.params['session'] as String));
      }
      return true;
    });
  }

  /// Number of live sessions. For tests.
  @visibleForTesting
  int get sessionCount => _pending.length;
}

/// Holds the parameters needed to lazily resolve a
/// `plex-transcode://session` URL into a real manifest URL.
///
/// [resolved] is what the server decided, kept so that mpv can re-open the
/// same custom URL (prefetch, then play, or repeat-one) without re-running
/// `/decision`. [deciding] is the request under way for it.
class _PendingTranscode {
  _PendingTranscode({required this.params, required this.fallbackUrl})
    : registeredAt = DateTime.now();

  final DateTime registeredAt;
  final Map<String, dynamic> params;
  final String fallbackUrl;
  String? resolved;
  Future<String>? deciding;
  int _renewals = 0;

  /// When the player was last given the address.
  DateTime? givenAt;

  bool isOpening([DateTime? now]) =>
      givenAt != null &&
      (now ?? DateTime.now()).difference(givenAt!) <
          PlexTranscodeSessionManager.openingGrace;

  /// Whether the server was asked for one: not for a track never opened, nor
  /// for one that plays the original.
  bool get hasSession => resolved != null && resolved != fallbackUrl;

  /// Keeps [url] as the decision, while [session] is still the one in use.
  void memoise(String session, String url) {
    if (params['session'] == session) resolved = url;
  }

  /// The server has no [session] any more.
  void sessionGone(String session, {DateTime? now}) {
    if (params['session'] != session || isOpening(now)) return;
    if (hasSession) renewSession();
  }

  /// Starts over with a new Plex session. The marker stays the same.
  void renewSession() {
    final first = (params['session'] as String).split('~').first;
    final session = '$first~${++_renewals}';
    params['session'] = session;
    params['X-Plex-Session-Identifier'] = session;
    resolved = null;
    deciding = null;
  }
}
