// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_settings.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(RoomSettingsController)
final roomSettingsControllerProvider = RoomSettingsControllerProvider._();

final class RoomSettingsControllerProvider
    extends $NotifierProvider<RoomSettingsController, RoomSettings> {
  RoomSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'roomSettingsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$roomSettingsControllerHash();

  @$internal
  @override
  RoomSettingsController create() => RoomSettingsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RoomSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RoomSettings>(value),
    );
  }
}

String _$roomSettingsControllerHash() =>
    r'a1c1a7181b3cdfdeb38152fc14b943ae0bf6d2a7';

abstract class _$RoomSettingsController extends $Notifier<RoomSettings> {
  RoomSettings build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RoomSettings, RoomSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RoomSettings, RoomSettings>,
              RoomSettings,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
