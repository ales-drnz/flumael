import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/friends/friend_node.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// The pictures friends exchange, kept on disk by their opaque key: covers
/// and avatars, friends' and this device's own.
///
/// Knows no Riverpod and nothing of who may see what: `FriendsController`
/// answers for both, and hands over the messages of a friend's link.
class FriendPictures {
  FriendPictures({
    required this.data,
    required this.isMounted,
    required this.artworkOf,
    required this.readArtwork,
    required this.sharedCovers,
    required this.saveMyAvatarKey,
  });

  /// The friends, and this device's own avatar key.
  final FriendData Function() data;

  /// Whether the controller is still there after an await.
  final bool Function() isMounted;

  /// The cover of a track of this device; null when it has none.
  final ArtworkRef? Function(PlayableTrack track) artworkOf;

  /// The bytes of a cover of this device; null when there are none.
  final Future<Uint8List?> Function(ArtworkRef art) readArtwork;

  /// The cover keys a friend may ask for.
  final Set<String> Function(Friend friend) sharedCovers;

  /// Keeps this device's avatar key (null: none) and tells the friends.
  final void Function(String? key) saveMyAvatarKey;

  /// Covers — friends' and this device's own, the ones it shares — on
  /// disk by their opaque key (`friends_images/covers`), and friends'
  /// avatars (`friends_images/avatars`, with this device's own). Bounded.
  FriendImageStore? _covers;
  FriendImageStore? _avatars;

  /// Pictures asked for in this session, so a friend that has none to send
  /// is not asked again on every status beat.
  final Set<String> _coversAsked = {};
  final Set<String> _avatarsAsked = {};

  /// This device's own covers being made, by key.
  final Map<String, Future<void>> _myCoverJobs = {};

  final _changes = StreamController<String>.broadcast();

  /// The key of each picture, cover or avatar, that arrives or goes.
  Stream<String> get changes => _changes.stream;

  /// Makes the square thumbnail friends exchange (a picked avatar, a
  /// shared cover). Replaceable in tests.
  @visibleForTesting
  static Future<Uint8List?> Function(Uint8List bytes) makeThumbnail = (b) =>
      transcodeSquareThumbnail(b);

  /// Keeps the pictures under `<base>/{covers,avatars}`.
  void open(String base) {
    _covers = FriendImageStore(Directory('$base/covers'), maxFiles: 600);
    _avatars = FriendImageStore(Directory('$base/avatars'), maxFiles: 200);
  }

  /// A cover already in memory (null: not yet read, or none).
  Uint8List? coverNow(String? key) => key == null ? null : _covers?.peek(key);

  /// A cover from disk, when it was received (or made) once.
  Future<Uint8List?> loadCover(String key) async => _covers?.read(key);

  /// An avatar already in memory.
  Uint8List? avatarNow(String? key) => key == null ? null : _avatars?.peek(key);

  /// An avatar from disk.
  Future<Uint8List?> loadAvatar(String key) async => _avatars?.read(key);

  /// Says that [key]'s picture changed.
  void announce(String key) => _changes.add(key);

  // ── Covers ───────────────────────────────────────────────────────────

  /// What [track]'s cover is called between friends: an opaque hash, so
  /// no server id or item id travels.
  String? coverKeyOf(PlayableTrack track) {
    final art = artworkOf(track);
    return art == null ? null : friendImageKeyOf(art.toString());
  }

