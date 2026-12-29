// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(recentlyAddedAlbums)
final recentlyAddedAlbumsProvider = RecentlyAddedAlbumsFamily._();

final class RecentlyAddedAlbumsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MediaEntity>>,
          List<MediaEntity>,
          FutureOr<List<MediaEntity>>
        >
    with
        $FutureModifier<List<MediaEntity>>,
        $FutureProvider<List<MediaEntity>> {
  RecentlyAddedAlbumsProvider._({
    required RecentlyAddedAlbumsFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'recentlyAddedAlbumsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$recentlyAddedAlbumsHash();

  @override
  String toString() {
    return r'recentlyAddedAlbumsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<MediaEntity>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<MediaEntity>> create(Ref ref) {
    final argument = this.argument as int;
    return recentlyAddedAlbums(ref, limit: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is RecentlyAddedAlbumsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$recentlyAddedAlbumsHash() =>
    r'3fc07ae94f404717c1b07a6bc67d0451261a5ef9';

final class RecentlyAddedAlbumsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<MediaEntity>>, int> {
  RecentlyAddedAlbumsFamily._()
    : super(
        retry: null,
        name: r'recentlyAddedAlbumsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  RecentlyAddedAlbumsProvider call({int limit = 20}) =>
      RecentlyAddedAlbumsProvider._(argument: limit, from: this);

  @override
  String toString() => r'recentlyAddedAlbumsProvider';
}

@ProviderFor(genreList)
final genreListProvider = GenreListFamily._();

final class GenreListProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MediaEntity>>,
          List<MediaEntity>,
          FutureOr<List<MediaEntity>>
        >
    with
        $FutureModifier<List<MediaEntity>>,
        $FutureProvider<List<MediaEntity>> {
  GenreListProvider._({
    required GenreListFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'genreListProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$genreListHash();

  @override
  String toString() {
    return r'genreListProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<MediaEntity>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<MediaEntity>> create(Ref ref) {
    final argument = this.argument as int;
    return genreList(ref, limit: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is GenreListProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$genreListHash() => r'e3e886afb55598b3349c6880db8a34a88c7d3f9c';

final class GenreListFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<MediaEntity>>, int> {
  GenreListFamily._()
    : super(
        retry: null,
        name: r'genreListProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  GenreListProvider call({int limit = 20}) =>
      GenreListProvider._(argument: limit, from: this);

  @override
  String toString() => r'genreListProvider';
}

@ProviderFor(favoriteArtists)
final favoriteArtistsProvider = FavoriteArtistsFamily._();

final class FavoriteArtistsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MediaEntity>>,
          List<MediaEntity>,
          FutureOr<List<MediaEntity>>
        >
    with
        $FutureModifier<List<MediaEntity>>,
        $FutureProvider<List<MediaEntity>> {
  FavoriteArtistsProvider._({
    required FavoriteArtistsFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'favoriteArtistsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$favoriteArtistsHash();

  @override
  String toString() {
    return r'favoriteArtistsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<MediaEntity>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<MediaEntity>> create(Ref ref) {
    final argument = this.argument as int;
    return favoriteArtists(ref, limit: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is FavoriteArtistsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$favoriteArtistsHash() => r'2df2d2b712ce7cc9526fdc901b1294d3b12eefbf';

final class FavoriteArtistsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<MediaEntity>>, int> {
  FavoriteArtistsFamily._()
    : super(
        retry: null,
        name: r'favoriteArtistsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  FavoriteArtistsProvider call({int limit = 20}) =>
      FavoriteArtistsProvider._(argument: limit, from: this);

  @override
  String toString() => r'favoriteArtistsProvider';
}

@ProviderFor(favoriteAlbums)
final favoriteAlbumsProvider = FavoriteAlbumsFamily._();

final class FavoriteAlbumsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MediaEntity>>,
          List<MediaEntity>,
          FutureOr<List<MediaEntity>>
        >
    with
        $FutureModifier<List<MediaEntity>>,
        $FutureProvider<List<MediaEntity>> {
  FavoriteAlbumsProvider._({
    required FavoriteAlbumsFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'favoriteAlbumsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$favoriteAlbumsHash();

  @override
  String toString() {
    return r'favoriteAlbumsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<MediaEntity>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<MediaEntity>> create(Ref ref) {
    final argument = this.argument as int;
    return favoriteAlbums(ref, limit: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is FavoriteAlbumsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$favoriteAlbumsHash() => r'e263f40d3c6319d07989e9a66b4328b714fed7f4';

final class FavoriteAlbumsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<MediaEntity>>, int> {
  FavoriteAlbumsFamily._()
    : super(
        retry: null,
        name: r'favoriteAlbumsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  FavoriteAlbumsProvider call({int limit = 8}) =>
      FavoriteAlbumsProvider._(argument: limit, from: this);

  @override
  String toString() => r'favoriteAlbumsProvider';
}

/// The most played songs, only those with a play count: a track the server
/// marks played with no count (Jellyfin's "mark played"), or one a listening
/// room's host sent with none, is not "most played", and its row has nothing to
/// show for its rank. The section hides when none is left.

@ProviderFor(mostPlayedSongs)
final mostPlayedSongsProvider = MostPlayedSongsFamily._();

/// The most played songs, only those with a play count: a track the server
/// marks played with no count (Jellyfin's "mark played"), or one a listening
/// room's host sent with none, is not "most played", and its row has nothing to
/// show for its rank. The section hides when none is left.

final class MostPlayedSongsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MediaEntity>>,
          List<MediaEntity>,
          FutureOr<List<MediaEntity>>
        >
    with
        $FutureModifier<List<MediaEntity>>,
        $FutureProvider<List<MediaEntity>> {
  /// The most played songs, only those with a play count: a track the server
  /// marks played with no count (Jellyfin's "mark played"), or one a listening
  /// room's host sent with none, is not "most played", and its row has nothing to
  /// show for its rank. The section hides when none is left.
  MostPlayedSongsProvider._({
    required MostPlayedSongsFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'mostPlayedSongsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$mostPlayedSongsHash();

  @override
  String toString() {
    return r'mostPlayedSongsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<MediaEntity>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<MediaEntity>> create(Ref ref) {
    final argument = this.argument as int;
    return mostPlayedSongs(ref, limit: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is MostPlayedSongsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$mostPlayedSongsHash() => r'f0cce8939db98829082c8146a8b898ae6c98568c';

/// The most played songs, only those with a play count: a track the server
/// marks played with no count (Jellyfin's "mark played"), or one a listening
/// room's host sent with none, is not "most played", and its row has nothing to
/// show for its rank. The section hides when none is left.

final class MostPlayedSongsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<MediaEntity>>, int> {
  MostPlayedSongsFamily._()
    : super(
        retry: null,
        name: r'mostPlayedSongsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The most played songs, only those with a play count: a track the server
  /// marks played with no count (Jellyfin's "mark played"), or one a listening
  /// room's host sent with none, is not "most played", and its row has nothing to
  /// show for its rank. The section hides when none is left.

  MostPlayedSongsProvider call({int limit = 20}) =>
      MostPlayedSongsProvider._(argument: limit, from: this);

  @override
  String toString() => r'mostPlayedSongsProvider';
}

/// From all there is, also where the Library is only what was chosen: what was
/// played is the user's whatever they keep in it.

@ProviderFor(recentlyPlayedSongs)
final recentlyPlayedSongsProvider = RecentlyPlayedSongsFamily._();

/// From all there is, also where the Library is only what was chosen: what was
/// played is the user's whatever they keep in it.

final class RecentlyPlayedSongsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MediaEntity>>,
          List<MediaEntity>,
          FutureOr<List<MediaEntity>>
        >
    with
        $FutureModifier<List<MediaEntity>>,
        $FutureProvider<List<MediaEntity>> {
  /// From all there is, also where the Library is only what was chosen: what was
  /// played is the user's whatever they keep in it.
  RecentlyPlayedSongsProvider._({
    required RecentlyPlayedSongsFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'recentlyPlayedSongsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$recentlyPlayedSongsHash();

  @override
  String toString() {
    return r'recentlyPlayedSongsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<MediaEntity>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<MediaEntity>> create(Ref ref) {
    final argument = this.argument as int;
    return recentlyPlayedSongs(ref, limit: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is RecentlyPlayedSongsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$recentlyPlayedSongsHash() =>
    r'c2b572c1861555b1ba2647ac7422e88a2488f363';

/// From all there is, also where the Library is only what was chosen: what was
/// played is the user's whatever they keep in it.

final class RecentlyPlayedSongsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<MediaEntity>>, int> {
  RecentlyPlayedSongsFamily._()
    : super(
        retry: null,
        name: r'recentlyPlayedSongsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// From all there is, also where the Library is only what was chosen: what was
  /// played is the user's whatever they keep in it.

  RecentlyPlayedSongsProvider call({int limit = 20}) =>
      RecentlyPlayedSongsProvider._(argument: limit, from: this);

  @override
  String toString() => r'recentlyPlayedSongsProvider';
}
