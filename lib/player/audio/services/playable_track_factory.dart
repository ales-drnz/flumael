import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_loudness.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/models/playback_enums.dart';

/// What [PlayableTrackFactory.buildAll] made. `hasCurrent` is whether the track
/// asked for is the one at `index`, not another in the place of one gone.
typedef BuiltQueue = ({
  List<PlayableTrack> tracks,
  int index,
  bool hasCurrent,
  List<int>? ranks,
});

/// Turns queue entities into [PlayableTrack]s, asking the server only for
/// what playback cannot start without.
///
/// That is the stream URL and nothing else. Lyrics and the technical details
/// `library.item` adds (sample rate, bit depth) are filled in by
/// `TrackDetailsLoader` when a track becomes current
/// ([PlayableTrack.detailsLoaded]): fetched here they would be two or three
/// requests per track on Plex, all before the first note.
///
/// Pure of Riverpod and mpv so the request budget is testable.
class PlayableTrackFactory {
  PlayableTrackFactory({
    required this.service,
    required this.wifiQuality,
    required this.mobileQuality,
    required this.transcodingBitrate,
    required this.transcodingCodec,
    required this.isMobile,
    required this.isDownloaded,
    required this.localPath,
    this.savedTrack,
    this.serverId,
  });

  final MusicService service;

  /// The id of the server [service] talks to, stamped on every track
  /// ([PlayableTrack.serverId]).
  final String? serverId;

  /// The four playback settings a stream URL depends on — and only those,
  /// so the factory can be built without the settings controller (which
  /// pushes to the audio engine as a side effect of being read).
  final AudioQuality wifiQuality;
  final AudioQuality mobileQuality;
  final TranscodingBitrate transcodingBitrate;
  final AudioCodec transcodingCodec;

  /// Read once per batch by the caller: the answer is the same for every track,
  /// and each question is a platform-channel call.
  final bool isMobile;

  final Future<bool> Function(String itemId) isDownloaded;
  final Future<String> Function(String itemId) localPath;

  /// The track as its download row saved it (`DownloadService.savedTrack`). A
  /// downloaded track queued from a list entity that lacks the server's
  /// loudness (Plex lists) takes the saved row's: offline there is no `getItem`
  /// to bring it, and a transcoded download has no ReplayGain tags of its own,
  /// so it would play unnormalised.
  final Future<MediaEntity?> Function(String itemId)? savedTrack;

  /// Upper bound on tracks resolved at once. Only matters for backends that
  /// still do per-track work in `getStreamUrl` (a DB lookup on SMB/Local, a
  /// `library.item` on Plex for an entity without a stream key).
  static const concurrency = 8;

  Future<PlayableTrack> build(MediaEntity track) async {
    // For the network of now: `QueueStreams` looks again as the track opens.
    final targetBitrate = (isMobile ? mobileQuality : wifiQuality).bitrateFor(
      track.bitRate,
      transcodingBitrate,
    );

    final playSessionId =
        '${DateTime.now().millisecondsSinceEpoch}_${track.id}';

    // A downloaded track plays from disk and must not need the server: an
    // offline queue would wait on network timeouts before it started.
    if (await isDownloaded(track.id)) {
      final saved = track.hasServerLoudness || savedTrack == null
          ? null
          : await savedTrack!(track.id);
      return PlayableTrack(
        track: track.withLoudnessOf(saved),
        mediaId: await localPath(track.id),
        // No cover: `initOfflineArt` reads it when the track is about to play.
        // Here it would be a disk read per album before the first note.
        playSessionId: playSessionId,
        playbackSource: 'Offline (Cache)',
        requestedBitrate: targetBitrate,
        serverId: serverId,
      );
    }

    final url = await service.getStreamUrl(
      track.id,
      maxStreamingBitrate: targetBitrate,
      audioCodec: transcodingCodec.value,
      playSessionId: playSessionId,
      streamKey: track.streamKey,
    );
    return PlayableTrack(
      track: track,
      mediaId: url,
      playSessionId: playSessionId,
      playbackSource: 'Streaming',
      requestedBitrate: targetBitrate,
      requestedCodec: transcodingCodec.value,
      serverId: serverId,
    );
  }

  /// [build] for every track, in order, at most [concurrency] at a time. A
  /// track the library no longer has ([TrackGone]) is left out, and [index] and
  /// [ranks] (the order before a shuffle) follow those that stay. Where all of
  /// them are gone it throws.
  Future<BuiltQueue> buildAll(
    List<MediaEntity> tracks, {
    int index = 0,
    List<int>? ranks,
  }) async {
    final out = List<PlayableTrack?>.filled(tracks.length, null);
    (TrackGone, StackTrace)? gone;
    var next = 0;
    Future<void> worker() async {
      while (next < tracks.length) {
        final i = next++;
        try {
          out[i] = await build(tracks[i]);
        } on TrackGone catch (e, s) {
          gone ??= (e, s);
        }
      }
    }

    await Future.wait([
      for (var w = 0; w < concurrency && w < tracks.length; w++) worker(),
    ]);
    final there = [
      for (final (i, t) in out.indexed)
        if (t != null) i,
    ];
    if (gone case (final e, final s) when there.isEmpty) {
      Error.throwWithStackTrace(e, s);
    }
    // The first at or after the one asked for, or the last there is.
    final at = there.indexWhere((i) => i >= index);
    return (
      tracks: [for (final i in there) out[i]!],
      index: at < 0 ? there.length - 1 : at,
      hasCurrent: at >= 0 && there[at] == index,
      ranks: ranks == null || ranks.length != tracks.length
          ? null
          : [for (final i in there) ranks[i]],
    );
  }
}
