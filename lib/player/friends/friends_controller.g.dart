// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'friends_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Where friends, requests and the shared histories are kept: one JSON
/// file in the app's support directory (not per server — friends are
/// people, not libraries).

@ProviderFor(friendsStoreFile)
final friendsStoreFileProvider = FriendsStoreFileProvider._();

/// Where friends, requests and the shared histories are kept: one JSON
/// file in the app's support directory (not per server — friends are
/// people, not libraries).

final class FriendsStoreFileProvider
    extends $FunctionalProvider<AsyncValue<File>, File, FutureOr<File>>
    with $FutureModifier<File>, $FutureProvider<File> {
  /// Where friends, requests and the shared histories are kept: one JSON
  /// file in the app's support directory (not per server — friends are
  /// people, not libraries).
  FriendsStoreFileProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'friendsStoreFileProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$friendsStoreFileHash();

  @$internal
  @override
  $FutureProviderElement<File> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<File> create(Ref ref) {
    return friendsStoreFile(ref);
  }
}

String _$friendsStoreFileHash() => r'df6fbdfff02e902a6cbb1f3561ca4f857f47f40d';

/// Friends: who they are, whether they are around, what they are playing
/// and played, and listening with them.
///
/// Every device runs a [FriendNode]; friends' devices connect to it
/// directly, prove their keys, and push their status as it changes. Links
/// are tried from both sides (each keeps trying the friends it cannot
/// reach, less and less often), so whichever device can reach the other makes the
/// connection. Nothing goes through a server, so a friend who is offline
/// is seen as they were last time — their history is a copy.

@ProviderFor(FriendsController)
final friendsControllerProvider = FriendsControllerProvider._();

/// Friends: who they are, whether they are around, what they are playing
/// and played, and listening with them.
///
/// Every device runs a [FriendNode]; friends' devices connect to it
/// directly, prove their keys, and push their status as it changes. Links
/// are tried from both sides (each keeps trying the friends it cannot
/// reach, less and less often), so whichever device can reach the other makes the
/// connection. Nothing goes through a server, so a friend who is offline
/// is seen as they were last time — their history is a copy.
final class FriendsControllerProvider
    extends $NotifierProvider<FriendsController, FriendsState> {
  /// Friends: who they are, whether they are around, what they are playing
  /// and played, and listening with them.
  ///
  /// Every device runs a [FriendNode]; friends' devices connect to it
  /// directly, prove their keys, and push their status as it changes. Links
  /// are tried from both sides (each keeps trying the friends it cannot
  /// reach, less and less often), so whichever device can reach the other makes the
  /// connection. Nothing goes through a server, so a friend who is offline
  /// is seen as they were last time — their history is a copy.
  FriendsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'friendsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$friendsControllerHash();

  @$internal
  @override
  FriendsController create() => FriendsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FriendsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FriendsState>(value),
    );
  }
}

String _$friendsControllerHash() => r'd35fadefdfac6f478f8f076f2d77ee95c373678f';

/// Friends: who they are, whether they are around, what they are playing
/// and played, and listening with them.
///
/// Every device runs a [FriendNode]; friends' devices connect to it
/// directly, prove their keys, and push their status as it changes. Links
/// are tried from both sides (each keeps trying the friends it cannot
/// reach, less and less often), so whichever device can reach the other makes the
/// connection. Nothing goes through a server, so a friend who is offline
/// is seen as they were last time — their history is a copy.

abstract class _$FriendsController extends $Notifier<FriendsState> {
  FriendsState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<FriendsState, FriendsState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<FriendsState, FriendsState>,
              FriendsState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
