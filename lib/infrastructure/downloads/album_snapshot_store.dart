import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';

/// Owns the album snapshots of the active server: the `album_snapshots` and
/// `album_snapshot_tracks` tables.
///
/// A snapshot freezes a downloaded collection — its entity plus the full
/// track list — at the moment the user downloaded it. The Downloads screen
/// renders from these rather than from the live server, so a downloaded album
/// still lists its tracks when the server is unreachable or the album has
/// since been edited upstream.
///
/// The store keeps a lazily loaded cache of the active server's snapshots,
/// so the menus' sync questions (`isAlbumDownloadedSync`) need no query. It
/// never calls back into `DownloadService`: mutating methods return enough for
/// the caller to decide, and the service owns every notification.
///
/// The cache only ever follows a successful write: a write that throws leaves
/// it as it was, so it can never claim something the database doesn't have.
class AlbumSnapshotStore {
  AlbumSnapshotStore(this._db, this._resolveServerId);

  final LocalMusicDatabase _db;

  /// Resolves the active server id, or `null` when no server is connected.
  ///
  /// A callback rather than a stored value because the active server changes
  /// underneath the store; reading it per call is what keeps the cache and the
  /// rows it came from in agreement.
  final String? Function() _resolveServerId;

  final Map<String, _Snapshot> _cache = {};

  /// The server [_cache] was loaded for; null while nothing is loaded.
  String? _loadedFor;
  Future<void>? _loading;

  /// Write path: refuses to run without an active server.
  ///
  /// Snapshots are stored per server, so a write with no server has no
  /// correct destination. No-oping would leave the entry in the in-memory
  /// cache and surface it from [getAll] as a snapshot that does not exist —
  /// silent data loss instead of a visible bug.
  String _serverForWrite() {
    final serverId = _resolveServerId();
    if (serverId == null) {
      throw StateError('AlbumSnapshotStore written with no active server');
    }
    return serverId;
  }

  /// Loads the active server's snapshots on first use (and again after the
  /// active server changed). Reads tolerate having no active server: startup
  /// can run before one is connected, and an empty Downloads screen is the
  /// right answer there.
  Future<void> ensureLoaded() async {
    final serverId = _resolveServerId();
    if (serverId == null) {
      _cache.clear();
      _loadedFor = null;
      return;
    }
    if (_loadedFor == serverId) return;
    final pending = _loading;
    if (pending != null) {
      await pending;
      if (_loadedFor == serverId) return;
    }
    final load = _load(serverId);
    _loading = load;
    try {
      await load;
    } finally {
      if (identical(_loading, load)) _loading = null;
    }
  }

  Future<void> _load(String serverId) async {
    final heads = await (_db.select(
      _db.albumSnapshots,
    )..where((t) => t.serverId.equals(serverId))).get();
    final tracks =
        await (_db.select(_db.albumSnapshotTracks)
              ..where((t) => t.serverId.equals(serverId))
              ..orderBy([
                (t) => OrderingTerm.asc(t.albumId),
                (t) => OrderingTerm.asc(t.position),
              ]))
            .get();
    final byAlbum = <String, List<AlbumSnapshotTrackRow>>{};
    for (final t in tracks) {
      (byAlbum[t.albumId] ??= []).add(t);
    }
    // A server switch landed while loading: what was read is not the
    // active server's.
    if (_resolveServerId() != serverId) return;
    _cache
      ..clear()
      ..addAll({
        for (final h in heads)
          h.albumId: _Snapshot(
            kind: h.kind,
            follows: h.follows,
            leftOut: h.leftOut,
            entityJson: h.entityJson,
            trackIds: [
              for (final t
                  in byAlbum[h.albumId] ?? const <AlbumSnapshotTrackRow>[])
                t.trackId,
            ],
            trackJsons: [
              for (final t
                  in byAlbum[h.albumId] ?? const <AlbumSnapshotTrackRow>[])
                t.trackJson,
            ],
            maxPosition: (byAlbum[h.albumId] ?? const <AlbumSnapshotTrackRow>[])
                .fold<int>(-1, (m, t) => t.position > m ? t.position : m),
          ),
      });
    _loadedFor = serverId;
  }

  /// Drops the in-memory cache. Call on server change and after a wipe — the
  /// next read loads from whichever server is now active.
  void reset() {
    _cache.clear();
    _loadedFor = null;
  }

  /// Album ids currently held. Callers that mutate while iterating must copy
  /// this first.
  Iterable<String> get albumIds => _cache.keys;

  /// The track ids of [albumId]'s snapshot, in order, or null when there is
  /// none (or the snapshots are not loaded yet).
  List<String>? trackIdsOf(String albumId) => _cache[albumId]?.trackIds;

  /// The playlists and mixes among them.
  Iterable<String> get playlistIds => [
    for (final MapEntry(:key, :value) in _cache.entries)
      if (value.kind == MediaItemType.playlist.name) key,
  ];

