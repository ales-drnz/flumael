// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The statistics of [period], read again as listening goes on.

@ProviderFor(listeningStats)
final listeningStatsProvider = ListeningStatsFamily._();

/// The statistics of [period], read again as listening goes on.

final class ListeningStatsProvider
    extends
        $FunctionalProvider<
          AsyncValue<ListeningStats>,
          ListeningStats,
          FutureOr<ListeningStats>
        >
    with $FutureModifier<ListeningStats>, $FutureProvider<ListeningStats> {
  /// The statistics of [period], read again as listening goes on.
  ListeningStatsProvider._({
    required ListeningStatsFamily super.from,
    required ListeningPeriod super.argument,
  }) : super(
         retry: null,
         name: r'listeningStatsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$listeningStatsHash();

  @override
  String toString() {
    return r'listeningStatsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<ListeningStats> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ListeningStats> create(Ref ref) {
    final argument = this.argument as ListeningPeriod;
    return listeningStats(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ListeningStatsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$listeningStatsHash() => r'f3fc1f9fd2fb889762a2ef4b5dddfc8207ea2926';

/// The statistics of [period], read again as listening goes on.

final class ListeningStatsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<ListeningStats>, ListeningPeriod> {
  ListeningStatsFamily._()
    : super(
        retry: null,
        name: r'listeningStatsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The statistics of [period], read again as listening goes on.

  ListeningStatsProvider call(ListeningPeriod period) =>
      ListeningStatsProvider._(argument: period, from: this);

  @override
  String toString() => r'listeningStatsProvider';
}

/// An item of the user's own library, whichever library the app is
/// browsing: the log's ids are the own server's.

@ProviderFor(ownItem)
final ownItemProvider = OwnItemFamily._();

/// An item of the user's own library, whichever library the app is
/// browsing: the log's ids are the own server's.

final class OwnItemProvider
    extends
        $FunctionalProvider<
          AsyncValue<MediaEntity?>,
          MediaEntity?,
          FutureOr<MediaEntity?>
        >
    with $FutureModifier<MediaEntity?>, $FutureProvider<MediaEntity?> {
  /// An item of the user's own library, whichever library the app is
  /// browsing: the log's ids are the own server's.
  OwnItemProvider._({
    required OwnItemFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'ownItemProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$ownItemHash();

  @override
  String toString() {
    return r'ownItemProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<MediaEntity?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<MediaEntity?> create(Ref ref) {
    final argument = this.argument as String;
    return ownItem(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OwnItemProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$ownItemHash() => r'401a7544373182821956173a8820ef457fa50080';

/// An item of the user's own library, whichever library the app is
/// browsing: the log's ids are the own server's.

final class OwnItemFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<MediaEntity?>, String> {
  OwnItemFamily._()
    : super(
        retry: null,
        name: r'ownItemProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// An item of the user's own library, whichever library the app is
  /// browsing: the log's ids are the own server's.

  OwnItemProvider call(String id) =>
      OwnItemProvider._(argument: id, from: this);

  @override
  String toString() => r'ownItemProvider';
}

/// The own library's genres by lower-case name: the log knows them by name.

@ProviderFor(ownGenres)
final ownGenresProvider = OwnGenresProvider._();

/// The own library's genres by lower-case name: the log knows them by name.

final class OwnGenresProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, MediaEntity>>,
          Map<String, MediaEntity>,
          FutureOr<Map<String, MediaEntity>>
        >
    with
        $FutureModifier<Map<String, MediaEntity>>,
        $FutureProvider<Map<String, MediaEntity>> {
  /// The own library's genres by lower-case name: the log knows them by name.
  OwnGenresProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ownGenresProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ownGenresHash();

  @$internal
  @override
  $FutureProviderElement<Map<String, MediaEntity>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, MediaEntity>> create(Ref ref) {
    return ownGenres(ref);
  }
}

String _$ownGenresHash() => r'14687ed4e82fb72a015e2da8a2623595867e5a2d';
