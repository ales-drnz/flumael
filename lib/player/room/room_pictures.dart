import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The pictures a room shows of its members, as the room controllers see
/// them: the avatars friends exchange (`friends_images/avatars`, kept by
/// [FriendsController]), so a friend's picture already on disk costs a
/// room nothing, and a picture received in a room is kept the same bounded
/// way and drawn by the same widgets (`FriendPicture`).
///
/// Like a friend's name, this device's picture goes wherever its name
/// goes: into every room it hosts or joins, private session or not — a
/// room shows who is in it.
abstract interface class RoomPictures {
  /// This device's picture key (picked in the user's profile), or null.
  String? myKey();

  /// [key]'s picture, from memory or disk; null when none is kept.
  Future<Uint8List?> read(String key);

  /// Keeps [bytes] as [key]'s picture (refused unless they hash to it),
  /// and tells the widgets showing it.
  Future<void> keep(String key, Uint8List bytes);

  /// Fires when this device's picture may have changed.
  Stream<void> get myKeyChanges;
}

/// The room controllers' [RoomPictures]. A seam: tests that run a real
/// room override it, so no friends node is started for them.
final roomPicturesProvider = Provider<RoomPictures>(_FriendsPictures.new);

class _FriendsPictures implements RoomPictures {
  _FriendsPictures(this._ref);
  final Ref _ref;

  FriendsController get _c => _ref.read(friendsControllerProvider.notifier);

  @override
  String? myKey() => _ref.read(friendsControllerProvider).data.myAvatarKey;

  @override
  Future<Uint8List?> read(String key) async =>
      isFriendImageKey(key) ? await _c.loadAvatar(key) : null;

  @override
  Future<void> keep(String key, Uint8List bytes) => _c.keepAvatar(key, bytes);

  @override
  Stream<void> get myKeyChanges => _c.coverChanges.map((_) {});
}
