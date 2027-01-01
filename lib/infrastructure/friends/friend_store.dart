import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// A befriended device, as this device remembers it.
@immutable
class Friend {
  final Uint8List publicKey;
  final String name;
  final int color;
  final String device;

  /// Where its node was last reached, most recent first.
  final List<RoomAddress> addresses;

  /// Last time it was connected (ms since epoch), 0 = never.
  final int lastSeenMs;

  /// This device shares nothing with it (it still sees the name).
  final bool hideMyActivity;

  /// It may join this device's music without asking.
  final bool canJoinWithoutAsking;

  /// What it shared of its history, newest first (a copy, kept offline).
  final List<FriendPlay> history;

  /// What it was playing when last seen.
  final FriendNowPlaying? lastNowPlaying;

  /// Its avatar's key ([FriendStatus.avatarKey]); the picture itself is in
  /// the avatars' [FriendImageStore]. Null: its initial and colour.
  final String? avatarKey;

  const Friend({
    required this.publicKey,
    required this.name,
    this.color = 0,
    this.device = '',
    this.addresses = const [],
    this.lastSeenMs = 0,
    this.hideMyActivity = false,
    this.canJoinWithoutAsking = false,
    this.history = const [],
    this.lastNowPlaying,
    this.avatarKey,
  });

  String get id => roomMemberId(publicKey);

  Friend copyWith({
    String? name,
    int? color,
    String? device,
    List<RoomAddress>? addresses,
    int? lastSeenMs,
    bool? hideMyActivity,
    bool? canJoinWithoutAsking,
    List<FriendPlay>? history,
    FriendNowPlaying? lastNowPlaying,
    String? avatarKey,
    bool clearAvatar = false,
    bool clearLastNowPlaying = false,
  }) => Friend(
    publicKey: publicKey,
    name: name ?? this.name,
    color: color ?? this.color,
    device: device ?? this.device,
    addresses: addresses ?? this.addresses,
    lastSeenMs: lastSeenMs ?? this.lastSeenMs,
    hideMyActivity: hideMyActivity ?? this.hideMyActivity,
    canJoinWithoutAsking: canJoinWithoutAsking ?? this.canJoinWithoutAsking,
    history: history ?? this.history,
    lastNowPlaying: clearLastNowPlaying
        ? null
        : (lastNowPlaying ?? this.lastNowPlaying),
    avatarKey: clearAvatar ? null : (avatarKey ?? this.avatarKey),
  );

  /// [address] first, without duplicates, at most five.
  Friend reachedAt(RoomAddress address) => copyWith(
    addresses: [
      address,
      for (final a in addresses)
        if (a != address) a,
    ].take(5).toList(),
  );

  Map<String, dynamic> toJson() => {
    'key': base64Encode(publicKey),
    'n': name,
    'col': color,
    'dev': device,
    'addr': [for (final a in addresses) '${a.host}|${a.port}'],
    'seen': lastSeenMs,
    if (hideMyActivity) 'hide': true,
    if (canJoinWithoutAsking) 'join': true,
    'hist': [for (final p in history) p.toJson()],
    'now': ?lastNowPlaying?.toJson(),
    'av': ?avatarKey,
  };

  static Friend? fromJson(Object? j) {
    if (j is! Map || j['key'] is! String) return null;
    final Uint8List key;
    try {
      key = base64Decode(j['key'] as String);
    } catch (_) {
      return null;
    }
    if (key.length != 32) return null;
    return Friend(
      publicKey: key,
      name: j['n'] as String? ?? '',
      color: (wireInt(j['col']) ?? 0) % roomAvatarPaletteSize,
      device: j['dev'] as String? ?? '',
      addresses: [
        for (final a in (j['addr'] as List? ?? const []))
          if (a is String && a.contains('|'))
            RoomAddress(
              a.substring(0, a.lastIndexOf('|')),
              int.tryParse(a.substring(a.lastIndexOf('|') + 1)) ??
                  friendDefaultPort,
            ),
      ],
      lastSeenMs: (j['seen'] as num?)?.toInt() ?? 0,
      hideMyActivity: j['hide'] == true,
      canJoinWithoutAsking: j['join'] == true,
      history: [
        for (final p in (j['hist'] as List? ?? const []))
          ?FriendPlay.fromJson(p),
      ],
      lastNowPlaying: FriendNowPlaying.fromJson(j['now']),
      avatarKey: isFriendImageKey(j['av']) ? j['av'] as String : null,
    );
  }
}

