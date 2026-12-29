// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_ping_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(serverPing)
final serverPingProvider = ServerPingFamily._();

final class ServerPingProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  ServerPingProvider._({
    required ServerPingFamily super.from,
    required MusicServer super.argument,
  }) : super(
         retry: null,
         name: r'serverPingProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$serverPingHash();

  @override
  String toString() {
    return r'serverPingProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    final argument = this.argument as MusicServer;
    return serverPing(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ServerPingProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$serverPingHash() => r'8646a18697586d4c38d90c27e25d1fa822542395';

final class ServerPingFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<bool>, MusicServer> {
  ServerPingFamily._()
    : super(
        retry: null,
        name: r'serverPingProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ServerPingProvider call(MusicServer server) =>
      ServerPingProvider._(argument: server, from: this);

  @override
  String toString() => r'serverPingProvider';
}
