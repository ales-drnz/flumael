import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';
import 'package:flutter/foundation.dart';

/// The friends protocol: what two befriended devices tell each other.
///
/// There is no server. Each device runs a small node ([FriendNode]) that
/// its friends connect to directly — over the LAN or a virtual network —
/// and the two exchange what each is listening to now ([FriendStatus]) and
/// what it listened to lately ([FriendPlay]). A friend is a public key both
/// sides accepted; everything else (name, colour, addresses) is a label.
///
/// Pure Dart, like the room protocol beside it.
const int friendProtocolVersion = 2;

/// DNS-SD type a node is announced under (at most 15 characters).
const String friendServiceType = '_flumael-fr._tcp';

/// The port a node tries first; the friend link carries the real one.
const int friendDefaultPort = 47322;

/// The longest frame a friends link takes: a 128 KB avatar in base64, or a
/// history of 500 listens. The socket refuses more while it arrives, and
/// this node is reachable by strangers.
const int friendMaxFrameLength = 512 * 1024;

/// What a device is playing right now, as its friends see it.
@immutable
class FriendNowPlaying {
  final String title;
  final String? artist;
  final String? album;
  final int? durationMs;
  final int positionMs;

  /// When [positionMs] was read, in the sender's wall-clock milliseconds
  /// since the epoch (good enough for a progress bar).
  final int atMs;
  final bool playing;

  /// Identifies the cover, so a receiver asks for it ('cover') only once.
  final String? coverKey;

  const FriendNowPlaying({
    required this.title,
    this.artist,
    this.album,
    this.durationMs,
    this.positionMs = 0,
    this.atMs = 0,
    this.playing = true,
    this.coverKey,
  });

  Map<String, dynamic> toJson() => {
    't': title,
    'ar': ?artist,
    'al': ?album,
    'd': ?durationMs,
    'pos': positionMs,
    'at': atMs,
    'play': playing,
    'cov': ?coverKey,
  };

  static FriendNowPlaying? fromJson(Object? j) {
    if (j is! Map || j['t'] is! String) return null;
    return FriendNowPlaying(
      title: clipText(j['t'] as String, 200),
      artist: _words(j['ar'], 200),
      album: _words(j['al'], 200),
      durationMs: wireInt(j['d']),
      positionMs: wireInt(j['pos']) ?? 0,
      atMs: wireInt(j['at']) ?? 0,
      playing: j['play'] != false,
      coverKey: _key(j['cov']),
    );
  }

  /// Whether [other] says the same but for the place in the track, which
  /// moves with every status.
  bool sameButForPosition(FriendNowPlaying? other) =>
      other != null &&
      other.title == title &&
      other.artist == artist &&
      other.album == album &&
      other.durationMs == durationMs &&
      other.playing == playing &&
      other.coverKey == coverKey;

  @override
  bool operator ==(Object other) =>
      other is FriendNowPlaying &&
      other.title == title &&
      other.artist == artist &&
      other.album == album &&
      other.durationMs == durationMs &&
      other.positionMs == positionMs &&
      other.atMs == atMs &&
      other.playing == playing &&
      other.coverKey == coverKey;

  @override
  int get hashCode => Object.hash(
    title,
    artist,
    album,
    durationMs,
    positionMs,
    atMs,
    playing,
    coverKey,
  );
}

/// A room a friend hosts, with what is needed to walk in.
@immutable
class FriendRoom {
  final String name;
  final int port;
  final int count;

  /// The room's code, when it is locked (a friend is trusted with it).
  final String? code;

  const FriendRoom({
    required this.name,
    required this.port,
    this.count = 1,
    this.code,
  });

  Map<String, dynamic> toJson() => {
    'n': name,
    'p': port,
    'c': count,
    'code': ?code,
  };

