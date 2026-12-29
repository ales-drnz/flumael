// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_host.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// This device's key, loaded (or made) once per run.

@ProviderFor(roomIdentity)
final roomIdentityProvider = RoomIdentityProvider._();

/// This device's key, loaded (or made) once per run.

final class RoomIdentityProvider
    extends
        $FunctionalProvider<
          AsyncValue<RoomIdentity>,
          RoomIdentity,
          FutureOr<RoomIdentity>
        >
    with $FutureModifier<RoomIdentity>, $FutureProvider<RoomIdentity> {
  /// This device's key, loaded (or made) once per run.
  RoomIdentityProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'roomIdentityProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$roomIdentityHash();

  @$internal
  @override
  $FutureProviderElement<RoomIdentity> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<RoomIdentity> create(Ref ref) {
    return roomIdentity(ref);
  }
}

String _$roomIdentityHash() => r'88913bbe7e75c31e516904d4d7828548c4a13678';

/// The room this device hosts — null while it hosts none.
///
/// The host plays as it always does; this mirrors its queue and playhead
/// to the guests ([RoomServer]) and carries out what they ask
/// ([RoomHostDelegate.onIntent]) through the [PlayerController], exactly as
/// if the host had pressed the button. Nothing here ever plays audio.

@ProviderFor(RoomHost)
final roomHostProvider = RoomHostProvider._();

/// The room this device hosts — null while it hosts none.
///
/// The host plays as it always does; this mirrors its queue and playhead
/// to the guests ([RoomServer]) and carries out what they ask
/// ([RoomHostDelegate.onIntent]) through the [PlayerController], exactly as
/// if the host had pressed the button. Nothing here ever plays audio.
final class RoomHostProvider
    extends $NotifierProvider<RoomHost, RoomHostState?> {
  /// The room this device hosts — null while it hosts none.
  ///
  /// The host plays as it always does; this mirrors its queue and playhead
  /// to the guests ([RoomServer]) and carries out what they ask
  /// ([RoomHostDelegate.onIntent]) through the [PlayerController], exactly as
  /// if the host had pressed the button. Nothing here ever plays audio.
  RoomHostProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'roomHostProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$roomHostHash();

  @$internal
  @override
  RoomHost create() => RoomHost();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RoomHostState? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RoomHostState?>(value),
    );
  }
}

String _$roomHostHash() => r'cdb1f3f79c712939d98f80d52716e67f9891e378';

/// The room this device hosts — null while it hosts none.
///
/// The host plays as it always does; this mirrors its queue and playhead
/// to the guests ([RoomServer]) and carries out what they ask
/// ([RoomHostDelegate.onIntent]) through the [PlayerController], exactly as
/// if the host had pressed the button. Nothing here ever plays audio.

abstract class _$RoomHost extends $Notifier<RoomHostState?> {
  RoomHostState? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RoomHostState?, RoomHostState?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RoomHostState?, RoomHostState?>,
              RoomHostState?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
