// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'age_signal_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ageSignalReader)
final ageSignalReaderProvider = AgeSignalReaderProvider._();

final class AgeSignalReaderProvider
    extends
        $FunctionalProvider<AgeSignalReader, AgeSignalReader, AgeSignalReader>
    with $Provider<AgeSignalReader> {
  AgeSignalReaderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ageSignalReaderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ageSignalReaderHash();

  @$internal
  @override
  $ProviderElement<AgeSignalReader> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AgeSignalReader create(Ref ref) {
    return ageSignalReader(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AgeSignalReader value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AgeSignalReader>(value),
    );
  }
}

String _$ageSignalReaderHash() => r'505c819b44baeb335e85cb2383e1b4737e9512f8';

/// The system's word on the user's age, asked once in a launch, when the app
/// is first in sight: one that the home screen's widget started has no window.

@ProviderFor(DeviceAge)
final deviceAgeProvider = DeviceAgeProvider._();

/// The system's word on the user's age, asked once in a launch, when the app
/// is first in sight: one that the home screen's widget started has no window.
final class DeviceAgeProvider extends $NotifierProvider<DeviceAge, AgeSignal> {
  /// The system's word on the user's age, asked once in a launch, when the app
  /// is first in sight: one that the home screen's widget started has no window.
  DeviceAgeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deviceAgeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deviceAgeHash();

  @$internal
  @override
  DeviceAge create() => DeviceAge();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AgeSignal value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AgeSignal>(value),
    );
  }
}

String _$deviceAgeHash() => r'c8fd387067637f4b30bf7df8dc656a26299555a2';

/// The system's word on the user's age, asked once in a launch, when the app
/// is first in sight: one that the home screen's widget started has no window.

abstract class _$DeviceAge extends $Notifier<AgeSignal> {
  AgeSignal build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AgeSignal, AgeSignal>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AgeSignal, AgeSignal>,
              AgeSignal,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