  /// Makes this device's small copy of [track]'s cover, once per cover, so
  /// friends can be sent it — now, or later for a listen in the history.
  void prepareCover(PlayableTrack track) {
    final key = coverKeyOf(track);
    final store = _covers;
    if (key == null || store == null || _myCoverJobs.containsKey(key)) return;
    _myCoverJobs[key] = _makeCover(store, key, track).catchError((
      Object e,
      StackTrace s,
    ) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'friends',
        key: 'own-cover',
        context: 'making a shared cover',
      );
    });
  }

  Future<void> _makeCover(
    FriendImageStore store,
    String key,
    PlayableTrack track,
  ) async {
    if (await store.contains(key) || !isMounted()) return;
    final art = artworkOf(track);
    if (art == null) return;
    final bytes = await readArtwork(art);
    if (bytes == null) return;
    final thumb = await makeThumbnail(bytes);
    if (thumb == null) return;
    await store.put(key, thumb);
  }

  /// Answers a friend that asked for the cover [key]. One it may not have
  /// ([sharedCovers]) is not answered.
  Future<void> sendCover(FriendLink link, Object? key) async {
    final f = data().friend(link.peerId);
    final store = _covers;
    if (key is! String || !isFriendImageKey(key) || f == null) return;
    if (store == null || !sharedCovers(f).contains(key)) return;
    try {
      // Asked for while it is being made: wait for it.
      await _myCoverJobs[key];
      final bytes = await store.read(key);
      if (bytes == null || !link.isOpen) return;
      link.send('cover', {'key': key, 'b64': base64Encode(bytes)});
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'friends',
        key: 'send-cover',
        context: 'sending a cover',
      );
    }
  }

  /// Asks [link] for the covers among [keys] this device does not have,
  /// once per session each.
  Future<void> wantCovers(FriendLink link, List<String> keys) async {
    final store = _covers;
    if (store == null) return;
    for (final key in keys.toSet()) {
      if (!isFriendImageKey(key) || _coversAsked.contains(key)) continue;
      if (await store.contains(key)) continue;
      if (_coversAsked.length > 4000) _coversAsked.clear();
      if (!link.isOpen) return;
      _coversAsked.add(key);
      link.send('coverReq', {'key': key});
    }
  }

  /// A cover a friend sent.
  Future<void> onCover(Object? key, Object? b64) async {
    // Only what was asked for, only a picture, only small.
    if (key is! String || !_coversAsked.contains(key)) return;
    final bytes = decodeFriendImage(b64);
    if (bytes == null) return;
    try {
      if (await _covers?.put(key, bytes) ?? false) _changes.add(key);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'friends',
        key: 'keep-cover',
        context: 'keeping a cover',
      );
    }
  }

  // ── Avatars ──────────────────────────────────────────────────────────

  /// Asks [link] for the avatar [key] when this device does not have it,
  /// once per session.
  Future<void> wantAvatar(FriendLink link, String? key) async {
    final store = _avatars;
    if (key == null || store == null || _avatarsAsked.contains(key)) return;
    if (await store.contains(key)) return;
    if (!link.isOpen) return;
    _avatarsAsked.add(key);
    link.send('avatarReq', {'key': key});
  }

  /// Answers a friend that asked for this device's avatar.
  Future<void> sendAvatar(FriendLink link, Object? key) async {
    final mine = data().myAvatarKey;
    if (mine == null || key != mine) return;
    final bytes = await _avatars?.read(mine);
    if (bytes == null || !link.isOpen) return;
    link.send('avatar', {'key': mine, 'b64': base64Encode(bytes)});
  }

  /// An avatar the friend [friendId] sent.
  Future<void> onAvatar(String friendId, Object? key, Object? b64) async {
    // The friend's current avatar only, and the bytes must be what its key
    // names (it is a hash of them).
    final f = data().friend(friendId);
    if (f == null || key is! String || f.avatarKey != key) return;
    final bytes = decodeFriendImage(b64);
    if (bytes == null || friendImageKeyOfBytes(bytes) != key) return;
    try {
      if (await _avatars?.put(key, bytes) ?? false) _changes.add(key);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'friends',
        key: 'keep-avatar',
        context: 'keeping an avatar',
      );
    }
  }

  /// Keeps a picture someone showed in a listening room (not a friend's
  /// status): checked against its key, kept with the friends' avatars, the
  /// widgets showing it told. Bounded like them.
  Future<void> keepAvatar(String key, Uint8List bytes) async {
    if (!isFriendImageKey(key) || !isFriendAvatar(key, bytes)) return;
    if (await _avatars?.put(key, bytes) ?? false) _changes.add(key);
  }

  /// Deletes an avatar nobody has any more. A key is what a friend says it is,
  /// so this device's own and another friend's picture stay.
  void dropAvatar(String key) {
    final now = data();
    if (now.myAvatarKey == key) return;
    if (now.friends.any((f) => f.avatarKey == key)) return;
    unawaited(_avatars?.remove(key));
  }

  /// Makes [picked] this device's avatar: a small square JPEG, kept on
  /// disk, shown wherever this device's avatar is, and sent to friends
  /// (each fetches it once by its key). Throws a [FormatException] when it
  /// is not a picture.
  Future<void> setMyAvatar(Uint8List picked) async {
    final store = _avatars;
    if (store == null) return;
    final thumb = await makeThumbnail(picked);
    if (thumb == null || thumb.length > friendImageMaxBytes) {
      throw const FormatException('not a picture');
    }
    final key = friendImageKeyOfBytes(thumb);
    await store.put(key, thumb);
    if (!isMounted()) return;
    final old = data().myAvatarKey;
    saveMyAvatarKey(key);
    if (old != null && old != key) unawaited(store.remove(old));
    _changes.add(key);
  }

  /// Back to the initial and colour; friends hear of it.
  Future<void> removeMyAvatar() async {
    final old = data().myAvatarKey;
    if (old == null) return;
    saveMyAvatarKey(null);
    await _avatars?.remove(old);
    _changes.add(old);
  }
}
