// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'welcome_gate.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the first-run screen is still to be shown: once, and never to who
/// already has a server.

@ProviderFor(WelcomeGate)
final welcomeGateProvider = WelcomeGateProvider._();

/// Whether the first-run screen is still to be shown: once, and never to who
/// already has a server.
final class WelcomeGateProvider extends $NotifierProvider<WelcomeGate, bool> {
  /// Whether the first-run screen is still to be shown: once, and never to who
  /// already has a server.
  WelcomeGateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'welcomeGateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$welcomeGateHash();

  @$internal
  @override
  WelcomeGate create() => WelcomeGate();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$welcomeGateHash() => r'c01e289cc5a7f8472cb12c9e9c9cb766e67a55a2';

/// Whether the first-run screen is still to be shown: once, and never to who
/// already has a server.

abstract class _$WelcomeGate extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
