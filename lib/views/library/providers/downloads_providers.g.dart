// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'downloads_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Every snapshot on the device — albums, and the playlists and mixes that
/// were downloaded as a whole — in no particular order. The Downloads
/// page splits them by the snapshot entity's type.

@ProviderFor(downloadedAlbums)
final downloadedAlbumsProvider = DownloadedAlbumsProvider._();

/// Every snapshot on the device — albums, and the playlists and mixes that
/// were downloaded as a whole — in no particular order. The Downloads
/// page splits them by the snapshot entity's type.

final class DownloadedAlbumsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<AlbumSnapshot>>,
          List<AlbumSnapshot>,
          FutureOr<List<AlbumSnapshot>>
        >
    with
        $FutureModifier<List<AlbumSnapshot>>,
        $FutureProvider<List<AlbumSnapshot>> {
  /// Every snapshot on the device — albums, and the playlists and mixes that
  /// were downloaded as a whole — in no particular order. The Downloads
  /// page splits them by the snapshot entity's type.
  DownloadedAlbumsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'downloadedAlbumsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$downloadedAlbumsHash();

  @$internal
  @override
  $FutureProviderElement<List<AlbumSnapshot>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<AlbumSnapshot>> create(Ref ref) {
    return downloadedAlbums(ref);
  }
}

String _$downloadedAlbumsHash() => r'8940ba3721a43826ae909a403f9c6d23de80dc16';

/// Snapshot for a specific album. Null when no snapshot was saved (e.g. the
/// album was never downloaded). The album's page renders every track from it,
/// greying out the ones whose files are missing.

@ProviderFor(downloadedAlbum)
final downloadedAlbumProvider = DownloadedAlbumFamily._();

/// Snapshot for a specific album. Null when no snapshot was saved (e.g. the
/// album was never downloaded). The album's page renders every track from it,
/// greying out the ones whose files are missing.

final class DownloadedAlbumProvider
    extends
        $FunctionalProvider<
          AsyncValue<AlbumSnapshot?>,
          AlbumSnapshot?,
          FutureOr<AlbumSnapshot?>
        >
    with $FutureModifier<AlbumSnapshot?>, $FutureProvider<AlbumSnapshot?> {
  /// Snapshot for a specific album. Null when no snapshot was saved (e.g. the
  /// album was never downloaded). The album's page renders every track from it,
  /// greying out the ones whose files are missing.
  DownloadedAlbumProvider._({
    required DownloadedAlbumFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'downloadedAlbumProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$downloadedAlbumHash();

  @override
  String toString() {
    return r'downloadedAlbumProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<AlbumSnapshot?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AlbumSnapshot?> create(Ref ref) {
    final argument = this.argument as String;
    return downloadedAlbum(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is DownloadedAlbumProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$downloadedAlbumHash() => r'acac0fc97a100f1965514338cad977b6f00caef2';

/// Snapshot for a specific album. Null when no snapshot was saved (e.g. the
/// album was never downloaded). The album's page renders every track from it,
/// greying out the ones whose files are missing.

final class DownloadedAlbumFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<AlbumSnapshot?>, String> {
  DownloadedAlbumFamily._()
    : super(
        retry: null,
        name: r'downloadedAlbumProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Snapshot for a specific album. Null when no snapshot was saved (e.g. the
  /// album was never downloaded). The album's page renders every track from it,
  /// greying out the ones whose files are missing.

  DownloadedAlbumProvider call(String albumId) =>
      DownloadedAlbumProvider._(argument: albumId, from: this);

  @override
  String toString() => r'downloadedAlbumProvider';
}

/// Every downloaded track on this server, from the download index — the
/// Downloads page's Songs tab. Singles, an artist's tracks and
/// auto-downloads belong to no downloaded album or playlist, and this is
/// the only place they can be found from.

@ProviderFor(downloadedTracks)
final downloadedTracksProvider = DownloadedTracksProvider._();

/// Every downloaded track on this server, from the download index — the
/// Downloads page's Songs tab. Singles, an artist's tracks and
/// auto-downloads belong to no downloaded album or playlist, and this is
/// the only place they can be found from.

final class DownloadedTracksProvider
    extends
        $FunctionalProvider<
          List<MediaEntity>,
          List<MediaEntity>,
          List<MediaEntity>
        >
    with $Provider<List<MediaEntity>> {
  /// Every downloaded track on this server, from the download index — the
  /// Downloads page's Songs tab. Singles, an artist's tracks and
  /// auto-downloads belong to no downloaded album or playlist, and this is
  /// the only place they can be found from.
  DownloadedTracksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'downloadedTracksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$downloadedTracksHash();

  @$internal
  @override
  $ProviderElement<List<MediaEntity>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<MediaEntity> create(Ref ref) {
    return downloadedTracks(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<MediaEntity> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<MediaEntity>>(value),
    );
  }
}

String _$downloadedTracksHash() => r'26a5fc6d513c6337f5c9e531d5c9f462a289989d';
