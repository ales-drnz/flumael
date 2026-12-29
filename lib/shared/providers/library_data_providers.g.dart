// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_data_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Read with `ref.read(.future)` by the album page's pager and by Play on a
/// card, so it carries no scope of its own (see [requestScopeOf]): its
/// request runs in its reader's — cancelled with the pager, never for Play.

@ProviderFor(albumTracks)
final albumTracksProvider = AlbumTracksFamily._();

/// Read with `ref.read(.future)` by the album page's pager and by Play on a
/// card, so it carries no scope of its own (see [requestScopeOf]): its
/// request runs in its reader's — cancelled with the pager, never for Play.

final class AlbumTracksProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MediaEntity>>,
          List<MediaEntity>,
          FutureOr<List<MediaEntity>>
        >
    with
        $FutureModifier<List<MediaEntity>>,
        $FutureProvider<List<MediaEntity>> {
  /// Read with `ref.read(.future)` by the album page's pager and by Play on a
  /// card, so it carries no scope of its own (see [requestScopeOf]): its
  /// request runs in its reader's — cancelled with the pager, never for Play.
  AlbumTracksProvider._({
    required AlbumTracksFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'albumTracksProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$albumTracksHash();

  @override
  String toString() {
    return r'albumTracksProvider'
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
    final argument = this.argument as String;
    return albumTracks(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AlbumTracksProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$albumTracksHash() => r'e6bb0065545394fa932560832392ab854393644c';

/// Read with `ref.read(.future)` by the album page's pager and by Play on a
/// card, so it carries no scope of its own (see [requestScopeOf]): its
/// request runs in its reader's — cancelled with the pager, never for Play.

final class AlbumTracksFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<MediaEntity>>, String> {
  AlbumTracksFamily._()
    : super(
        retry: null,
        name: r'albumTracksProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Read with `ref.read(.future)` by the album page's pager and by Play on a
  /// card, so it carries no scope of its own (see [requestScopeOf]): its
  /// request runs in its reader's — cancelled with the pager, never for Play.

  AlbumTracksProvider call(String albumId) =>
      AlbumTracksProvider._(argument: albumId, from: this);

  @override
  String toString() => r'albumTracksProvider';
}

/// Like [albumTracksProvider]: no scope of its own, its reader's.

@ProviderFor(playlistTracks)
final playlistTracksProvider = PlaylistTracksFamily._();

/// Like [albumTracksProvider]: no scope of its own, its reader's.

final class PlaylistTracksProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MediaEntity>>,
          List<MediaEntity>,
          FutureOr<List<MediaEntity>>
        >
    with
        $FutureModifier<List<MediaEntity>>,
        $FutureProvider<List<MediaEntity>> {
  /// Like [albumTracksProvider]: no scope of its own, its reader's.
  PlaylistTracksProvider._({
    required PlaylistTracksFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'playlistTracksProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$playlistTracksHash();

  @override
  String toString() {
    return r'playlistTracksProvider'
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
    final argument = this.argument as String;
    return playlistTracks(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PlaylistTracksProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$playlistTracksHash() => r'9c8e6635df5ec2fa89a136c38f60cfd944deace4';

/// Like [albumTracksProvider]: no scope of its own, its reader's.

final class PlaylistTracksFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<MediaEntity>>, String> {
  PlaylistTracksFamily._()
    : super(
        retry: null,
        name: r'playlistTracksProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Like [albumTracksProvider]: no scope of its own, its reader's.

  PlaylistTracksProvider call(String playlistId) =>
      PlaylistTracksProvider._(argument: playlistId, from: this);

  @override
  String toString() => r'playlistTracksProvider';
}

/// The item as the server has it — the one network-backed half of
/// [itemEntity] / `playlistEntity`.
///
/// It is its own provider so that the local overlays those two apply (favourite
/// flag, renamed title) can change without a round trip: in one provider with
/// the fetch, flipping a favourite would fetch the item again. Invalidate THIS
/// provider when the server-side item changed (tracks added or removed, a
/// refresh); the overlay follows.
///
/// Its request is cancelled when the page that watched it closes, or when
/// it is invalidated before the answer came ([requestScopeOf]).

@ProviderFor(serverItem)
final serverItemProvider = ServerItemFamily._();

/// The item as the server has it — the one network-backed half of
/// [itemEntity] / `playlistEntity`.
///
/// It is its own provider so that the local overlays those two apply (favourite
/// flag, renamed title) can change without a round trip: in one provider with
/// the fetch, flipping a favourite would fetch the item again. Invalidate THIS
/// provider when the server-side item changed (tracks added or removed, a
/// refresh); the overlay follows.
///
/// Its request is cancelled when the page that watched it closes, or when
/// it is invalidated before the answer came ([requestScopeOf]).

final class ServerItemProvider
    extends
        $FunctionalProvider<
          AsyncValue<MediaEntity?>,
          MediaEntity?,
          FutureOr<MediaEntity?>
        >
    with $FutureModifier<MediaEntity?>, $FutureProvider<MediaEntity?> {
  /// The item as the server has it — the one network-backed half of
  /// [itemEntity] / `playlistEntity`.
  ///
  /// It is its own provider so that the local overlays those two apply (favourite
  /// flag, renamed title) can change without a round trip: in one provider with
  /// the fetch, flipping a favourite would fetch the item again. Invalidate THIS
  /// provider when the server-side item changed (tracks added or removed, a
  /// refresh); the overlay follows.
  ///
  /// Its request is cancelled when the page that watched it closes, or when
  /// it is invalidated before the answer came ([requestScopeOf]).
  ServerItemProvider._({
    required ServerItemFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'serverItemProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$serverItemHash();

  @override
  String toString() {
    return r'serverItemProvider'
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
    return serverItem(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ServerItemProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$serverItemHash() => r'73f2424195d44676524935c06c3bcc250280c86e';

/// The item as the server has it — the one network-backed half of
/// [itemEntity] / `playlistEntity`.
///
/// It is its own provider so that the local overlays those two apply (favourite
/// flag, renamed title) can change without a round trip: in one provider with
/// the fetch, flipping a favourite would fetch the item again. Invalidate THIS
/// provider when the server-side item changed (tracks added or removed, a
/// refresh); the overlay follows.
///
/// Its request is cancelled when the page that watched it closes, or when
/// it is invalidated before the answer came ([requestScopeOf]).

final class ServerItemFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<MediaEntity?>, String> {
  ServerItemFamily._()
    : super(
        retry: null,
        name: r'serverItemProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The item as the server has it — the one network-backed half of
  /// [itemEntity] / `playlistEntity`.
  ///
  /// It is its own provider so that the local overlays those two apply (favourite
  /// flag, renamed title) can change without a round trip: in one provider with
  /// the fetch, flipping a favourite would fetch the item again. Invalidate THIS
  /// provider when the server-side item changed (tracks added or removed, a
  /// refresh); the overlay follows.
  ///
  /// Its request is cancelled when the page that watched it closes, or when
  /// it is invalidated before the answer came ([requestScopeOf]).

  ServerItemProvider call(String itemId) =>
      ServerItemProvider._(argument: itemId, from: this);

  @override
  String toString() => r'serverItemProvider';
}

@ProviderFor(itemEntity)
final itemEntityProvider = ItemEntityFamily._();

final class ItemEntityProvider
    extends
        $FunctionalProvider<
          AsyncValue<MediaEntity?>,
          MediaEntity?,
          FutureOr<MediaEntity?>
        >
    with $FutureModifier<MediaEntity?>, $FutureProvider<MediaEntity?> {
  ItemEntityProvider._({
    required ItemEntityFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'itemEntityProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$itemEntityHash();

  @override
  String toString() {
    return r'itemEntityProvider'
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
    return itemEntity(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ItemEntityProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$itemEntityHash() => r'2fbc6f6e4fb138d13ba63a858de4b67b836b4a83';

final class ItemEntityFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<MediaEntity?>, String> {
  ItemEntityFamily._()
    : super(
        retry: null,
        name: r'itemEntityProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ItemEntityProvider call(String itemId) =>
      ItemEntityProvider._(argument: itemId, from: this);

  @override
  String toString() => r'itemEntityProvider';
}
