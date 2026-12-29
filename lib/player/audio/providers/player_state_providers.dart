import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'player_state_providers.g.dart';

/// The single [PlaybackService], created and initialised in `main()` and
/// injected via an override here (mirrors `sharedPreferencesProvider`).
/// Reading it before the override is a programming error.
final playbackServiceProvider = Provider<PlaybackService>(
  (ref) => throw StateError('playbackServiceProvider was not overridden'),
);

/// The currently-playing track (null when nothing is loaded). Seeds with
/// the service's latest value, then follows live changes.
@Riverpod(keepAlive: true)
Stream<PlayableTrack?> currentTrack(Ref ref) =>
    ref.watch(playbackServiceProvider).current.following;

/// The full playback queue.
@Riverpod(keepAlive: true)
Stream<List<PlayableTrack>> playerQueue(Ref ref) =>
    ref.watch(playbackServiceProvider).queue.following;

/// The track left for the one before it in the queue, until it plays again:
/// where the queue goes round, the tracks alone do not say which way it went.
class LeftBackwards extends Notifier<String?> {
  @override
  String? build() => null;

  void leave(String? id) => state = id;
  void playing(String? id) {
    if (id == state) state = null;
  }
}

final leftBackwardsProvider = NotifierProvider<LeftBackwards, String?>(
  LeftBackwards.new,
);

/// The keyboard's ±10 s seek and the lyrics page read the playhead with
/// `ref.read`. Kept alive is not enough for that: riverpod pauses a provider
/// with no listener, so the shell (`AppNavigation`) listens to it.
@Riverpod(keepAlive: true)
Stream<Duration> playerPosition(Ref ref) =>
    ref.watch(playbackServiceProvider).positionStream;

/// Whether the next track is being loaded ahead, for the open player's words.
final preparingNextProvider = StreamProvider.autoDispose<bool>(
  (ref) => ref.watch(playbackServiceProvider).preparingNext,
);

/// Live engine decode and output stats (container, codec, bitrate…), polled
/// while playing, and only while this provider is alive, i.e. while the track
/// info sheet watches it. Keeping it alive would keep the once-a-second poll
/// running for the whole session.
@riverpod
class EngineStats extends _$EngineStats {
  @override
  Map<String, String> build() {
    final service = ref.watch(playbackServiceProvider);
    final subscription = service.engineStats.stream.listen(
      (stats) => state = stats,
    );
    ref.onDispose(subscription.cancel);
    // Kick an initial fetch so the panel isn't empty on first open.
    service.refreshStats();
    return service.engineStats.value;
  }
}
