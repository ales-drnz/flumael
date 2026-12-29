import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flutter/foundation.dart';

/// The queue as it was, to put back on the next launch: the entities (not
/// the `PlayableTrack`s — their stream URLs, Plex transcode sessions among
/// them, do not outlive the process), where in them the player was, and
/// the shuffle / repeat flags.
@immutable
class QueueSnapshot {
  const QueueSnapshot({
    required this.serverId,
    required this.tracks,
    required this.index,
    this.position = Duration.zero,
    this.shuffle = false,
    this.repeat = TrackRepeatMode.off,
    this.source,
    this.ranks,
  });

  /// Format of the file; a snapshot of another version is ignored.
  static const int version = 1;

  /// At most this many entries are kept. A longer queue keeps a window
  /// around the current entry ([windowed]).
  static const int maxTracks = 1000;

  /// The own server the entities' ids belong to.
  final String serverId;
  final List<MediaEntity> tracks;
  final int index;
  final Duration position;
  final bool shuffle;
  final TrackRepeatMode repeat;

  /// What it was started from, when that has a page.
  final QueueSource? source;

  /// The place of each of [tracks] before they were shuffled, for turning
  /// shuffle off. Null when there is no such order, or it is not known.
  final List<int>? ranks;

  /// [tracks] cut to at most [cap] entries around [index]: a tenth of the
  /// room before the current entry, the rest after it — what is still to
  /// play matters more than what was played. The current entry is always
  /// kept, and [index] follows the cut.
  static QueueSnapshot windowed({
    required String serverId,
    required List<MediaEntity> tracks,
    required int index,
    Duration position = Duration.zero,
    bool shuffle = false,
    TrackRepeatMode repeat = TrackRepeatMode.off,
    QueueSource? source,
    List<int>? ranks,
    int cap = maxTracks,
  }) {
    var start = 0;
    var list = tracks;
    var places = ranks;
    final at = index.clamp(0, tracks.isEmpty ? 0 : tracks.length - 1);
    if (tracks.length > cap) {
      start = (at - cap ~/ 10).clamp(0, tracks.length - cap);
      list = tracks.sublist(start, start + cap);
      places = ranks?.sublist(start, start + cap);
    }
    return QueueSnapshot(
      serverId: serverId,
      tracks: List.unmodifiable(list),
      index: at - start,
      position: position,
      shuffle: shuffle,
      repeat: repeat,
      source: source,
      ranks: places,
    );
  }

  Map<String, dynamic> toJson() => {
    'v': version,
    'serverId': serverId,
    ...placeToJson(),
    if (source case final source?) 'source': source.toJson(),
    'ranks': ?ranks,
    'tracks': [for (final t in tracks) t.toJson()],
  };

  /// Everything but the tracks: where in them the player is, and the flags.
  Map<String, dynamic> placeToJson() => {
    'index': index,
    'positionMs': position.inMilliseconds,
    'shuffle': shuffle,
    'repeat': repeat.name,
  };

  /// Null for anything that is not a usable snapshot (another version, a
  /// torn or hand-edited file, an empty queue).
  static QueueSnapshot? fromJson(Object? json) {
    if (json is! Map) return null;
    if (json['v'] != version) return null;
    final serverId = json['serverId'];
    final raw = json['tracks'];
    if (serverId is! String || raw is! List) return null;
    final tracks = <MediaEntity>[];
    for (final e in raw) {
      if (e is! Map) return null;
      tracks.add(MediaEntity.fromJson(Map<String, dynamic>.from(e)));
    }
    if (tracks.isEmpty) return null;
    return QueueSnapshot(
      serverId: serverId,
      tracks: List.unmodifiable(tracks),
      index: 0,
      source: QueueSource.fromJson(json['source'])?.on(serverId),
      ranks: switch (json['ranks']) {
        final List<Object?> ranks
            when ranks.length == tracks.length &&
                ranks.every((r) => r is int) =>
          List.unmodifiable(ranks.cast<int>()),
        _ => null,
      },
    ).withPlace(json);
  }