  /// Whether the download of playlist [albumId] follows it as it changes.
  bool follows(String albumId) => _cache[albumId]?.follows ?? false;

  /// How many songs of each playlist had no room here, of those that left any
  /// out.
  Map<String, int> get leftOut => {
    for (final MapEntry(:key, :value) in _cache.entries)
      if (value.leftOut > 0) key: value.leftOut,
  };

  Future<void> setLeftOut(String albumId, int count) {
    final serverId = _serverForWrite();
    return _serialize(() async {
      await (_db.update(_db.albumSnapshots)..where(
            (t) => t.serverId.equals(serverId) & t.albumId.equals(albumId),
          ))
          .write(AlbumSnapshotsCompanion(leftOut: Value(count)));
      if (_loadedFor == serverId) _cache[albumId]?.leftOut = count;
    });
  }

  Future<void> setFollows(String albumId, {required bool follows}) {
    final serverId = _serverForWrite();
    return _serialize(() async {
      await (_db.update(_db.albumSnapshots)..where(
            (t) => t.serverId.equals(serverId) & t.albumId.equals(albumId),
          ))
          .write(AlbumSnapshotsCompanion(follows: Value(follows)));
      if (_loadedFor == serverId) _cache[albumId]?.follows = follows;
    });
  }

  /// Writes run one at a time: [appendTrack] numbers the new row from the
  /// cache, and two tracks of one album finishing together would otherwise
  /// both take the same position (the second replacing the first).
  Future<void> _writes = Future<void>.value();

  Future<T> _serialize<T>(Future<T> Function() op) {
    final done = Completer<T>();
    _writes = _writes.then((_) async {
      try {
        done.complete(await op());
      } catch (e, s) {
        done.completeError(e, s);
      }
    });
    return done.future;
  }

  /// Freezes [album] and [tracks], replacing any existing snapshot, whose
  /// [follows] and count of what was left out stay. [follows] is for one that was not there.
  Future<void> save(
    MediaEntity album,
    List<MediaEntity> tracks, {
    bool follows = false,
  }) {
    final serverId = _serverForWrite();
    return _serialize(() => _save(serverId, album, tracks, follows));
  }

  Future<void> _save(
    String serverId,
    MediaEntity album,
    List<MediaEntity> tracks,
    bool follows,
  ) async {
    await ensureLoaded();
    final before = _loadedFor == serverId ? _cache[album.id] : null;
    final following = before?.follows ?? follows;
    final leftOut = before?.leftOut ?? 0;
    final entityJson = jsonEncode(album.toJson());
    final trackJsons = [for (final t in tracks) jsonEncode(t.toJson())];
    await _db.transaction(() async {
      await _db
          .into(_db.albumSnapshots)
          .insertOnConflictUpdate(
            AlbumSnapshotsCompanion.insert(
              serverId: serverId,
              albumId: album.id,
              kind: album.type.name,
              entityJson: entityJson,
              savedAt: DateTime.now(),
              follows: Value(following),
              leftOut: Value(leftOut),
            ),
          );
      await _deleteTracks(serverId, album.id);
      await _db.batch((b) {
        b.insertAll(_db.albumSnapshotTracks, [
          for (var i = 0; i < tracks.length; i++)
            AlbumSnapshotTracksCompanion.insert(
              serverId: serverId,
              albumId: album.id,
              position: i,
              trackId: tracks[i].id,
              trackJson: trackJsons[i],
            ),
        ]);
      });
    });
    if (_loadedFor == serverId) {
      _cache[album.id] = _Snapshot(
        kind: album.type.name,
        follows: following,
        leftOut: leftOut,
        entityJson: entityJson,
        trackIds: [for (final t in tracks) t.id],
        trackJsons: trackJsons,
        maxPosition: tracks.length - 1,
      );
    }
  }

  /// Adds [track] at the end of [albumId]'s snapshot — one row, the rest of
  /// the snapshot untouched. Returns false when there is no such snapshot or
  /// the track is already in it.
  Future<bool> appendTrack(String albumId, MediaEntity track) {
    final serverId = _serverForWrite();
    return _serialize(() => _append(serverId, albumId, track));
  }

  Future<bool> _append(
    String serverId,
    String albumId,
    MediaEntity track,
  ) async {
    await ensureLoaded();
    // The active server changed since the call: the cache is another's.
    if (_loadedFor != serverId) return false;
    final snap = _cache[albumId];
    if (snap == null || snap.trackIds.contains(track.id)) return false;
    final json = jsonEncode(track.toJson());
    final position = snap.maxPosition + 1;
    await _db
        .into(_db.albumSnapshotTracks)
        .insert(
          AlbumSnapshotTracksCompanion.insert(
            serverId: serverId,
            albumId: albumId,
            position: position,
            trackId: track.id,
            trackJson: json,
          ),
          mode: InsertMode.insertOrReplace,
        );
    if (_loadedFor == serverId && identical(_cache[albumId], snap)) {
      snap.trackIds.add(track.id);
      snap.trackJsons.add(json);
      snap.maxPosition = position;
    }
    return true;
  }

