// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'friends_together.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The ids of everyone in the room this device is in — as host, its
/// members; as a guest, the room's members, host included. A friend whose
/// id is in it is listening *with* this device: nothing offers to join them,
/// and what they play is not news (it is what this device plays).
///
/// A friend's id ([FriendLink.peerId], a hash of their key) is the same as
/// their [RoomMember.id]: both come from the one room identity. So the
/// test is exact.
///
/// Watches the room providers through a string of the sorted ids, so a
/// sync report or a queue edit — the room states change several times a
/// second — does not reach the friends UI; only someone coming or going
/// does.

@ProviderFor(friendsTogether)
final friendsTogetherProvider = FriendsTogetherProvider._();

/// The ids of everyone in the room this device is in — as host, its
/// members; as a guest, the room's members, host included. A friend whose
/// id is in it is listening *with* this device: nothing offers to join them,
/// and what they play is not news (it is what this device plays).
///
/// A friend's id ([FriendLink.peerId], a hash of their key) is the same as
/// their [RoomMember.id]: both come from the one room identity. So the
/// test is exact.
///
/// Watches the room providers through a string of the sorted ids, so a
/// sync report or a queue edit — the room states change several times a
/// second — does not reach the friends UI; only someone coming or going
/// does.

final class FriendsTogetherProvider
    extends $FunctionalProvider<Set<String>, Set<String>, Set<String>>
    with $Provider<Set<String>> {
  /// The ids of everyone in the room this device is in — as host, its
  /// members; as a guest, the room's members, host included. A friend whose
  /// id is in it is listening *with* this device: nothing offers to join them,
  /// and what they play is not news (it is what this device plays).
  ///
  /// A friend's id ([FriendLink.peerId], a hash of their key) is the same as
  /// their [RoomMember.id]: both come from the one room identity. So the
  /// test is exact.
  ///
  /// Watches the room providers through a string of the sorted ids, so a
  /// sync report or a queue edit — the room states change several times a
  /// second — does not reach the friends UI; only someone coming or going
  /// does.
  FriendsTogetherProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'friendsTogetherProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$friendsTogetherHash();

  @$internal
  @override
  $ProviderElement<Set<String>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Set<String> create(Ref ref) {
    return friendsTogether(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<String>>(value),
    );
  }
}

String _$friendsTogetherHash() => r'477c2332adece296fee89831fb40eae6bf6d1f89';
