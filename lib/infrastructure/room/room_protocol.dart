import 'dart:convert';

import 'package:flumael/infrastructure/domain/service_capabilities.dart';
import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';
import 'package:flutter/foundation.dart';

part 'room_intent.dart';
part 'room_library_protocol.dart';

/// The wire protocol of a listening room ("Together").
///
/// One host, many guests. The host is the authority and the only source of
/// audio: it serves every track it plays over HTTP (`/stream/…`), so a
/// guest hears exactly the file the host hears, whatever library it came
/// from. Everything else travels as JSON text frames on one WebSocket per
/// guest (`/ws`).
///
/// Pure Dart on purpose — no Riverpod, no Flutter widgets, no sockets —
/// so the message shapes are testable and versioned in one place.
const int roomProtocolVersion = 2;

/// DNS-SD service type a room is advertised under.
const String roomServiceType = '_flumael._tcp';

/// The port a host tries first; another one is taken when it is busy. The
/// port is part of every invite, so a fixed first choice only makes
/// "type the address" easier.
const int roomDefaultPort = 47321;

/// What a guest may do besides listening. The host can change it per
/// person at any time; a new guest starts from the host's default, which
/// out of the box is [listenOnly].
@immutable
class RoomPermissions {
  /// Add tracks to the end of the queue.
  final bool add;

  /// Reorder and remove queue entries, clear what is coming up.
  final bool queue;

  /// Play, pause, seek, skip, shuffle, repeat.
  final bool control;

  const RoomPermissions({
    this.add = false,
    this.queue = false,
    this.control = false,
  });

  static const listenOnly = RoomPermissions();
  static const canAdd = RoomPermissions(add: true);
  static const all = RoomPermissions(add: true, queue: true, control: true);

  RoomPermissions copyWith({bool? add, bool? queue, bool? control}) =>
      RoomPermissions(
        add: add ?? this.add,
        queue: queue ?? this.queue,
        control: control ?? this.control,
      );

  Map<String, dynamic> toJson() => {'a': add, 'q': queue, 'c': control};

