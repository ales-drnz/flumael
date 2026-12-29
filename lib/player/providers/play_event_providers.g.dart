// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'play_event_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The listening-log store, scoped to whichever server is active.
///
/// `keepAlive` because the store is written from the track-change path and
/// re-allocating it there would reset the write counters that drive retention
/// and the feed's revision nudge.
///
/// Note it reads the server id through a **callback** rather than watching
/// `ownServerIdProvider`: watching would rebuild the store (and drop those
/// counters) on every server switch, while the callback lets a single
/// long-lived store follow the active server. The store's `reset()` is what
/// handles the switch, and the server-scoping rule is enforced inside every
/// query rather than by the provider's lifetime.

@ProviderFor(playEventStore)
final playEventStoreProvider = PlayEventStoreProvider._();

/// The listening-log store, scoped to whichever server is active.
///
/// `keepAlive` because the store is written from the track-change path and
/// re-allocating it there would reset the write counters that drive retention
/// and the feed's revision nudge.
///
/// Note it reads the server id through a **callback** rather than watching
/// `ownServerIdProvider`: watching would rebuild the store (and drop those
/// counters) on every server switch, while the callback lets a single
/// long-lived store follow the active server. The store's `reset()` is what
/// handles the switch, and the server-scoping rule is enforced inside every
/// query rather than by the provider's lifetime.

final class PlayEventStoreProvider
    extends $FunctionalProvider<PlayEventStore, PlayEventStore, PlayEventStore>
    with $Provider<PlayEventStore> {
  /// The listening-log store, scoped to whichever server is active.
  ///
  /// `keepAlive` because the store is written from the track-change path and
  /// re-allocating it there would reset the write counters that drive retention
  /// and the feed's revision nudge.
  ///
  /// Note it reads the server id through a **callback** rather than watching
  /// `ownServerIdProvider`: watching would rebuild the store (and drop those
  /// counters) on every server switch, while the callback lets a single
  /// long-lived store follow the active server. The store's `reset()` is what
  /// handles the switch, and the server-scoping rule is enforced inside every
  /// query rather than by the provider's lifetime.
  PlayEventStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playEventStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playEventStoreHash();

  @$internal
  @override
  $ProviderElement<PlayEventStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PlayEventStore create(Ref ref) {
    return playEventStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlayEventStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlayEventStore>(value),
    );
  }
}

String _$playEventStoreHash() => r'9fb23dacec8192c43b4066cb1459f2b5db58731e';

/// Monotonic counter bumped once per listening *session*, not per track.
///
/// The For You feed includes this in its freshness key. Rebuilding the whole
/// feed after every single track would be both wasteful (it costs server
/// round-trips) and disorienting — the cards would reshuffle under the user's
/// thumb. `PlayEventStore.revisionEvery` sets the granularity.

@ProviderFor(PlayEventRevision)
final playEventRevisionProvider = PlayEventRevisionProvider._();

/// Monotonic counter bumped once per listening *session*, not per track.
///
/// The For You feed includes this in its freshness key. Rebuilding the whole
/// feed after every single track would be both wasteful (it costs server
/// round-trips) and disorienting — the cards would reshuffle under the user's
/// thumb. `PlayEventStore.revisionEvery` sets the granularity.
final class PlayEventRevisionProvider
    extends $NotifierProvider<PlayEventRevision, int> {
  /// Monotonic counter bumped once per listening *session*, not per track.
  ///
  /// The For You feed includes this in its freshness key. Rebuilding the whole
  /// feed after every single track would be both wasteful (it costs server
  /// round-trips) and disorienting — the cards would reshuffle under the user's
  /// thumb. `PlayEventStore.revisionEvery` sets the granularity.
  PlayEventRevisionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playEventRevisionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playEventRevisionHash();

  @$internal
  @override
  PlayEventRevision create() => PlayEventRevision();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$playEventRevisionHash() => r'03f53d4e2a72381ac72e70b7a2d7e7dedda8a453';

/// Monotonic counter bumped once per listening *session*, not per track.
///
/// The For You feed includes this in its freshness key. Rebuilding the whole
/// feed after every single track would be both wasteful (it costs server
/// round-trips) and disorienting — the cards would reshuffle under the user's
/// thumb. `PlayEventStore.revisionEvery` sets the granularity.

abstract class _$PlayEventRevision extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
