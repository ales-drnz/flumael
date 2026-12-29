// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_settings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(HomeSettingsController)
final homeSettingsControllerProvider = HomeSettingsControllerProvider._();

final class HomeSettingsControllerProvider
    extends $NotifierProvider<HomeSettingsController, HomeSettings> {
  HomeSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeSettingsControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeSettingsControllerHash();

  @$internal
  @override
  HomeSettingsController create() => HomeSettingsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HomeSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HomeSettings>(value),
    );
  }
}

String _$homeSettingsControllerHash() =>
    r'775ecc42f57c502ae0bc4b54c220089eb60e62fa';

abstract class _$HomeSettingsController extends $Notifier<HomeSettings> {
  HomeSettings build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<HomeSettings, HomeSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HomeSettings, HomeSettings>,
              HomeSettings,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
