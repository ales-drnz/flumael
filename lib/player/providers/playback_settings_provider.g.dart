// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playback_settings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(PlaybackSettingsController)
final playbackSettingsControllerProvider =
    PlaybackSettingsControllerProvider._();

final class PlaybackSettingsControllerProvider
    extends $NotifierProvider<PlaybackSettingsController, PlaybackSettings> {
  PlaybackSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playbackSettingsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playbackSettingsControllerHash();

  @$internal
  @override
  PlaybackSettingsController create() => PlaybackSettingsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlaybackSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlaybackSettings>(value),
    );
  }
}

String _$playbackSettingsControllerHash() =>
    r'866536f53db8f3429497c09f5bfc215b4d45a3d7';

abstract class _$PlaybackSettingsController
    extends $Notifier<PlaybackSettings> {
  PlaybackSettings build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<PlaybackSettings, PlaybackSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<PlaybackSettings, PlaybackSettings>,
              PlaybackSettings,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