  factory RoomPermissions.fromJson(Object? json) {
    if (json is! Map) return listenOnly;
    return RoomPermissions(
      add: json['a'] == true,
      queue: json['q'] == true,
      control: json['c'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RoomPermissions &&
      other.add == add &&
      other.queue == queue &&
      other.control == control;

  @override
  int get hashCode => Object.hash(add, queue, control);

  @override
  String toString() =>
      'RoomPermissions(add: $add, queue: $queue, '
      'control: $control)';
}

/// How a room can be found.
enum RoomVisibility {
  /// Listed to everyone on the network; anyone can ask to come in.
  visible,

  /// Listed, but locked: coming in needs the room's code.
  codeOnly;

  static RoomVisibility parse(Object? v) =>
      v == 'code' ? RoomVisibility.codeOnly : RoomVisibility.visible;

  String get wire => this == RoomVisibility.codeOnly ? 'code' : 'visible';
}

/// How well a guest is following the host, as the guest reports it.
enum RoomSyncState {
  /// Not reported yet.
  unknown,

  /// Within the tolerance.
  inSync,

  /// Seeking or loading to catch up.
  aligning;

  static RoomSyncState parse(Object? v) => switch (v) {
    'ok' => RoomSyncState.inSync,
    'align' => RoomSyncState.aligning,
    _ => RoomSyncState.unknown,
  };

  String get wire => switch (this) {
    RoomSyncState.inSync => 'ok',
    RoomSyncState.aligning => 'align',
    RoomSyncState.unknown => 'unknown',
  };
}

/// Someone in the room — the host included.
@immutable
class RoomMember {
  /// Stable for this room: derived from the device key.
  final String id;
  final String name;

  /// Index into the avatar palette ([roomAvatarPaletteSize] colours).
  final int color;

  /// What the device calls itself ("Laptop", "Phone").
  final String device;

  final bool isHost;
  final RoomPermissions permissions;
  final RoomSyncState sync;

  /// Last reported distance from the host's position, in milliseconds.
  final int? offsetMs;

  /// Their picture's key ([isFriendImageKey]: a hash of its bytes, the
  /// same key friends use), or null — the initial on [color]. Announced by
  /// the host only once it holds the bytes, which a guest then fetches
  /// from the host's `/avatar/<token>/<key>` (see `RoomServer`). An older
  /// peer neither sends nor reads it: initials.
  final String? avatarKey;

  const RoomMember({
    required this.id,
    required this.name,
    required this.color,
    required this.device,
    this.isHost = false,
    this.permissions = RoomPermissions.listenOnly,
    this.sync = RoomSyncState.unknown,
    this.offsetMs,
    this.avatarKey,
  });

  RoomMember copyWith({
    String? name,
    int? color,
    RoomPermissions? permissions,
    RoomSyncState? sync,
    int? offsetMs,
    String? avatarKey,
    bool clearAvatar = false,
  }) => RoomMember(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    device: device,
    isHost: isHost,
    permissions: permissions ?? this.permissions,
    sync: sync ?? this.sync,
    offsetMs: offsetMs ?? this.offsetMs,
    avatarKey: clearAvatar ? null : avatarKey ?? this.avatarKey,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'n': name,
    'col': color,
    'dev': device,
    if (isHost) 'host': true,
    'p': permissions.toJson(),
    's': sync.wire,
    if (offsetMs != null) 'off': offsetMs,
    'av': ?avatarKey,
  };

  factory RoomMember.fromJson(Map<String, dynamic> j) => RoomMember(
    id: j['id'] as String,
    name: clipText(j['n'] as String? ?? '', 40),
    color: wireInt(j['col']) ?? 0,
    device: clipText(j['dev'] as String? ?? '', 40),
    isHost: j['host'] == true,
    permissions: RoomPermissions.fromJson(j['p']),
    sync: RoomSyncState.parse(j['s']),
    offsetMs: wireInt(j['off']),
    // A key becomes a file name: nothing but 16 hex digits is taken.
    avatarKey: isFriendImageKey(j['av']) ? j['av'] as String : null,
  );

  @override
  bool operator ==(Object other) =>
      other is RoomMember &&
      other.id == id &&
      other.name == name &&
      other.color == color &&
      other.device == device &&
      other.isHost == isHost &&
      other.permissions == permissions &&
      other.sync == sync &&
      other.offsetMs == offsetMs &&
      other.avatarKey == avatarKey;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    color,
    device,
    isHost,
    permissions,
    sync,
    offsetMs,
    avatarKey,
  );
}

/// How many colours a member without a picture can have. A device draws its
/// own once; an older version folds one it does not know into its five.
const int roomAvatarPaletteSize = 12;

/// The first of them, which a fingerprint's symbols are drawn in. Never
/// changed: two people compare them by eye, whatever version each has.
const int roomFingerprintColors = 5;

/// One entry of the room's queue. [key] tells two entries of the same
/// track apart; it is what guests address entries by.
@immutable
class RoomTrack {
  final String key;
  final String itemId;
  final String title;
  final String? artist;
  final String? album;
  final String? albumId;
  final String? artistId;
  final int? durationMs;

  /// Member id of whoever put it in the queue (null: the host's own queue).
  final String? addedBy;

  const RoomTrack({
    required this.key,
    required this.itemId,
    required this.title,
    this.artist,
    this.album,
    this.albumId,
    this.artistId,
    this.durationMs,
    this.addedBy,
  });

  /// The entity a guest plays it as. Ids are the host's: they mean nothing
  /// to the guest's own server, which is why a room track is never looked
  /// up there (see `PlayableTrack.room`).
  MediaEntity toEntity() => MediaEntity(
    id: itemId,
    name: title,
    type: MediaItemType.song,
    artist: artist,
    album: album,
    albumId: albumId,
    artistId: artistId,
    durationTicks: durationMs == null ? null : durationMs! * 10000,
    artistNames: artist == null ? const [] : [artist!],
  );

  Map<String, dynamic> toJson() => {
    'k': key,
    'id': itemId,
    't': title,
    if (artist != null) 'ar': artist,
    if (album != null) 'al': album,
    if (albumId != null) 'alId': albumId,
    if (artistId != null) 'arId': artistId,
    if (durationMs != null) 'd': durationMs,
    if (addedBy != null) 'by': addedBy,
  };

  factory RoomTrack.fromJson(Map<String, dynamic> j) => RoomTrack(
    key: j['k'] as String,
    itemId: j['id'] as String,
    title: j['t'] as String? ?? '',
    artist: j['ar'] as String?,
    album: j['al'] as String?,
    albumId: j['alId'] as String?,
    artistId: j['arId'] as String?,
    durationMs: wireInt(j['d']),
    addedBy: j['by'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is RoomTrack &&
      other.key == key &&
      other.itemId == itemId &&
      other.title == title &&
      other.artist == artist &&
      other.album == album &&
      other.albumId == albumId &&
      other.artistId == artistId &&
      other.durationMs == durationMs &&
      other.addedBy == addedBy;

  @override
  int get hashCode => Object.hash(
    key,
    itemId,
    title,
    artist,
    album,
    albumId,
    artistId,
    durationMs,
    addedBy,
  );
}

/// Where the host's playhead is, stamped with the host's clock.
///
/// A guest turns it into "where should I be now" with [positionAt] and
/// the clock offset it measured ([RoomClockSync]).
@immutable
class RoomClock {
  /// The entry playing (null: nothing loaded).
  final String? current;
  final int positionMs;

  /// The host's monotonic clock when [positionMs] was read.
  final int hostMs;
  final bool playing;
  final double rate;

  const RoomClock({
    this.current,
    this.positionMs = 0,
    this.hostMs = 0,
    this.playing = false,
    this.rate = 1,
  });

  /// The position at host time [hostNowMs], extrapolated while playing.
  int positionAt(int hostNowMs) {
    if (!playing) return positionMs;
    final elapsed = hostNowMs - hostMs;
    if (elapsed <= 0) return positionMs;
    return positionMs + (elapsed * rate).round();
  }

  Map<String, dynamic> toJson() => {
    'cur': current,
    'pos': positionMs,
    'at': hostMs,
    'play': playing,
    'rate': rate,
  };

  factory RoomClock.fromJson(Map<String, dynamic> j) => RoomClock(
    current: j['cur'] as String?,
    positionMs: wireInt(j['pos']) ?? 0,
    hostMs: wireInt(j['at']) ?? 0,
    playing: j['play'] == true,
    rate: (j['rate'] as num?)?.toDouble() ?? 1,
  );

  @override
  bool operator ==(Object other) =>
      other is RoomClock &&
      other.current == current &&
      other.positionMs == positionMs &&
      other.hostMs == hostMs &&
      other.playing == playing &&
      other.rate == rate;

  @override
  int get hashCode => Object.hash(current, positionMs, hostMs, playing, rate);
}

/// Everything a guest shows except the playhead (that is [RoomClock],
/// sent far more often).
@immutable
class RoomState {
  final String name;
  final RoomVisibility visibility;
  final List<RoomMember> members;
  final List<RoomTrack> queue;

  /// What the host shares of its library (null: a host older than room
  /// mode).
  final RoomLibraryShare? library;

  const RoomState({
    required this.name,
    this.visibility = RoomVisibility.visible,
    this.members = const [],
    this.queue = const [],
    this.library,
  });

  RoomMember? get host {
    for (final m in members) {
      if (m.isHost) return m;
    }
    return null;
  }

  RoomMember? member(String id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'vis': visibility.wire,
    'members': [for (final m in members) m.toJson()],
    'queue': [for (final t in queue) t.toJson()],
    if (library != null) 'lib': library!.toJson(),
  };

  factory RoomState.fromJson(Map<String, dynamic> j) => RoomState(
    name: clipText(j['name'] as String? ?? '', 60),
    visibility: RoomVisibility.parse(j['vis']),
    members: [
      for (final m in (j['members'] as List? ?? const []))
        if (m is Map) RoomMember.fromJson(Map<String, dynamic>.from(m)),
    ],
    queue: [
      for (final t in (j['queue'] as List? ?? const []))
        if (t is Map) RoomTrack.fromJson(Map<String, dynamic>.from(t)),
    ],
    library: RoomLibraryShare.fromJson(j['lib']),
  );

  @override
  bool operator ==(Object other) =>
      other is RoomState &&
      other.name == name &&
      other.visibility == visibility &&
      listEquals(other.members, members) &&
      listEquals(other.queue, queue) &&
      other.library == library;

  @override
  int get hashCode => Object.hash(
    name,
    visibility,
    Object.hashAll(members),
    Object.hashAll(queue),
    library,
  );
}

/// Why the host turned a guest away (or sent it away).
enum RoomRejection {
  /// The host said no.
  declined,

  /// Wrong or missing code for a code-only room.
  code,

  /// Too many attempts from this address.
  tooMany,

  /// The guest speaks another protocol version.
  version,

  /// The signature over the challenge did not verify.
  identity,

  /// The host closed the room.
  ended,

  /// The host removed this guest.
  kicked;

  static RoomRejection parse(Object? v) => RoomRejection.values.firstWhere(
    (r) => r.name == v,
    orElse: () => RoomRejection.declined,
  );
}

/// Encodes one frame. Every frame is a JSON object with a type `t`.
String encodeRoomFrame(String type, [Map<String, dynamic>? body]) =>
    jsonEncode({'t': type, ...?body});

/// Decodes one frame, or null for anything that is not a JSON object with a
/// string `t` — a frame from a buggy or hostile peer is dropped, never
/// thrown into the connection's listener.
({String type, Map<String, dynamic> body})? decodeRoomFrame(
  Object? raw, {
  int maxLength = roomMaxFrameLength,
}) {
  if (raw is! String || raw.length > maxLength) return null;
  try {
    final json = jsonDecode(raw);
    if (json is! Map) return null;
    final type = json['t'];
    if (type is! String) return null;
    return (type: type, body: Map<String, dynamic>.from(json));
  } on FormatException {
    return null;
  }
}

/// A search answer for a big library is the largest frame there is; 4 MB
/// is far above it and still bounds what a peer can make us parse. The
/// sockets refuse a longer frame while it arrives ([decodeRoomFrame] alone
/// would see it only once all of it was in memory).
const int roomMaxFrameLength = 4 * 1024 * 1024;

/// What a guest takes from the host it chose, whose state holds the whole
/// queue: about 30,000 songs.
const int roomMaxHostFrameLength = 2 * roomMaxFrameLength;
