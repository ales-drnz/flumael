// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'for_you_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Sidecar store for the persisted feed. See [ForYouFeedStore] for the
/// server-scoping contract.

@ProviderFor(forYouFeedStore)
final forYouFeedStoreProvider = ForYouFeedStoreProvider._();

/// Sidecar store for the persisted feed. See [ForYouFeedStore] for the
/// server-scoping contract.

final class ForYouFeedStoreProvider
    extends
        $FunctionalProvider<ForYouFeedStore, ForYouFeedStore, ForYouFeedStore>
    with $Provider<ForYouFeedStore> {
  /// Sidecar store for the persisted feed. See [ForYouFeedStore] for the
  /// server-scoping contract.
  ForYouFeedStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'forYouFeedStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$forYouFeedStoreHash();

  @$internal
  @override
  $ProviderElement<ForYouFeedStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ForYouFeedStore create(Ref ref) {
    return forYouFeedStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ForYouFeedStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ForYouFeedStore>(value),
    );
  }
}

String _$forYouFeedStoreHash() => r'42787c04c75063a2f65088c0b5e2565be1a44648';

/// What the listener said they like: the answers of the first run and, where
/// the Library has only what they choose, what is in it. With it goes what
/// tells one set from another for the feed: a Library counts anew when it has
/// doubled, not at each album.

@ProviderFor(tasteSaid)
final tasteSaidProvider = TasteSaidProvider._();

/// What the listener said they like: the answers of the first run and, where
/// the Library has only what they choose, what is in it. With it goes what
/// tells one set from another for the feed: a Library counts anew when it has
/// doubled, not at each album.

final class TasteSaidProvider
    extends
        $FunctionalProvider<
          AsyncValue<(TasteAnswers, String)>,
          (TasteAnswers, String),
          FutureOr<(TasteAnswers, String)>
        >
    with
        $FutureModifier<(TasteAnswers, String)>,
        $FutureProvider<(TasteAnswers, String)> {
  /// What the listener said they like: the answers of the first run and, where
  /// the Library has only what they choose, what is in it. With it goes what
  /// tells one set from another for the feed: a Library counts anew when it has
  /// doubled, not at each album.
  TasteSaidProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tasteSaidProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tasteSaidHash();

  @$internal
  @override
  $FutureProviderElement<(TasteAnswers, String)> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<(TasteAnswers, String)> create(Ref ref) {
    return tasteSaid(ref);
  }
}

String _$tasteSaidHash() => r'7c5db715912f413b7427af9965f6ce57bc0db5fd';

/// The user's taste, derived from the local listening log and, while that is
/// young, from what they said they like.
///
/// Rebuilds when the log crosses a revision boundary (once per listening
/// session, not per track) or when the active server changes.

@ProviderFor(tasteProfile)
final tasteProfileProvider = TasteProfileProvider._();

/// The user's taste, derived from the local listening log and, while that is
/// young, from what they said they like.
///
/// Rebuilds when the log crosses a revision boundary (once per listening
/// session, not per track) or when the active server changes.

final class TasteProfileProvider
    extends
        $FunctionalProvider<
          AsyncValue<TasteProfile>,
          TasteProfile,
          FutureOr<TasteProfile>
        >
    with $FutureModifier<TasteProfile>, $FutureProvider<TasteProfile> {
  /// The user's taste, derived from the local listening log and, while that is
  /// young, from what they said they like.
  ///
  /// Rebuilds when the log crosses a revision boundary (once per listening
  /// session, not per track) or when the active server changes.
  TasteProfileProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tasteProfileProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tasteProfileHash();

  @$internal
  @override
  $FutureProviderElement<TasteProfile> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<TasteProfile> create(Ref ref) {
    return tasteProfile(ref);
  }
}

String _$tasteProfileHash() => r'7405ecc705cf19bc91d0f77c75310ce7365bfece';

/// The mixes kept from before, null when there are none. Read from the disk in
/// a moment: Home shows them while the day's are on their way.

@ProviderFor(savedForYouFeed)
final savedForYouFeedProvider = SavedForYouFeedProvider._();

/// The mixes kept from before, null when there are none. Read from the disk in
/// a moment: Home shows them while the day's are on their way.

final class SavedForYouFeedProvider
    extends
        $FunctionalProvider<
          AsyncValue<ForYouFeed?>,
          ForYouFeed?,
          FutureOr<ForYouFeed?>
        >
    with $FutureModifier<ForYouFeed?>, $FutureProvider<ForYouFeed?> {
  /// The mixes kept from before, null when there are none. Read from the disk in
  /// a moment: Home shows them while the day's are on their way.
  SavedForYouFeedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'savedForYouFeedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$savedForYouFeedHash();

  @$internal
  @override
  $FutureProviderElement<ForYouFeed?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ForYouFeed?> create(Ref ref) {
    return savedForYouFeed(ref);
  }
}

String _$savedForYouFeedHash() => r'076a02d81bd32e1463f918bc962c9c829a559e58';

/// The day's mixes.
///
/// Built once a day, on the first occasion after four in the morning, and
/// kept on disk: the same all day, offline too. While the log is young it is
/// also built again each time the listens have doubled
/// ([ForYouFeed.isFreshFor]), and at once when the answers of the first run
/// change. Nothing has to be pressed: while what is shown is not today's,
/// because the server did not answer, it is tried again every quarter of an
/// hour and whenever the device is back on a network.

@ProviderFor(forYouFeed)
final forYouFeedProvider = ForYouFeedProvider._();

