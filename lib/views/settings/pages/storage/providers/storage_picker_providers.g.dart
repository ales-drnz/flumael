// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'storage_picker_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The space downloaded songs take, server by server.

@ProviderFor(offlineSizesByServer)
final offlineSizesByServerProvider = OfflineSizesByServerProvider._();

/// The space downloaded songs take, server by server.

final class OfflineSizesByServerProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<ServerStorageUsage>>,
          List<ServerStorageUsage>,
          FutureOr<List<ServerStorageUsage>>
        >
    with
        $FutureModifier<List<ServerStorageUsage>>,
        $FutureProvider<List<ServerStorageUsage>> {
  /// The space downloaded songs take, server by server.
  OfflineSizesByServerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'offlineSizesByServerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$offlineSizesByServerHash();

  @$internal
  @override
  $FutureProviderElement<List<ServerStorageUsage>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<ServerStorageUsage>> create(Ref ref) {
    return offlineSizesByServer(ref);
  }
}

String _$offlineSizesByServerHash() =>
    r'236c7cc6aeeaee737505261c45c7084de7e19b8e';

/// The space covers take, server by server.

@ProviderFor(imageSizesByServer)
final imageSizesByServerProvider = ImageSizesByServerProvider._();

/// The space covers take, server by server.

final class ImageSizesByServerProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<ServerStorageUsage>>,
          List<ServerStorageUsage>,
          FutureOr<List<ServerStorageUsage>>
        >
    with
        $FutureModifier<List<ServerStorageUsage>>,
        $FutureProvider<List<ServerStorageUsage>> {
  /// The space covers take, server by server.
  ImageSizesByServerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'imageSizesByServerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$imageSizesByServerHash();

  @$internal
  @override
  $FutureProviderElement<List<ServerStorageUsage>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<ServerStorageUsage>> create(Ref ref) {
    return imageSizesByServer(ref);
  }
}

String _$imageSizesByServerHash() =>
    r'fe9efb525063bfe08dc769bfdee0e51a5729aafc';
