import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/downloads/song_files.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';

/// One downloaded track of a server: a row of the `downloads` table.
///
/// The track's JSON is decoded only when it is asked for: the sync lookups
/// the UI makes on every build (is it downloaded, how many bytes, which
/// album's cover) read the plain columns.
class DownloadEntry {
  DownloadEntry({
    required this.itemId,
    required this.trackJson,
    required this.albumId,
    required this.format,
    required this.ext,
    required this.bitrate,
    required this.qualityLabel,
    required this.codec,
    required this.size,
    required this.downloadedAt,
    this.automatic = false,
    this.forPlaylist = false,
  });

  /// The entry for [track] as saved after its download.
  factory DownloadEntry.of(
    MediaEntity track, {
    required String format,
    required String ext,
    int? bitrate,
    String? qualityLabel,
    String? codec,
    DateTime? downloadedAt,
    bool automatic = false,
    bool forPlaylist = false,
  }) {
    final entry = DownloadEntry(
      itemId: track.id,
      trackJson: jsonEncode(track.toJson()),
      albumId: track.albumId,
      format: format,
      ext: ext,
      bitrate: bitrate,
      qualityLabel: qualityLabel,
      codec: codec,
      size: track.size,
      downloadedAt: downloadedAt ?? DateTime.now(),
      automatic: automatic,
      forPlaylist: forPlaylist,
    );
    entry._track = track;
    return entry;
  }

  factory DownloadEntry.fromRow(DownloadRow row) => DownloadEntry(
    itemId: row.itemId,
    trackJson: row.trackJson,
    albumId: row.albumId,
    format: row.format,
    ext: row.ext,
    bitrate: row.bitrate,
    qualityLabel: row.qualityLabel,
    codec: row.codec,
    size: row.size,
    downloadedAt: row.downloadedAt,
    automatic: row.automatic,
    forPlaylist: row.forPlaylist,
  );

  DownloadEntry _with({int? size, bool? automatic, bool? forPlaylist}) =>
      DownloadEntry(
        itemId: itemId,
        trackJson: trackJson,
        albumId: albumId,
        format: format,
        ext: ext,
        bitrate: bitrate,
        qualityLabel: qualityLabel,
        codec: codec,
        size: size ?? this.size,
        downloadedAt: downloadedAt,
        automatic: automatic ?? this.automatic,
        forPlaylist: forPlaylist ?? this.forPlaylist,
      );

  /// The same, with a file of [size].
  DownloadEntry sized(int size) => _with(size: size);

  /// The same, as if it had been asked for.
  DownloadEntry asked() => _with(automatic: false);

  DownloadEntry here({required bool forPlaylist}) =>
      _with(forPlaylist: forPlaylist);

  /// Whether a file of [bytes], less than recorded, is a song cut short: well
  /// under what its length and bitrate come to. A size alone does not say it,
  /// since early versions recorded the server's own.
  bool isCutAt(int bytes) {
    final size = this.size;
    final ticks = track?.durationTicks;
    final rate = bitrate;
    if (size == null || bytes >= size || ticks == null || rate == null) {
      return false;
    }
    return bytes < 0.8 * rate / 8 * ticks / 1e7;
  }

  final String itemId;
  final String trackJson;
  final String? albumId;
  final String format;

  /// The audio file's extension: the file is `<itemId>.<ext>`.
  final String ext;
  final int? bitrate;

  /// `AudioQuality.label` — in English whatever the app's language, because
  /// it is saved and compared.
  final String? qualityLabel;
  final String? codec;
  final int? size;
  final DateTime downloadedAt;

  /// Saved by "Auto download", not asked for.
  final bool automatic;

  /// Here because playlists hold it, and for nothing else.
  final bool forPlaylist;

  MediaEntity? _track;

