// The lyrics and details of the track that plays: asked for once, and again only
// when somebody wants them.

import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/track_details_loader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'player_harness.dart';

class _Library extends NullMusicService {
  int asked = 0;
  final ids = <String>[];

  @override
  Future<String?> getLyrics(String itemId) async {
    asked++;
    ids.add(itemId);
    throw StateError('no answer');
  }
}

class _Playback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());

  void _set(PlayableTrack track) {
    queue.add([track]);
    current.add(track);
  }

  @override
  void patchTrack(PlayableTrack track) {
    queue.add([for (final t in queue.value) t.id == track.id ? track : t]);
    if (current.value?.id == track.id) current.add(track);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _loader = Provider<TrackDetailsLoader>(initTrackDetails);

void main() {
  test('lyrics that failed are not asked for again by saying so', () async {
    final library = _Library();
    final playback = _Playback();
    final container = ProviderContainer(
      overrides: [
        playbackServiceProvider.overrideWithValue(playback),
        ownServerIdProvider.overrideWithValue('s'),
        ownMusicServiceProvider.overrideWithValue(library),
      ],
    );
    addTearDown(container.dispose);
    final loader = container.listen(_loader, (_, _) {}).read();

    playback._set(track('1', detailsLoaded: false));
    await pumpEventQueue();
    expect(playback.current.value!.detailsFailed, isTrue);
    expect(library.asked, 1);

    await loader.reload();
    await pumpEventQueue();
    expect(library.asked, 2);

    playback._set(track('2', detailsLoaded: false));
    await pumpEventQueue();
    expect(library.asked, 3);
  });

  test(
    'the next of a song queued twice is the one after the copy that plays',
    () async {
      final library = _Library();
      final playback = _Playback();
      final container = ProviderContainer(
        overrides: [
          playbackServiceProvider.overrideWithValue(playback),
          ownServerIdProvider.overrideWithValue('s'),
          ownMusicServiceProvider.overrideWithValue(library),
        ],
      );
      addTearDown(container.dispose);
      container.listen(_loader, (_, _) {}).read();

      playback.queue.add([
        for (final id in ['a', 'b', 'a', 'c'])
          track(id, detailsLoaded: id == 'a'),
      ]);
      playback.snapshot.add(const PlaybackSnapshot(queueIndex: 2));
      playback.current.add(playback.queue.value[2]);
      await pumpEventQueue();
      expect(library.ids, ['c']);
    },
  );
}