/// The day's mixes.
///
/// Built once a day, on the first occasion after four in the morning, and
/// kept on disk: the same all day, offline too. While the log is young it is
/// also built again each time the listens have doubled
/// ([ForYouFeed.isFreshFor]), and at once when the answers of the first run
/// change. Nothing has to be pressed: while what is shown is not today's,
/// because the server did not answer, it is tried again every quarter of an
/// hour and whenever the device is back on a network.

final class ForYouFeedProvider
    extends
        $FunctionalProvider<
          AsyncValue<ForYouFeed>,
          ForYouFeed,
          FutureOr<ForYouFeed>
        >
    with $FutureModifier<ForYouFeed>, $FutureProvider<ForYouFeed> {
  /// The day's mixes.
  ///
  /// Built once a day, on the first occasion after four in the morning, and
  /// kept on disk: the same all day, offline too. While the log is young it is
  /// also built again each time the listens have doubled
  /// ([ForYouFeed.isFreshFor]), and at once when the answers of the first run
  /// change. Nothing has to be pressed: while what is shown is not today's,
  /// because the server did not answer, it is tried again every quarter of an
  /// hour and whenever the device is back on a network.
  ForYouFeedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'forYouFeedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$forYouFeedHash();

  @$internal
  @override
  $FutureProviderElement<ForYouFeed> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<ForYouFeed> create(Ref ref) {
    return forYouFeed(ref);
  }
}

String _$forYouFeedHash() => r'd4fdc4b276af716705ee62b6c0277f9cf7f22e51';

/// The mixes in sight: the day's or, while those are being made, the ones
/// kept from before.

@ProviderFor(forYouShown)
final forYouShownProvider = ForYouShownProvider._();

/// The mixes in sight: the day's or, while those are being made, the ones
/// kept from before.

final class ForYouShownProvider
    extends $FunctionalProvider<ForYouFeed?, ForYouFeed?, ForYouFeed?>
    with $Provider<ForYouFeed?> {
  /// The mixes in sight: the day's or, while those are being made, the ones
  /// kept from before.
  ForYouShownProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'forYouShownProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$forYouShownHash();

  @$internal
  @override
  $ProviderElement<ForYouFeed?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ForYouFeed? create(Ref ref) {
    return forYouShown(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ForYouFeed? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ForYouFeed?>(value),
    );
  }
}

String _$forYouShownHash() => r'04b512a1c0e70da0a00c8ddd87140e3e56ffb70f';

/// Whether the first mixes ever are being made: a wait of its own, longer
/// than reading a file.

@ProviderFor(forYouFirstBuild)
final forYouFirstBuildProvider = ForYouFirstBuildProvider._();

/// Whether the first mixes ever are being made: a wait of its own, longer
/// than reading a file.

final class ForYouFirstBuildProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the first mixes ever are being made: a wait of its own, longer
  /// than reading a file.
  ForYouFirstBuildProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'forYouFirstBuildProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$forYouFirstBuildHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return forYouFirstBuild(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$forYouFirstBuildHash() => r'a50efd66b3977b2dd06527090e6f4a8c0ea94c36';

/// What the stage shows of each mix.

@ProviderFor(forYouCards)
final forYouCardsProvider = ForYouCardsProvider._();

/// What the stage shows of each mix.

final class ForYouCardsProvider
    extends
        $FunctionalProvider<
          List<ForYouMixResult>,
          List<ForYouMixResult>,
          List<ForYouMixResult>
        >
    with $Provider<List<ForYouMixResult>> {
  /// What the stage shows of each mix.
  ForYouCardsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'forYouCardsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$forYouCardsHash();

  @$internal
  @override
  $ProviderElement<List<ForYouMixResult>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<ForYouMixResult> create(Ref ref) {
    return forYouCards(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<ForYouMixResult> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<ForYouMixResult>>(value),
    );
  }
}

String _$forYouCardsHash() => r'a86d42ccb4ddb7af9c148316e526fe26c99c7771';

/// One mix, for the detail screen. Watching this rather than the feed keeps
/// an open detail screen from rebuilding when an unrelated mix changes.

@ProviderFor(forYouMixById)
final forYouMixByIdProvider = ForYouMixByIdFamily._();

/// One mix, for the detail screen. Watching this rather than the feed keeps
/// an open detail screen from rebuilding when an unrelated mix changes.

final class ForYouMixByIdProvider
    extends
        $FunctionalProvider<
          ForYouMixResult?,
          ForYouMixResult?,
          ForYouMixResult?
        >
    with $Provider<ForYouMixResult?> {
  /// One mix, for the detail screen. Watching this rather than the feed keeps
  /// an open detail screen from rebuilding when an unrelated mix changes.
  ForYouMixByIdProvider._({
    required ForYouMixByIdFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'forYouMixByIdProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$forYouMixByIdHash();

  @override
  String toString() {
    return r'forYouMixByIdProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<ForYouMixResult?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ForYouMixResult? create(Ref ref) {
    final argument = this.argument as String;
    return forYouMixById(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ForYouMixResult? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ForYouMixResult?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ForYouMixByIdProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$forYouMixByIdHash() => r'd8925580420f7ddc61e7c6fa673178684751ec82';

/// One mix, for the detail screen. Watching this rather than the feed keeps
/// an open detail screen from rebuilding when an unrelated mix changes.

final class ForYouMixByIdFamily extends $Family
    with $FunctionalFamilyOverride<ForYouMixResult?, String> {
  ForYouMixByIdFamily._()
    : super(
        retry: null,
        name: r'forYouMixByIdProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One mix, for the detail screen. Watching this rather than the feed keeps
  /// an open detail screen from rebuilding when an unrelated mix changes.

  ForYouMixByIdProvider call(String mixId) =>
      ForYouMixByIdProvider._(argument: mixId, from: this);

  @override
  String toString() => r'forYouMixByIdProvider';
}