  /// Removes [albumId]. Returns whether anything was actually removed, so the
  /// caller can skip notifying listeners on a no-op.
  Future<bool> delete(String albumId) {
    final serverId = _serverForWrite();
    return _serialize(() => _delete(serverId, albumId));
  }

  Future<bool> _delete(String serverId, String albumId) async {
    await ensureLoaded();
    if (_loadedFor != serverId || !_cache.containsKey(albumId)) return false;
    await _db.transaction(() async {
      await _deleteTracks(serverId, albumId);
      await (_db.delete(_db.albumSnapshots)..where(
            (t) => t.serverId.equals(serverId) & t.albumId.equals(albumId),
          ))
          .go();
    });
    if (_loadedFor == serverId) _cache.remove(albumId);
    return true;
  }

  /// Removes [albumId] of [serverId], in use or not.
  Future<void> deleteOf(String serverId, String albumId) =>
      _serialize(() async {
        await _db.transaction(() async {
          await _deleteTracks(serverId, albumId);
          await (_db.delete(_db.albumSnapshots)..where(
                (t) => t.serverId.equals(serverId) & t.albumId.equals(albumId),
              ))
              .go();
        });
        if (_loadedFor == serverId) _cache.remove(albumId);
      });

  /// The snapshots of [serverId], in use or not, that have any of [trackIds],
  /// and which of them.
  Future<List<SnapshotHolder>> holdersOf(
    String serverId,
    Iterable<String> trackIds,
  ) async {
    final wanted = trackIds.toSet();
    final t = _db.albumSnapshotTracks;
    final rows =
        await (_db.selectOnly(t)
              ..addColumns([t.albumId, t.trackId])
              ..where(t.serverId.equals(serverId)))
            .get();
    final held = <String, Set<String>>{};
    for (final r in rows) {
      final String track = r.read(t.trackId)!;
      final String album = r.read(t.albumId)!;
      if (wanted.contains(track)) {
        held.putIfAbsent(album, () => <String>{}).add(track);
      }
    }
    if (held.isEmpty) return const [];
    final heads =
        await (_db.select(_db.albumSnapshots)
              ..where((s) => s.serverId.equals(serverId))
              ..orderBy([(s) => OrderingTerm.asc(s.savedAt)]))
            .get();
    return [
      for (final h in heads)
        if (held[h.albumId] case final tracks?)
          (
            id: h.albumId,
            name: _nameIn(h.entityJson),
            isPlaylist: h.kind == MediaItemType.playlist.name,
            trackIds: tracks,
          ),
    ];
  }

  static String _nameIn(String entityJson) {
    try {
      return MediaEntity.fromJson(
        jsonDecode(entityJson) as Map<String, dynamic>,
      ).name;
    } catch (_) {
      return '';
    }
  }

  Future<void> _deleteTracks(String serverId, String albumId) =>
      (_db.delete(_db.albumSnapshotTracks)..where(
            (t) => t.serverId.equals(serverId) & t.albumId.equals(albumId),
          ))
          .go();

  /// The typed snapshot for [albumId], or null if none was ever saved or the
  /// stored entry is malformed.
  Future<AlbumSnapshot?> get(String albumId) async {
    await ensureLoaded();
    return _cache[albumId]?.parse();
  }

  /// Every snapshot the user has downloaded. Entries that no longer parse are
  /// skipped instead of throwing.
  Future<List<AlbumSnapshot>> getAll() async {
    await ensureLoaded();
    return [for (final s in _cache.values) ?s.parse()];
  }
}

/// A downloaded collection that has some songs another one has too.
typedef SnapshotHolder = ({
  String id,
  String name,
  bool isPlaylist,
  Set<String> trackIds,
});

class _Snapshot {
  _Snapshot({
    required this.kind,
    required this.follows,
    required this.leftOut,
    required this.entityJson,
    required this.trackIds,
    required this.trackJsons,
    required this.maxPosition,
  });

  final String kind;
  bool follows;
  int leftOut;
  final String entityJson;
  final List<String> trackIds;
  final List<String> trackJsons;
  int maxPosition;

  AlbumSnapshot? parse() {
    try {
      return AlbumSnapshot(
        album: MediaEntity.fromJson(
          jsonDecode(entityJson) as Map<String, dynamic>,
        ),
        tracks: [for (final t in trackJsons) ?_track(t)],
      );
    } catch (_) {
      return null;
    }
  }

  static MediaEntity? _track(String json) {
    try {
      return MediaEntity.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