/// Someone who asked to be friends (or whom this device asked).
@immutable
class FriendRequest {
  final Uint8List publicKey;
  final String name;
  final int color;
  final String device;
  final RoomAddress? address;
  final int atMs;

  const FriendRequest({
    required this.publicKey,
    required this.name,
    required this.color,
    required this.device,
    required this.atMs,
    this.address,
  });

  String get id => roomMemberId(publicKey);

  Map<String, dynamic> toJson() => {
    'key': base64Encode(publicKey),
    'n': name,
    'col': color,
    'dev': device,
    'at': atMs,
    if (address != null) 'addr': '${address!.host}|${address!.port}',
  };

  static FriendRequest? fromJson(Object? j) {
    if (j is! Map || j['key'] is! String) return null;
    final Uint8List key;
    try {
      key = base64Decode(j['key'] as String);
    } catch (_) {
      return null;
    }
    if (key.length != 32) return null;
    final a = j['addr'];
    return FriendRequest(
      publicKey: key,
      name: j['n'] as String? ?? '',
      color: (wireInt(j['col']) ?? 0) % roomAvatarPaletteSize,
      device: j['dev'] as String? ?? '',
      atMs: (j['at'] as num?)?.toInt() ?? 0,
      address: a is String && a.contains('|')
          ? RoomAddress(
              a.substring(0, a.lastIndexOf('|')),
              int.tryParse(a.substring(a.lastIndexOf('|') + 1)) ??
                  friendDefaultPort,
            )
          : null,
    );
  }
}

/// Somebody this device refuses, as they were when they were blocked. The
/// [id] is the device's, the same for a friend, a request and a room's guest.
@immutable
class BlockedPerson {
  final String id;
  final String name;
  final int color;
  final String device;
  final int atMs;

  const BlockedPerson({
    required this.id,
    required this.name,
    required this.color,
    required this.device,
    required this.atMs,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'n': name,
    'col': color,
    'dev': device,
    'at': atMs,
  };

  static BlockedPerson? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String) return null;
    return BlockedPerson(
      id: j['id'] as String,
      name: j['n'] is String ? j['n'] as String : '',
      color: (wireInt(j['col']) ?? 0) % roomAvatarPaletteSize,
      device: j['dev'] is String ? j['dev'] as String : '',
      atMs: wireInt(j['at']) ?? 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BlockedPerson &&
      other.id == id &&
      other.name == name &&
      other.color == color &&
      other.device == device &&
      other.atMs == atMs;

  @override
  int get hashCode => Object.hash(id, name, color, device, atMs);
}

/// Everything the friends feature keeps on disk.
@immutable
class FriendData {
  final List<Friend> friends;
  final List<FriendRequest> incoming;
  final List<FriendRequest> outgoing;

  /// The ids of those this device stopped being friends with, newest first:
  /// one who was away then still counts it as a friend, and is told when they
  /// come back.
  final List<String> ended;

  /// The most of them remembered.
  static const int maxEnded = 64;

  /// Those this device refuses, newest first: as friends, and in its rooms.
  final List<BlockedPerson> blocked;

  /// This device's own shareable history, newest first.
  final List<FriendPlay> myHistory;

  /// This device's avatar's key (in the avatars' [FriendImageStore]); null:
  /// the initial and colour.
  final String? myAvatarKey;

  const FriendData({
    this.friends = const [],
    this.incoming = const [],
    this.outgoing = const [],
    this.ended = const [],
    this.blocked = const [],
    this.myHistory = const [],
    this.myAvatarKey,
  });

