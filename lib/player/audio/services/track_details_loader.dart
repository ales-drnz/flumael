import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/offline_art_service.dart';
import 'package:flumael/player/audio/services/queued_servers.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fetches the lyrics and the technical details, which are not part of the
/// queue build, for the track that becomes current and the one after it.
TrackDetailsLoader initTrackDetails(Ref ref) {
  final loader = TrackDetailsLoader._(ref);
  ref.listen(currentTrackProvider, (before, next) {
    final track = next.value;
    // It is only told that they failed: asked again at once, they would fail
    // again.
    if (track != null && track.detailsFailed && track.id == before?.value?.id) {
      return;
    }
    loader._hydrateAround(track);
  });
  return loader;
}

class TrackDetailsLoader {
  TrackDetailsLoader._(this._ref);

  final Ref _ref;

  PlaybackService get _service => _ref.read(playbackServiceProvider);

  /// Queue ids whose details are being fetched right now.
  final _hydrating = <String>{};

  /// Fetches what the queue build deliberately skipped — lyrics, and the
  /// technical details only `getItem` has — for [track], then patches it
  /// in place. Called for the current track and the one after it, so a
  /// gapless transition lands on a track that is already complete.
  Future<void> _hydrate(PlayableTrack track) async {
    if (track.detailsLoaded) return;
    // Queued before a server switch, it asks its own server: the new one
    // would answer nothing, or someone else's lyrics.
    final source = _ref.read(queuedServersProvider).serviceFor(track);
    if (track.room == null && source == null) {
      // That server is gone: they failed, and are not on their way.
      if (!track.detailsFailed) {
        _service.patchTrack(track.copyWith(detailsFailed: true));
      }
      return;
    }
    if (!_hydrating.add(track.id)) return;
    if (track.room != null) {
      // A room's track: its ids are the host's, so its lyrics come from the
      // host, and there are no technical details to fetch.
      try {
        Object? error;
        final lyrics = await _ref
            .read(roomGuestProvider.notifier)
            .lyrics(track.itemId)
            .catchError((Object e) {
              error = e;
              return null;
            });
        final live = _service.queue.value.where((t) => t.id == track.id);
        if (live.isEmpty) return;
        _service.patchTrack(
          live.first.copyWith(
            lyrics: lyrics,
            detailsLoaded: error == null,
            detailsFailed: error != null,
          ),
        );
      } finally {
        _hydrating.remove(track.id);
      }
      return;
    }
    try {
      final musicService = source!;
      final offline = track.playbackSource == offlineSource;
      final needsDetails =
          !offline &&
          (track.track.sampleRate == null || track.track.bitDepth == null);
      // Both run together; on Plex they share one `library.item`. A
      // lyrics request that fails is not "no lyrics": the entry stays
      // unloaded (the next hydration asks again) and says it failed.
      Object? lyricsError;
      final (lyrics, details) = await (
        musicService.getLyrics(track.itemId).catchError((
          Object e,
          StackTrace s,
        ) {
          lyricsError = e;
          ErrorReporter.report(e, s, source: 'player', context: 'lyrics');
          return null;
        }),
        needsDetails
            ? musicService.getItem(track.itemId).catchError((Object _) => null)
            : Future<MediaEntity?>.value(),
      ).wait;
      // Re-read: the entry may have been patched (artwork, favourite)
      // while the requests were out.
      final live = _service.queue.value.where((t) => t.id == track.id);
      final base = live.isEmpty ? null : live.first;
      if (base == null) return;
      _service.patchTrack(
        base.copyWith(
          // The full `getItem` entity replaces the list one, but the favourite
          // flag on the queue entry may be newer than the server's (toggled
          // meanwhile).
          track: details?.copyWith(
            isFavorite: base.track.isFavorite ?? details.isFavorite,
          ),
          lyrics: lyrics,
          detailsLoaded: lyricsError == null,
          detailsFailed: lyricsError != null,
        ),
      );
    } finally {
      _hydrating.remove(track.id);
    }
  }

  /// Asks again for the details of the track that is playing.
  Future<void> reload() async {
    final current = _service.current.value;
    if (current == null) return;
    _service.patchTrack(
      current.copyWith(detailsLoaded: false, detailsFailed: false),
    );
    await _hydrate(_service.current.value!);
  }

  void _hydrateAround(PlayableTrack? current) {
    if (current == null) return;
    unawaited(_hydrate(current));
    final queue = _service.queue.value;
    final i = _service.currentIndex;
    if (i >= 0 && i + 1 < queue.length) unawaited(_hydrate(queue[i + 1]));
  }
}
