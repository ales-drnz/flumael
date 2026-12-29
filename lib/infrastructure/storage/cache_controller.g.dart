// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cache_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What the settings do to the files kept here: measure them again, and delete
/// them. What they take is [storageUsageProvider].

@ProviderFor(CacheController)
final cacheControllerProvider = CacheControllerProvider._();

/// What the settings do to the files kept here: measure them again, and delete
/// them. What they take is [storageUsageProvider].
final class CacheControllerProvider
    extends $NotifierProvider<CacheController, void> {
  /// What the settings do to the files kept here: measure them again, and delete
  /// them. What they take is [storageUsageProvider].
  CacheControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cacheControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cacheControllerHash();

  @$internal
  @override
  CacheController create() => CacheController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$cacheControllerHash() => r'd166012f7f09774b28794bdf671e13706da91753';

/// What the settings do to the files kept here: measure them again, and delete
/// them. What they take is [storageUsageProvider].

abstract class _$CacheController extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
