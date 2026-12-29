// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_guest.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Being a guest in a room — null while this device is in none.
///
/// The guest's player plays the room's queue from the host's audio proxy
/// and follows the host's playhead: [_tick] measures the distance every
/// quarter second and closes it — a percent or two of speed for small
/// gaps (inaudible), a jump for large ones. The guest's own queue is put
/// aside on joining and back (paused) on leaving.

@ProviderFor(RoomGuest)
final roomGuestProvider = RoomGuestProvider._();

/// Being a guest in a room — null while this device is in none.
///
/// The guest's player plays the room's queue from the host's audio proxy
/// and follows the host's playhead: [_tick] measures the distance every
/// quarter second and closes it — a percent or two of speed for small
/// gaps (inaudible), a jump for large ones. The guest's own queue is put
/// aside on joining and back (paused) on leaving.
final class RoomGuestProvider
    extends $NotifierProvider<RoomGuest, RoomGuestState?> {
  /// Being a guest in a room — null while this device is in none.
  ///
  /// The guest's player plays the room's queue from the host's audio proxy
  /// and follows the host's playhead: [_tick] measures the distance every
  /// quarter second and closes it — a percent or two of speed for small
  /// gaps (inaudible), a jump for large ones. The guest's own queue is put
  /// aside on joining and back (paused) on leaving.
  RoomGuestProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'roomGuestProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$roomGuestHash();

  @$internal
  @override
  RoomGuest create() => RoomGuest();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RoomGuestState? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RoomGuestState?>(value),
    );
  }
}

String _$roomGuestHash() => r'acf6f4bed6fc2e3780d1fdf26d95ba75ece18121';

/// Being a guest in a room — null while this device is in none.
///
/// The guest's player plays the room's queue from the host's audio proxy
/// and follows the host's playhead: [_tick] measures the distance every
/// quarter second and closes it — a percent or two of speed for small
/// gaps (inaudible), a jump for large ones. The guest's own queue is put
/// aside on joining and back (paused) on leaving.

abstract class _$RoomGuest extends $Notifier<RoomGuestState?> {
  RoomGuestState? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RoomGuestState?, RoomGuestState?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RoomGuestState?, RoomGuestState?>,
              RoomGuestState?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
