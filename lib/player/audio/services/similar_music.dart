import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/models/playback_prefs.dart';
import 'package:flumael/player/providers/sleep_timer_provider.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether music like the last song goes on after the queue. Off until turned
/// on.
final similarMusicProvider = NotifierProvider<SimilarMusic, bool>(
  SimilarMusic.new,
);

class SimilarMusic extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(sharedPreferencesProvider).getBool(PlaybackPrefs.similarMusic) ??
      false;

  Future<void> set({required bool on}) async {
    state = on;
    await ref
        .read(sharedPreferencesProvider)
        .setBool(PlaybackPrefs.similarMusic, on);
  }
}

/// So many songs are added at a time: once the last of them starts, more.
const int similarMusicCount = 20;

/// Asks the server for music like the last song of the queue as that song
/// starts, and gives it to [add], which says whether it was still wanted. What
/// the server cannot answer is asked again after [retry], while the song is still
/// the last.
void initSimilarMusic(
  Ref ref,
  Future<bool> Function(
    List<MediaEntity> tracks, {
    required bool Function() stillWanted,
  })
  add, {
  Duration retry = const Duration(seconds: 30),
}) {
  final service = ref.read(playbackServiceProvider);

  /// The last song music was asked for.
  PlayableTrack? asked;
  Timer? again;

  /// The song that plays, where nothing comes after it and more is wanted.
  PlayableTrack? last() {
    final now = service.snapshot.value;
    final track = service.current.value;
    if (track == null ||
        !now.playWhenReady ||
        now.hasNext ||
        now.repeatMode != TrackRepeatMode.off ||
        !ref.read(similarMusicProvider) ||
        // The music is to stop with this song.
        (ref.read(sleepTimerProvider)?.atEnd ?? false) ||
        // The queue is the host's.
        ref.read(roomControlsProvider).guest ||
        !track.isFromOwnServer(ref.read(ownServerIdProvider)) ||
        !ref.read(ownMusicServiceProvider).capabilities.radio) {
      return null;
    }
    return track;
  }

  Future<void> look() async {
    final track = last();
    // Details that arrive later make it another object, not another song.
    if (track == null || track.id == asked?.id) return;
    asked = track;
    bool stillWanted() => ref.mounted && last()?.id == track.id;
    // Paused meanwhile: it is asked again when the song goes on.
    void forget() {
      if (identical(asked, track)) asked = null;
    }

    try {
      final found = await ref
          .read(ownMusicServiceProvider)
          .getRadio(track.track);
      if (!stillWanted()) return forget();
      final here = {for (final t in service.queue.value) t.itemId};
      final fresh = [
        for (final t in found)
          if (here.add(t.id)) t,
      ];
      if (fresh.isEmpty) return;
      final added = await add(
        fresh.take(similarMusicCount).toList(),
        stillWanted: stillWanted,
      );
      if (!added) forget();
    } catch (e, s) {
      if (!isRequestCancelled(e) && !isNetworkFailure(e)) {
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'player',
          key: 'similar-music',
          context: 'going on with similar music',
        );
      }
      if (!ref.mounted) return;
      again?.cancel();
      again = Timer(retry, () {
        asked = null;
        unawaited(look());
      });
    }
  }

  void changed() {
    // Another song: the same one may be the last again later.
    if (service.current.value?.id != asked?.id) {
      asked = null;
      again?.cancel();
    }
    unawaited(look());
  }

  final subs = [
    service.current.stream.listen((_) => changed()),
    service.snapshot.stream.listen((_) => changed()),
  ];
  ref
    ..listen(similarMusicProvider, (_, _) => changed())
    ..listen(sleepTimerProvider, (_, _) => changed())
    ..onDispose(() {
      again?.cancel();
      for (final sub in subs) {
        unawaited(sub.cancel());
      }
    });
}
