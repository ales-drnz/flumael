import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/storage/file_use.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `PlayableTrack.playbackSource` of a downloaded track. It is compared and
/// saved, never translated.
const offlineSource = 'Offline (Cache)';

/// Gives a downloaded track its cover when it becomes current (or next),
/// never at queue build: that is one disk read per album before the first
/// note.
void initOfflineArt(Ref ref) {
  final art = _OfflineArt(ref);
  ref.listen(currentTrackProvider, (_, next) => art.attachAround(next.value));
}

class _OfflineArt {
  _OfflineArt(this._ref);

  final Ref _ref;

  // Covers by server and album (or track, for one without). Shared
  // reference across tracks of the same album so Flutter's image cache
  // recognises the identical Uint8List and skips re-decode + fade. Read
  // only for the track playing and the next one ([attachAround]), so
  // a handful of entries covers an album change both ways.
  static const _cacheMaxSize = 8;
  final _cache = <(String?, String), Uint8List>{};
  final _loading = <(String?, String), Future<Uint8List?>>{};

  PlaybackService get _service => _ref.read(playbackServiceProvider);

  Future<Uint8List?> _loadArtworkBytes(
    DownloadService downloadService,
    String trackId,
    (String?, String) albumKey,
  ) {
    final cached = _cache[albumKey];
    if (cached != null) return Future.value(cached);
    return _loading.putIfAbsent(albumKey, () async {
      final bytes = await downloadService.readOfflineArtwork(trackId);
      if (bytes != null) {
        if (_cache.length >= _cacheMaxSize) {
          _cache.remove(_cache.keys.first);
        }
        _cache[albumKey] = bytes;
      }
      unawaited(_loading.remove(albumKey));
      return bytes;
    });
  }

  /// The entry whose play was recorded: it is given again as its lyrics and
  /// its cover come.
  String? _playing;

  void attachAround(PlayableTrack? current) {
    if (current == null) return;
    unawaited(_attach(current, current: true));
    _playing = current.id;
    final queue = _service.queue.value;
    final i = _service.currentIndex;
    if (i >= 0 && i + 1 < queue.length) {
      unawaited(_attach(queue[i + 1], current: false));
    }
  }

  /// Gives a downloaded track its cover once it is about to be heard: the
  /// bytes the player surfaces draw, and — for the one playing — the cover
  /// file as `artUri`, which the OS media session shows (the
  /// controller's artUri patch fetches from the server, which an offline
  /// track must not need). Also records that the download was played: of the
  /// songs the app saved by itself, the least recently played goes first.
  Future<void> _attach(PlayableTrack track, {required bool current}) async {
    if (track.playbackSource != offlineSource || track.room != null) return;
    if (current && _playing != track.id) {
      unawaited(recordPlay(track.mediaId));
    }
    final serverId = _ref.read(ownServerIdProvider);
    if (!track.isFromOwnServer(serverId)) return;
    final needsUri = current && track.artUri == null;
    if (track.artworkBytes != null && !needsUri) return;
    try {
      final downloads = _ref.read(downloadServiceProvider.notifier);
      final bytes =
          track.artworkBytes ??
          await _loadArtworkBytes(downloads, track.itemId, (
            serverId,
            track.track.albumId ?? track.itemId,
          ));
      final coverPath = needsUri
          ? await downloads.offlineCoverPathFor(track.itemId)
          : null;
      if (bytes == null && coverPath == null) return;
      // Re-read: the entry may have been patched (lyrics, favourite) while
      // the cover was read, or have left the queue.
      final live = _service.queue.value.where((t) => t.id == track.id);
      if (live.isEmpty) return;
      final base = live.first;
      _service.patchTrack(
        base.copyWith(
          artworkBytes: bytes,
          artUri:
              base.artUri ?? (coverPath == null ? null : Uri.file(coverPath)),
        ),
      );
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'player', context: 'offline cover');
    }
  }
}