  FriendData copyWith({
    List<Friend>? friends,
    List<FriendRequest>? incoming,
    List<FriendRequest>? outgoing,
    List<String>? ended,
    List<BlockedPerson>? blocked,
    List<FriendPlay>? myHistory,
    String? myAvatarKey,
    bool clearMyAvatar = false,
  }) => FriendData(
    friends: friends ?? this.friends,
    incoming: incoming ?? this.incoming,
    outgoing: outgoing ?? this.outgoing,
    ended: ended ?? this.ended,
    blocked: blocked ?? this.blocked,
    myHistory: myHistory ?? this.myHistory,
    myAvatarKey: clearMyAvatar ? null : (myAvatarKey ?? this.myAvatarKey),
  );

  Friend? friend(String id) {
    for (final f in friends) {
      if (f.id == id) return f;
    }
    return null;
  }

  bool isBlocked(String id) => blocked.any((p) => p.id == id);

  Map<String, dynamic> toJson() => {
    'v': 1,
    'friends': [for (final f in friends) f.toJson()],
    'in': [for (final r in incoming) r.toJson()],
    'out': [for (final r in outgoing) r.toJson()],
    if (ended.isNotEmpty) 'ended': ended,
    if (blocked.isNotEmpty) 'blocked': [for (final p in blocked) p.toJson()],
    'mine': [for (final p in myHistory) p.toJson()],
    'myav': ?myAvatarKey,
  };

  factory FriendData.fromJson(Map<String, dynamic> j) => FriendData(
    friends: [
      for (final f in (j['friends'] as List? ?? const [])) ?Friend.fromJson(f),
    ],
    incoming: [
      for (final r in (j['in'] as List? ?? const []))
        ?FriendRequest.fromJson(r),
    ],
    outgoing: [
      for (final r in (j['out'] as List? ?? const []))
        ?FriendRequest.fromJson(r),
    ],
    ended: [
      for (final id in (j['ended'] as List? ?? const []))
        if (id is String) id,
    ],
    blocked: [
      for (final p in (j['blocked'] as List? ?? const []))
        ?BlockedPerson.fromJson(p),
    ],
    myHistory: [
      for (final p in (j['mine'] as List? ?? const [])) ?FriendPlay.fromJson(p),
    ],
    myAvatarKey: isFriendImageKey(j['myav']) ? j['myav'] as String : null,
  );
}

/// [FriendData] in one JSON file, written atomically (tmp + rename, like
/// every file this app cannot afford to tear) and one write at a time.
class FriendStore {
  FriendStore(this.file);
  final File file;
  Future<void> _queue = Future.value();
  int _tmp = 0;

  /// Where a file that could not be read is put: the friends in it are
  /// nowhere else.
  File get unreadable => File('${file.path}.unreadable');

  bool _keepFile = false;

  /// What is kept, or nothing where the file cannot be read: that one is set
  /// aside ([unreadable]) before anything is written in its place.
  Future<FriendData> load() async {
    if (!await file.exists()) return const FriendData();
    try {
      final j = jsonDecode(await file.readAsString());
      return FriendData.fromJson(Map<String, dynamic>.from(j as Map));
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'friends', context: 'read the store');
      try {
        await file.rename(unreadable.path);
      } catch (e, s) {
        // It stays where it is, and nothing may replace it.
        _keepFile = true;
        ErrorReporter.report(
          e,
          s,
          source: 'friends',
          context: 'set the store aside',
        );
      }
      return const FriendData();
    }
  }

  /// Done when every write asked for so far is.
  Future<void> get idle => _queue;

  Future<void> save(FriendData data) {
    if (_keepFile) return _queue;
    final text = jsonEncode(data.toJson());
    final next = _queue.then((_) async {
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.${_tmp++}.tmp');
      await tmp.writeAsString(text, flush: true);
      await tmp.rename(file.path);
    });
    _queue = next.catchError((_) {});
    return next;
  }
}