  /// This queue at the place [placeToJson] wrote.
  QueueSnapshot withPlace(Map<Object?, Object?> json) {
    final index = json['index'];
    final position = json['positionMs'];
    final repeat = json['repeat'];
    return QueueSnapshot(
      serverId: serverId,
      tracks: tracks,
      index: index is int ? index.clamp(0, tracks.length - 1) : 0,
      position: Duration(
        milliseconds: position is int && position > 0 ? position : 0,
      ),
      shuffle: json['shuffle'] == true,
      repeat: TrackRepeatMode.values.firstWhere(
        (m) => m.name == repeat,
        orElse: () => TrackRepeatMode.off,
      ),
      source: source,
      ranks: ranks,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is QueueSnapshot &&
      other.serverId == serverId &&
      listEquals(other.tracks, tracks) &&
      other.index == index &&
      other.position == position &&
      other.shuffle == shuffle &&
      other.repeat == repeat &&
      listEquals(other.ranks, ranks) &&
      other.source == source;

  @override
  int get hashCode => Object.hash(
    serverId,
    Object.hashAll(tracks),
    index,
    position,
    shuffle,
    repeat,
    source,
    ranks == null ? null : Object.hashAll(ranks!),
  );
}

/// Owns `<persistentRoot>/<serverId>/queue_state.json`, the queue, and
/// `queue_place.json` beside it, one pair per server.
///
/// The place changes all the time a track plays, and the queue can hold a
/// thousand entries: the small file spares encoding them each time. Both
/// carry the stamp of the write of the queue, so a place is only ever read
/// back into the queue it was taken from. A queue file without a stamp, or
/// with another one, stands on its own: it holds a place too.
///
/// Every write is **atomic** (a temp file with a counter suffix, then a rename:
/// a crash mid-write never leaves a torn file) **and serialised** (one queue: a
/// slow write cannot land after a newer one and put an old queue back). Reads
/// that fail answer null: the snapshot is a convenience, and "nothing to
/// restore" is always valid.
///
/// Removing a server deletes its directory, these files included
/// (`purgeServerData`).
class QueueStateStore {
  QueueStateStore({Future<Directory> Function(String serverId)? dirFor})
    : _dirFor = dirFor ?? ServerStoragePaths.songsDir;

  static const String fileName = 'queue_state.json';
  static const String placeFileName = 'queue_place.json';

  final Future<Directory> Function(String serverId) _dirFor;
  Future<void> _queue = Future.value();
  static int _tmpSeq = 0;
  static int _stampSeq = 0;

  /// The stamp of the queue file on disk, by server: what [savePlace]
  /// writes belongs to it.
  final _stamps = <String, String>{};

  Future<File> _file(String serverId, [String name = fileName]) async =>
      File('${(await _dirFor(serverId)).path}/$name');

  /// The snapshot saved for [serverId], or null.
  Future<QueueSnapshot?> load(String serverId) => _serialise(() async {
    try {
      final json = await _read(await _file(serverId));
      final snap = QueueSnapshot.fromJson(json);
      if (snap?.serverId != serverId) return null;
      final stamp = (json as Map)['stamp'];
      if (stamp is! String) return snap;
      _stamps[serverId] = stamp;
      final place = await _readPlace(serverId);
      return place?['stamp'] == stamp ? snap!.withPlace(place!) : snap;
    } catch (_) {
      // Torn or foreign: nothing to restore.
      return null;
    }
  });

  /// The place saved for [serverId]; null when there is none to be read,
  /// and the queue file's own stands.
  Future<Map<Object?, Object?>?> _readPlace(String serverId) async {
    try {
      final json = await _read(await _file(serverId, placeFileName));
      return json is Map ? json : null;
    } catch (_) {
      return null;
    }
  }

  static Future<Object?> _read(File file) async =>
      await file.exists() ? jsonDecode(await file.readAsString()) : null;

  /// Writes [snapshot] to its server's file.
  Future<void> save(QueueSnapshot snapshot) => _serialise(() async {
    final serverId = snapshot.serverId;
    // Until this write is through, no place can be told to belong to it.
    _stamps.remove(serverId);
    final stamp = '${DateTime.now().microsecondsSinceEpoch}-${_stampSeq++}';
    final json = snapshot.tracks.length > _aside
        ? await _encodeAside(snapshot, stamp)
        : _encode(snapshot, stamp);
    await _write(await _file(serverId), json);
    _stamps[serverId] = stamp;
  });

  /// Writes where in its tracks [snapshot] is, and not the tracks: the
  /// caller knows that they are those of the last [save] or [load]. False
  /// when no queue on disk can take it, and it needs a [save].
  Future<bool> savePlace(QueueSnapshot snapshot) => _serialise(() async {
    final stamp = _stamps[snapshot.serverId];
    if (stamp == null) return false;
    await _write(
      await _file(snapshot.serverId, placeFileName),
      jsonEncode({'stamp': stamp, ...snapshot.placeToJson()}),
    );
    return true;
  });

  /// Deletes [serverId]'s snapshot (the queue was emptied).
  Future<void> delete(String serverId) => _serialise(() async {
    _stamps.remove(serverId);
    for (final name in const [fileName, placeFileName]) {
      final file = await _file(serverId, name);
      if (await file.exists()) await file.delete();
    }
  });

  /// When every write asked for so far is through.
  Future<void> get idle => _queue;

  /// A queue longer than this is encoded in an isolate: it is written as the
  /// tracks change, and would hold a frame.
  static const int _aside = 200;

  static String _encode(QueueSnapshot snapshot, String stamp) =>
      jsonEncode({...snapshot.toJson(), 'stamp': stamp});

  /// Static, so that the isolate is sent these two and not the store.
  static Future<String> _encodeAside(QueueSnapshot snapshot, String stamp) =>
      Isolate.run(() => _encode(snapshot, stamp));

  Future<T> _serialise<T>(Future<T> Function() body) {
    final next = _queue.then((_) => body());
    // The chain must survive a failed write; the caller still hears it.
    _queue = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  static Future<void> _write(File file, String json) async {
    final tmp = File('${file.path}.${_tmpSeq++}.tmp');
    try {
      await tmp.parent.create(recursive: true);
      await tmp.writeAsString(json, flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {
        // Best effort: a stray .tmp is never read.
      }
      rethrow;
    }
  }
}
