import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/plex/plex_transcode_session_manager.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/offline_art_service.dart';
import 'package:flumael/player/audio/services/queued_servers.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The bitrate cap and the codec a track streams at.
typedef StreamQuality = ({int? bitrate, String codec});

/// Gives the player the stream of each queued track as it opens it.
///
/// An entry keeps the URL it was queued with, which is its identity. What is
/// opened can be another: the quality is that of the network in use **when
/// the track opens**, not when the queue was built. A Plex transcode is a
/// marker (`plex-transcode://`), turned here into its stream; its session is
/// kept alive while the track is queued.
class QueueStreams {
  QueueStreams({
    required PlaybackService service,
    required MusicService? Function(PlayableTrack track) serviceFor,
    required Iterable<MusicService> Function() services,
    required Future<StreamQuality> Function(MediaEntity track) quality,
  }) : _service = service,
       _serviceFor = serviceFor,
       _services = services,
       _quality = quality;

  final PlaybackService _service;
  final MusicService? Function(PlayableTrack) _serviceFor;
  final Iterable<MusicService> Function() _services;
  final Future<StreamQuality> Function(MediaEntity) _quality;

  /// What each entry opens with, by id, once it is not the URL it was queued
  /// with or that was found out.
  final _opened = <String, ({int? bitrate, String url})>{};

  /// How long the kind of network is waited for: the track that plays has
  /// only its buffer meanwhile.
  static const _qualityWait = Duration(seconds: 2);

  PlayableTrack? _entry(String id) {
    for (final t in _service.queue.value) {
      if (t.id == id) return t;
    }
    return null;
  }

  static TranscodeSessionOwner? _sessions(MusicService? service) {
    final Object? owner = service;
    return owner is TranscodeSessionOwner ? owner : null;
  }

  /// The stream of the entry queued as [url]; null when that is what opens.
  Future<String?> resolve(String url, {required bool isRetry}) async {
    final stream = await _stream(url, isRetry: isRetry);
    // Read after: a download whose file is gone streams from now on.
    final track = _entry(url);
    final Object? server = track == null ? null : _serviceFor(track);
    if (track?.playbackSource == offlineSource || server is! StreamingServer) {
      return stream;
    }
    // The server may be at another address since, or have another session.
    final now = await server.openable(stream ?? url, again: isRetry);
    return now == url ? stream : now;
  }

  Future<String?> _stream(String url, {required bool isRetry}) async {
    final track = _entry(url);
    if (track == null) return null;
    final service = _serviceFor(track);
    if (track.playbackSource == offlineSource) {
      return service == null || track.room != null || await File(url).exists()
          ? null
          : await _instead(service, track);
    }
    final Object? library = service;
    if (service == null || library is IndexedLibrary) return null;

    var now = _opened[url] ?? (bitrate: track.requestedBitrate, url: url);
    final wanted = await _quality(track.track).timeout(
      _qualityWait,
      onTimeout: () =>
          (bitrate: now.bitrate, codec: track.requestedCodec ?? 'aac'),
    );
    if (wanted.bitrate != now.bitrate) {
      now = await _ask(service, track, wanted) ?? now;
    }
    final sessions = _sessions(service);
    if (PlexTranscodeSessionManager.extractMarker(now.url) != null) {
      final stream = await sessions?.transcodes.resolve(
        now.url,
        isRetry: isRetry,
      );
      if (stream != null) return stream;
      // The session was of a connection that has been replaced since.
      final again = await _ask(service, track, wanted);
      if (again == null) return null;
      if (PlexTranscodeSessionManager.extractMarker(again.url) == null) {
        return again.url;
      }
      return sessions?.transcodes.resolve(again.url);
    }
    // Said also when it is the entry's own: it may have opened with another.
    return _opened.containsKey(url) ? now.url : null;
  }

  /// The stream of a downloaded [track] whose file is gone, let go by the limit
  /// or by hand after it was queued: from its server, as if it had never been
  /// here. Null when there is none, and the entry fails.
  Future<String?> _instead(MusicService service, PlayableTrack track) async {
    final wanted = await _quality(track.track).timeout(
      _qualityWait,
      onTimeout: () => (bitrate: track.requestedBitrate, codec: 'aac'),
    );
    final now = await _ask(service, track, wanted);
    if (now == null) return null;
    final live = _entry(track.id);
    if (live != null) {
      _service.patchTrack(live.copyWith(playbackSource: 'Streaming'));
    }
    if (PlexTranscodeSessionManager.extractMarker(now.url) == null) {
      return now.url;
    }
    return _sessions(service)?.transcodes.resolve(now.url);
  }

