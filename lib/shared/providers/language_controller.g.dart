// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'language_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The language the user picked, or null: the system's, which falls back to
/// English where the app does not speak it.

@ProviderFor(LanguageController)
final languageControllerProvider = LanguageControllerProvider._();

/// The language the user picked, or null: the system's, which falls back to
/// English where the app does not speak it.
final class LanguageControllerProvider
    extends $NotifierProvider<LanguageController, Locale?> {
  /// The language the user picked, or null: the system's, which falls back to
  /// English where the app does not speak it.
  LanguageControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'languageControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$languageControllerHash();

  @$internal
  @override
  LanguageController create() => LanguageController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Locale? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Locale?>(value),
    );
  }
}

String _$languageControllerHash() =>
    r'e7d9a04f44a33f86c10877d3bf215c75264e5e42';

/// The language the user picked, or null: the system's, which falls back to
/// English where the app does not speak it.

abstract class _$LanguageController extends $Notifier<Locale?> {
  Locale? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Locale?, Locale?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Locale?, Locale?>,
              Locale?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