  static FriendRoom? fromJson(Object? j) {
    if (j is! Map) return null;
    final port = wireInt(j['p']);
    if (port == null || port <= 0 || port > 65535) return null;
    return FriendRoom(
      name: clipText(wireText(j['n']) ?? '', 60),
      port: port,
      count: wireInt(j['c']) ?? 1,
      code: _words(j['code'], 32),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FriendRoom &&
      other.name == name &&
      other.port == port &&
      other.count == count &&
      other.code == code;

  @override
  int get hashCode => Object.hash(name, port, count, code);
}

/// A room a friend is a *guest* in: whose it is and what it is called —
/// never its code or address (those are the host's to give). Friends who
/// are in the same room are shown as one room, keyed on [hostId]; the host
/// id is the host's device id, which is also its friend id.
@immutable
class FriendInRoom {
  final String hostId;
  final String name;

  /// The host's display name, for "In a room hosted by …" when the host is
  /// not a friend of the receiver.
  final String? hostName;

  const FriendInRoom({required this.hostId, required this.name, this.hostName});

  Map<String, dynamic> toJson() => {'h': hostId, 'n': name, 'hn': ?hostName};

  static FriendInRoom? fromJson(Object? j) {
    if (j is! Map) return null;
    final h = wireText(j['h']);
    if (h == null) return null;
    final hn = wireText(j['hn']);
    return FriendInRoom(
      hostId: clipText(h, 128),
      name: clipText(wireText(j['n']) ?? '', 60),
      hostName: hn == null ? null : clipText(hn, 40),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FriendInRoom &&
      other.hostId == hostId &&
      other.name == name &&
      other.hostName == hostName;

  @override
  int get hashCode => Object.hash(hostId, name, hostName);
}

/// Who a friend is and what it is doing now.
@immutable
class FriendStatus {
  final String name;
  final int color;
  final String device;

  /// Null: nothing playing, or not shared (a private session).
  final FriendNowPlaying? nowPlaying;

  /// Null: not hosting a room.
  final FriendRoom? room;

  /// Null: not a guest in anyone's room (or not shared).
  final FriendInRoom? inRoom;

  /// The friend lets this device join without asking.
  final bool joinWithoutAsking;

  /// Their avatar's key (a hash of its bytes, asked for with 'avatarReq');
  /// null: no picture, their initial and colour.
  final String? avatarKey;

  const FriendStatus({
    required this.name,
    this.color = 0,
    this.device = '',
    this.nowPlaying,
    this.room,
    this.inRoom,
    this.joinWithoutAsking = false,
    this.avatarKey,
  });

  Map<String, dynamic> toJson() => {
    'n': name,
    'col': color,
    'dev': device,
    'now': ?nowPlaying?.toJson(),
    'room': ?room?.toJson(),
    'in': ?inRoom?.toJson(),
    if (joinWithoutAsking) 'join': true,
    'av': ?avatarKey,
  };

  factory FriendStatus.fromJson(Map<String, dynamic> j) => FriendStatus(
    name: clipText(wireText(j['n']) ?? '', 40),
    color: (wireInt(j['col']) ?? 0) % roomAvatarPaletteSize,
    device: clipText(wireText(j['dev']) ?? '', 40),
    nowPlaying: FriendNowPlaying.fromJson(j['now']),
    room: FriendRoom.fromJson(j['room']),
    inRoom: FriendInRoom.fromJson(j['in']),
    joinWithoutAsking: j['join'] == true,
    avatarKey: _key(j['av']),
  );

  @override
  bool operator ==(Object other) =>
      other is FriendStatus &&
      other.name == name &&
      other.color == color &&
      other.device == device &&
      other.nowPlaying == nowPlaying &&
      other.room == room &&
      other.inRoom == inRoom &&
      other.joinWithoutAsking == joinWithoutAsking &&
      other.avatarKey == avatarKey;

  @override
  int get hashCode => Object.hash(
    name,
    color,
    device,
    nowPlaying,
    room,
    inRoom,
    joinWithoutAsking,
    avatarKey,
  );
}

/// One listen, as it is shared: names only. Ids mean nothing on another
/// device's server — matching across libraries goes by names
/// ([friendMatchKey]).
@immutable
class FriendPlay {
  final String title;
  final String? artist;
  final String? album;

  /// When it was played, milliseconds since the epoch (UTC).
  final int atMs;

  /// Its cover's key, as in [FriendNowPlaying.coverKey]: a receiver asks
  /// for it once ('coverReq') and keeps it on disk, so a listen of days ago
  /// shows its cover with the friend offline.
  final String? coverKey;

  const FriendPlay({
    required this.title,
    required this.atMs,
    this.artist,
    this.album,
    this.coverKey,
  });

  Map<String, dynamic> toJson() => {
    't': title,
    'ar': ?artist,
    'al': ?album,
    'at': atMs,
    'cov': ?coverKey,
  };

  static FriendPlay? fromJson(Object? j) {
    if (j is! Map || j['t'] is! String) return null;
    final at = wireInt(j['at']);
    if (at == null) return null;
    return FriendPlay(
      title: clipText(j['t'] as String, 200),
      artist: _words(j['ar'], 200),
      album: _words(j['al'], 200),
      atMs: at,
      coverKey: _key(j['cov']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FriendPlay &&
      other.title == title &&
      other.artist == artist &&
      other.album == album &&
      other.atMs == atMs &&
      other.coverKey == coverKey;

  @override
  int get hashCode => Object.hash(title, artist, album, atMs, coverKey);
}

/// How far back a history goes, in days and in tracks: what a device keeps of
/// its own and of its friends', and what it sends them.
const int friendHistoryDays = 30;
const int friendHistoryMax = 500;

/// Keeps the plays within [friendHistoryDays] and [friendHistoryMax],
/// newest first.
List<FriendPlay> trimHistory(Iterable<FriendPlay> plays, {required int nowMs}) {
  final cutoff = nowMs - friendHistoryDays * Duration.millisecondsPerDay;
  final list = [
    for (final p in plays)
      if (p.atMs >= cutoff && p.atMs <= nowMs + Duration.millisecondsPerHour) p,
  ]..sort((a, b) => b.atMs.compareTo(a.atMs));
  return list.length > friendHistoryMax
      ? list.sublist(0, friendHistoryMax)
      : list;
}

/// The key two libraries' copies of the same album share, from names:
/// "Neon Harbour" + "Il lungo inverno (Remastered 2011)" and "neon harbour"
/// + "Il Lungo Inverno" meet. A wrong match costs an avatar on the wrong
/// album, never a wrong sound — the sound always comes from the friend.
String? friendMatchKey(String? artist, String? album) {
  if (album == null || album.trim().isEmpty) return null;
  final a = _norm(album);
  if (a.isEmpty) return null;
  return '${_norm(artist ?? '')}|$a';
}

/// The same for a track, by its title alone: who plays it is compared apart.
String? friendTrackKey(String title) {
  final t = _norm(title);
  return t.isEmpty ? null : t;
}

/// The keys an artist credit answers to: the whole credit and each name
/// in it ("Neon Harbour, Luca Brandi" → both, and the pair). Two credits
/// are the same artist when their keys meet — whole names only, so "Air"
/// is not found inside "Fairground".
Set<String> friendArtistKeys(String? artist) {
  if (artist == null || artist.trim().isEmpty) return const {};
  final parts = artist.split(
    RegExp(
      r'\s*(?:,|;|/|&|\+| feat\.? | ft\.? | featuring | with | x )\s*',
      caseSensitive: false,
    ),
  );
  return {
    for (final p in [artist, ...parts])
      if (_norm(p).isNotEmpty) _norm(p),
  };
}

String _norm(String s) {
  var x = s.toLowerCase();
  // Edition notes say nothing about which album it is.
  x = x.replaceAll(
    RegExp(
      r'[\(\[][^\)\]]*(remaster|edition|deluxe|version|mono|stereo|anniversary|expanded|live|bonus)[^\)\]]*[\)\]]',
    ),
    '',
  );
  x = x.replaceAll(RegExp(r'\s+-\s+.*(remaster|edition|version).*$'), '');
  // Accents: the common Latin ones fold to their base letter.
  const from = 'àáâãäåèéêëìíîïòóôõöùúûüñçýÿ';
  const to = 'aaaaaaeeeeiiiiooooouuuuncyy';
  final b = StringBuffer();
  for (final r in x.runes) {
    final c = String.fromCharCode(r);
    final i = from.indexOf(c);
    b.write(i >= 0 ? to[i] : c);
  }
  x = b.toString().replaceAll('&', 'and');
  x = x.replaceAll(RegExp(r'^the\s+'), '');
  return x.replaceAll(RegExp(r'[^a-z0-9]+'), '');
}

/// A text of at most [max], or null: what a friend sends is kept.
String? _words(Object? v, int max) {
  final text = wireText(v);
  return text == null ? null : clipText(text, max);
}

/// A picture key, or null: keys become file names ([isFriendImageKey]).
String? _key(Object? v) => isFriendImageKey(v) ? v as String : null;
