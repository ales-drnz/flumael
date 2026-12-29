// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'player_state_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The currently-playing track (null when nothing is loaded). Seeds with
/// the service's latest value, then follows live changes.

@ProviderFor(currentTrack)
final currentTrackProvider = CurrentTrackProvider._();

/// The currently-playing track (null when nothing is loaded). Seeds with
/// the service's latest value, then follows live changes.

final class CurrentTrackProvider
    extends
        $FunctionalProvider<
          AsyncValue<PlayableTrack?>,
          PlayableTrack?,
          Stream<PlayableTrack?>
        >
    with $FutureModifier<PlayableTrack?>, $StreamProvider<PlayableTrack?> {
  /// The currently-playing track (null when nothing is loaded). Seeds with
  /// the service's latest value, then follows live changes.
  CurrentTrackProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentTrackProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentTrackHash();

  @$internal
  @override
  $StreamProviderElement<PlayableTrack?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<PlayableTrack?> create(Ref ref) {
    return currentTrack(ref);
  }
}

String _$currentTrackHash() => r'd82c7fa7cd184109f541ec6f06d4333e8a45f106';

/// The full playback queue.

@ProviderFor(playerQueue)
final playerQueueProvider = PlayerQueueProvider._();

/// The full playback queue.

final class PlayerQueueProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<PlayableTrack>>,
          List<PlayableTrack>,
          Stream<List<PlayableTrack>>
        >
    with
        $FutureModifier<List<PlayableTrack>>,
        $StreamProvider<List<PlayableTrack>> {
  /// The full playback queue.
  PlayerQueueProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playerQueueProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playerQueueHash();

  @$internal
  @override
  $StreamProviderElement<List<PlayableTrack>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<PlayableTrack>> create(Ref ref) {
    return playerQueue(ref);
  }
}

String _$playerQueueHash() => r'8bfe096b7344923e32500e7036adcef34ad7e03e';

/// The keyboard's ±10 s seek and the lyrics page read the playhead with
/// `ref.read`. Kept alive is not enough for that: riverpod pauses a provider
/// with no listener, so the shell (`AppNavigation`) listens to it.

@ProviderFor(playerPosition)
final playerPositionProvider = PlayerPositionProvider._();

/// The keyboard's ±10 s seek and the lyrics page read the playhead with
/// `ref.read`. Kept alive is not enough for that: riverpod pauses a provider
/// with no listener, so the shell (`AppNavigation`) listens to it.

final class PlayerPositionProvider
    extends
        $FunctionalProvider<AsyncValue<Duration>, Duration, Stream<Duration>>
    with $FutureModifier<Duration>, $StreamProvider<Duration> {
  /// The keyboard's ±10 s seek and the lyrics page read the playhead with
  /// `ref.read`. Kept alive is not enough for that: riverpod pauses a provider
  /// with no listener, so the shell (`AppNavigation`) listens to it.
  PlayerPositionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playerPositionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playerPositionHash();

  @$internal
  @override
  $StreamProviderElement<Duration> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<Duration> create(Ref ref) {
    return playerPosition(ref);
  }
}

String _$playerPositionHash() => r'd8fbc5b98474734e41ceb376acb2af6c2b7f48e9';

/// Live engine decode and output stats (container, codec, bitrate…), polled
/// while playing, and only while this provider is alive, i.e. while the track
/// info sheet watches it. Keeping it alive would keep the once-a-second poll
/// running for the whole session.

@ProviderFor(EngineStats)
final engineStatsProvider = EngineStatsProvider._();

/// Live engine decode and output stats (container, codec, bitrate…), polled
/// while playing, and only while this provider is alive, i.e. while the track
/// info sheet watches it. Keeping it alive would keep the once-a-second poll
/// running for the whole session.
final class EngineStatsProvider
    extends $NotifierProvider<EngineStats, Map<String, String>> {
  /// Live engine decode and output stats (container, codec, bitrate…), polled
  /// while playing, and only while this provider is alive, i.e. while the track
  /// info sheet watches it. Keeping it alive would keep the once-a-second poll
  /// running for the whole session.
  EngineStatsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'engineStatsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$engineStatsHash();

  @$internal
  @override
  EngineStats create() => EngineStats();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, String>>(value),
    );
  }
}

String _$engineStatsHash() => r'e4fbbf31e34c1601db74c252f68603bc176c9245';

/// Live engine decode and output stats (container, codec, bitrate…), polled
/// while playing, and only while this provider is alive, i.e. while the track
/// info sheet watches it. Keeping it alive would keep the once-a-second poll
/// running for the whole session.

abstract class _$EngineStats extends $Notifier<Map<String, String>> {
  Map<String, String> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Map<String, String>, Map<String, String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Map<String, String>, Map<String, String>>,
              Map<String, String>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