  /// Asks [service] for [track]'s stream at [quality], and shows it on the
  /// entry. Null when there is none.
  Future<({int? bitrate, String url})?> _ask(
    MusicService service,
    PlayableTrack track,
    StreamQuality quality,
  ) async {
    final url = await service.getStreamUrl(
      track.itemId,
      maxStreamingBitrate: quality.bitrate,
      audioCodec: quality.codec,
      playSessionId: track.playSessionId,
      streamKey: track.track.streamKey,
    );
    if (url.isEmpty) return null;
    final opened = _opened[track.id] = (bitrate: quality.bitrate, url: url);
    // Read again: its lyrics may have come during the wait.
    final live = _entry(track.id);
    if (live != null) {
      _service.patchTrack(
        live.copyWith(
          requestedBitrate: quality.bitrate,
          requestedCodec: quality.codec,
        ),
      );
    }
    return opened;
  }

  String? _marker(PlayableTrack track) =>
      PlexTranscodeSessionManager.extractMarker(
        _opened[track.id]?.url ?? track.id,
      );

  /// A transcode session lives exactly as long as its track is queued.
  void retainQueued() {
    final queue = _service.queue.value;
    if (_opened.isNotEmpty) {
      final ids = {for (final t in queue) t.id};
      _opened.removeWhere((id, _) => !ids.contains(id));
    }
    final markers = {for (final t in queue) ?_marker(t)};
    for (final service in _services()) {
      _sessions(service)?.transcodes.retainOnly(markers);
    }
  }

  /// Ends the sessions of the tracks that the player left: all but the one it
  /// is on and the one it goes to next, which is the first after the last.
  void stopLeft() {
    final queue = _service.queue.value;
    final at = _service.currentIndex;
    if (at < 0) return;
    final inUse = {
      ?_marker(queue[at]),
      ?_marker(queue[(at + 1) % queue.length]),
    };
    for (final service in _services()) {
      _sessions(service)?.transcodes.stopLeft(inUse);
    }
  }

  /// Keeps the sessions of the track playing and of the next one alive: Plex
  /// drops one that nobody read for about two minutes, a pause included.
  void ping() {
    final at = _service.currentIndex;
    if (at < 0) return;
    for (final track in _service.queue.value.skip(at).take(2)) {
      final marker = _marker(track);
      if (marker == null) continue;
      final sessions = _sessions(_serviceFor(track));
      if (sessions != null) unawaited(sessions.transcodes.ping(marker));
    }
  }
}

/// Follows the queue for as long as [ref] lives.
void initQueueStreams(Ref ref) {
  final service = ref.read(playbackServiceProvider);
  final servers = ref.read(queuedServersProvider);
  final streams = QueueStreams(
    service: service,
    serviceFor: servers.serviceFor,
    services: () => servers.all,
    quality: (track) async {
      final settings = ref.read(playbackSettingsControllerProvider);
      final wifi = settings.wifiQuality.bitrateFor(
        track.bitRate,
        settings.transcodingBitrate,
      );
      final mobile = settings.mobileQuality.bitrateFor(
        track.bitRate,
        settings.transcodingBitrate,
      );
      return (
        // The system is asked only when its answer counts.
        bitrate: wifi != mobile && await isOnMobileData() ? mobile : wifi,
        codec: settings.transcodingCodec.value,
      );
    },
  );
  service.setStreamResolver(streams.resolve);
  final queueSub = service.queue.stream.listen((_) => streams.retainQueued());
  final trackSub = service.current.stream.listen((_) => streams.stopLeft());
  final pings = Timer.periodic(
    const Duration(seconds: 20),
    (_) => streams
      ..ping()
      ..stopLeft(),
  );
  ref.onDispose(() {
    unawaited(queueSub.cancel());
    unawaited(trackSub.cancel());
    pings.cancel();
  });
}
