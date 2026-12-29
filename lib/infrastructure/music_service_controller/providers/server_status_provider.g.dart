// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_status_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// A Riverpod provider to manage the connection status per server ID.
/// Used directly by the UI to show connection loops and feedback.

@ProviderFor(ServerStatus)
final serverStatusProvider = ServerStatusProvider._();

/// A Riverpod provider to manage the connection status per server ID.
/// Used directly by the UI to show connection loops and feedback.
final class ServerStatusProvider
    extends
        $NotifierProvider<ServerStatus, Map<String, ServerConnectionStatus>> {
  /// A Riverpod provider to manage the connection status per server ID.
  /// Used directly by the UI to show connection loops and feedback.
  ServerStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'serverStatusProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$serverStatusHash();

  @$internal
  @override
  ServerStatus create() => ServerStatus();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, ServerConnectionStatus> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, ServerConnectionStatus>>(
        value,
      ),
    );
  }
}

String _$serverStatusHash() => r'2def0e70c2476eb304e3c2b3bdf56562a0b8f8fd';

/// A Riverpod provider to manage the connection status per server ID.
/// Used directly by the UI to show connection loops and feedback.

abstract class _$ServerStatus
    extends $Notifier<Map<String, ServerConnectionStatus>> {
  Map<String, ServerConnectionStatus> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              Map<String, ServerConnectionStatus>,
              Map<String, ServerConnectionStatus>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                Map<String, ServerConnectionStatus>,
                Map<String, ServerConnectionStatus>
              >,
              Map<String, ServerConnectionStatus>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