  /// The track, or null when its JSON does not parse (a hand-edited or
  /// imported entry).
  MediaEntity? get track {
    if (_track != null) return _track;
    try {
      return _track = MediaEntity.fromJson(
        jsonDecode(trackJson) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  /// The key of the offline cover this download shares with its album.
  String get coverKey => albumId ?? itemId;

  /// What `DownloadService.getDownloadInfo` answers with.
  Map<String, dynamic> get info => {
    'format': format,
    'extension': ext,
    'bitrate': bitrate,
    'qualityLabel': qualityLabel,
    'codec': codec,
  };

  DownloadsCompanion toCompanion(String serverId) => DownloadsCompanion.insert(
    serverId: serverId,
    itemId: itemId,
    trackJson: trackJson,
    albumId: Value(albumId),
    format: format,
    ext: ext,
    bitrate: Value(bitrate),
    qualityLabel: Value(qualityLabel),
    codec: Value(codec),
    size: Value(size),
    downloadedAt: downloadedAt,
    automatic: Value(automatic),
    forPlaylist: Value(forPlaylist),
  );
}

/// The offline index in Drift.
///
/// Pure Dart over the database, no Riverpod: `DownloadService` keeps the
/// in-memory projection and decides when listeners hear about a change.
/// Every query filters on the server id it is given, since two servers can
/// mint the same item id. Every write is one row (or one transaction for a
/// batch), so a track of a download costs the same however long the index.
class DownloadIndexStore {
  DownloadIndexStore(this._db);

  final LocalMusicDatabase _db;

  /// The rows read in one go. Drift turns them into objects all at once, on
  /// the interface's isolate: tens of thousands would hold a frame.
  static const int _page = 1000;

  Future<List<DownloadEntry>> loadAll(String serverId) async {
    final out = <DownloadEntry>[];
    String? last;
    while (true) {
      final from = last;
      final rows =
          await (_db.select(_db.downloads)
                ..where(
                  (t) =>
                      t.serverId.equals(serverId) &
                      (from == null
                          ? const Constant(true)
                          : t.itemId.isBiggerThanValue(from)),
                )
                ..orderBy([(t) => OrderingTerm(expression: t.itemId)])
                ..limit(_page))
              .get();
      out.addAll(rows.map(DownloadEntry.fromRow));
      if (rows.length < _page) return out;
      last = rows.last.itemId;
      // A turn for whatever else waits, a frame most of all.
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// [serverId]'s downloads as far as their files go.
  Future<List<SongFile>> files(String serverId) async {
    final d = _db.downloads;
    final rows =
        await (_db.selectOnly(d)
              ..addColumns([d.itemId, d.ext, d.size])
              ..where(d.serverId.equals(serverId)))
            .get();
    return [
      for (final r in rows)
        (itemId: r.read(d.itemId)!, ext: r.read(d.ext)!, size: r.read(d.size)),
    ];
  }

  /// Records what the files of [sizes] really take.
  Future<void> setSizes(String serverId, Map<String, int> sizes) =>
      _db.batch((b) {
        for (final MapEntry(key: id, value: size) in sizes.entries) {
          b.update(
            _db.downloads,
            DownloadsCompanion(size: Value(size)),
            where: (t) => t.serverId.equals(serverId) & t.itemId.equals(id),
          );
        }
      });

  /// Makes [itemIds] songs that were asked for.
  Future<void> markAsked(String serverId, Iterable<String> itemIds) =>
      _db.batch((b) {
        for (final id in itemIds) {
          b.update(
            _db.downloads,
            const DownloadsCompanion(automatic: Value(false)),
            where: (t) => t.serverId.equals(serverId) & t.itemId.equals(id),
          );
        }
      });

  /// Says of [itemIds] whether only a playlist is why they are here.
  Future<void> setForPlaylist(
    String serverId,
    Iterable<String> itemIds, {
    required bool forPlaylist,
  }) => _db.batch((b) {
    for (final id in itemIds) {
      b.update(
        _db.downloads,
        DownloadsCompanion(forPlaylist: Value(forPlaylist)),
        where: (t) => t.serverId.equals(serverId) & t.itemId.equals(id),
      );
    }
  });

  Future<DownloadEntry?> get(String serverId, String itemId) async {
    final row =
        await (_db.select(_db.downloads)..where(
              (t) => t.serverId.equals(serverId) & t.itemId.equals(itemId),
            ))
            .getSingleOrNull();
    return row == null ? null : DownloadEntry.fromRow(row);
  }

  Future<void> upsert(String serverId, DownloadEntry entry) => _db
      .into(_db.downloads)
      .insertOnConflictUpdate(entry.toCompanion(serverId));

  /// Removes [itemId]; whether a row was there.
  Future<bool> remove(String serverId, String itemId) async {
    final n =
        await (_db.delete(_db.downloads)..where(
              (t) => t.serverId.equals(serverId) & t.itemId.equals(itemId),
            ))
            .go();
    return n > 0;
  }

  Future<void> removeMany(String serverId, Iterable<String> itemIds) async {
    final ids = itemIds.toList();
    if (ids.isEmpty) return;
    await _db.transaction(() async {
      // SQLite limits bound variables; chunk well under it.
      for (var i = 0; i < ids.length; i += 500) {
        final chunk = ids.sublist(
          i,
          i + 500 > ids.length ? ids.length : i + 500,
        );
        await (_db.delete(
              _db.downloads,
            )..where((t) => t.serverId.equals(serverId) & t.itemId.isIn(chunk)))
            .go();
      }
    });
  }

  /// The downloads of [serverId] nobody asked for.
  Future<List<SongFile>> automatic(String serverId) async {
    final d = _db.downloads;
    final rows =
        await (_db.selectOnly(d)
              ..addColumns([d.itemId, d.ext, d.size])
              ..where(d.serverId.equals(serverId) & d.automatic.equals(true)))
            .get();
    return [
      for (final r in rows)
        (itemId: r.read(d.itemId)!, ext: r.read(d.ext)!, size: r.read(d.size)),
    ];
  }

  /// The bytes and the number of [serverId]'s downloads, those asked for or
  /// those that were not.
  Future<({int bytes, int count})> usage(
    String serverId, {
    required bool automatic,
  }) async {
    final d = _db.downloads;
    final row =
        await (_db.selectOnly(d)
              ..addColumns([d.size.sum(), d.itemId.count()])
              ..where(
                d.serverId.equals(serverId) & d.automatic.equals(automatic),
              ))
            .getSingle();
    return (
      bytes: row.read(d.size.sum()) ?? 0,
      count: row.read(d.itemId.count()) ?? 0,
    );
  }

  /// Whether any download of [serverId] still uses the cover [coverKey]
  /// (an album id, or the track id of a track with no album).
  Future<bool> usesCover(String serverId, String coverKey) async {
    final row =
        await (_db.selectOnly(_db.downloads)
              ..addColumns([_db.downloads.itemId])
              ..where(
                _db.downloads.serverId.equals(serverId) &
                    (_db.downloads.albumId.equals(coverKey) |
                        (_db.downloads.albumId.isNull() &
                            _db.downloads.itemId.equals(coverKey))),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  /// Deletes the index and the album snapshots of [serverId], but for the rows
  /// of [keep], whose files could not be deleted.
  Future<void> clearServer(String serverId, {Set<String> keep = const {}}) =>
      _db.transaction(() async {
        if (keep.isEmpty) {
          await (_db.delete(
            _db.downloads,
          )..where((t) => t.serverId.equals(serverId))).go();
        } else {
          await removeMany(serverId, [
            for (final song in await files(serverId))
              if (!keep.contains(song.itemId)) song.itemId,
          ]);
        }
        await (_db.delete(
          _db.albumSnapshotTracks,
        )..where((t) => t.serverId.equals(serverId))).go();
        await (_db.delete(
          _db.albumSnapshots,
        )..where((t) => t.serverId.equals(serverId))).go();
      });

  /// Every server id that has downloads or snapshots — for the global wipe,
  /// which then clears them one server at a time.
  Future<Set<String>> serverIds() async {
    final rows = await _db
        .customSelect(
          'SELECT server_id FROM downloads '
          'UNION SELECT server_id FROM album_snapshots',
          readsFrom: {_db.downloads, _db.albumSnapshots},
        )
        .get();
    return {for (final r in rows) r.read<String>('server_id')};
  }
}
