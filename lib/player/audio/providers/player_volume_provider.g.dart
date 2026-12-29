// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'player_volume_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(PlayerVolume)
final playerVolumeProvider = PlayerVolumeProvider._();

final class PlayerVolumeProvider
    extends $NotifierProvider<PlayerVolume, double> {
  PlayerVolumeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playerVolumeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playerVolumeHash();

  @$internal
  @override
  PlayerVolume create() => PlayerVolume();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(double value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<double>(value),
    );
  }
}

String _$playerVolumeHash() => r'55b3f618a16335d97367eb416a68f93db4848297';

abstract class _$PlayerVolume extends $Notifier<double> {
  double build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<double, double>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<double, double>,
              double,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
