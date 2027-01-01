import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/servers/shared/database/id_groups.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// Has what names an artist or an album follow it to its new id.
///
/// Their ids are made of names, and the way those are read changed: "Tilmo &
/// Carfendal" was "Tilmo", and "OK/KO" was not "Ok/Ko". Without tags they are
/// the folders' names, which change with them. [note] writes who moved where in
/// the transaction that moves the tracks, and [follow] turns favourites,
/// listening history, the personal Library, pins, what was searched for and downloads to the new ids, then
/// forgets the note, all in one. Whatever is cut short is done by the next
/// run, and a run that did not see every file leaves for a later one what still
/// has tracks under the old id.
///
/// - An id that still has tracks stays what it was, with all that names it:
///   only what names one of the tracks that moved goes along.
/// - One whose tracks went to several is followed to the one of its own name,
///   or else to where most of them did.
class MovedItemsFollower {
  MovedItemsFollower(this._db, this._serverId);

  final LocalMusicDatabase _db;
  final String _serverId;

  /// Remembers which of [rows], about to be written, change artist or album
  /// only because their names are read another way, or their file is in another
  /// folder. One whose tags were changed goes where they say, alone.
  Future<void> note(List<IndexedRow> rows) async {
    final known = {
      for (final r in rows)
        if (!r.track.unread) r.id: r,
    };
    final t = _db.localTracks;
    final moves = <(String, String, String), int>{};
    for (final ids in idGroups(known.keys)) {
      for (final stored
          in await (_db.selectOnly(t)
                ..addColumns([t.id, t.artistId, t.albumId])
                ..where(t.serverId.equals(_serverId) & t.id.isIn(ids)))
              .get()) {
        final (id: _, :track, :same, addedAt: _) = known[stored.read(t.id)]!;
        final artist = stored.read(t.artistId);
        final album = stored.read(t.albumId);
        final artists = {track.primaryArtist, ?track.legacyArtist};
        for (final (kind, was, now, former) in [
          ('artist', artist, track.artistId, artists.map(_formerId)),
          (
            'album',
            album,
            track.albumId,
            artists.map((a) => _formerId(a + track.albumName)),
          ),
        ]) {
          if (was == null || was == now) continue;
          if (!same && !former.contains(was)) continue;
          final n = was == former.first ? _itself : 1;
          moves.update((kind, was, now), (v) => v + n, ifAbsent: () => n);
        }
      }
    }
    if (moves.isEmpty) return;
    await _db.batch((b) {
      for (final MapEntry(key: (kind, oldId, newId), value: n)
          in moves.entries) {
        b.customStatement(
          'INSERT INTO moved_items (server_id, old_id, new_id, kind, tracks) '
          'VALUES (?, ?, ?, ?, ?) ON CONFLICT DO UPDATE '
          'SET tracks = tracks + excluded.tracks',
          [_serverId, oldId, newId, kind, n],
        );
      }
    });
  }

  /// What a track counts that goes to the same artist or album, under an id
  /// made in another way: more than any number that were never theirs.
  static const _itself = 1 << 24;

  /// How ids were made up to schema 14: of the names as they are written.
  String _formerId(String of) => IndexingDbWriter.makeId(_serverId + of);

  /// Turns everything to the new ids; whether there was anything to turn.
  /// [complete] says that every file was seen: what still has tracks under an
  /// old id then keeps it for good.
  Future<bool> follow({required bool complete}) async {
    final moved =
        await (_db.select(_db.movedItems)
              ..where((t) => t.serverId.equals(_serverId))
              ..orderBy([(t) => OrderingTerm.desc(t.tracks)]))
            .get();
    if (moved.isEmpty) return false;
    final covers = [
      for (final m in moved)
        if (m.kind == 'album') m,
    ];
    await _copyCovers(covers);
    var turned = complete;
    await _db.transaction(() async {
      final before = await _changes();
      await _followTracks();
      turned |= await _changes() > before;
      // The first is the same one, or where most of the tracks went.
      final heirs = <String, MovedItemRow>{};
      for (final m in moved) {
        heirs.putIfAbsent(m.oldId, () => m);
      }
      for (final heir in heirs.values) {
        final column = heir.kind == 'artist' ? 'artist_id' : 'album_id';
        final left = await _db
            .customSelect(
              'SELECT 1 FROM local_tracks WHERE server_id = ? AND $column = ? '
              'LIMIT 1',
              variables: [Variable(_serverId), Variable(heir.oldId)],
            )
            .get();
        if (left.isNotEmpty) continue;
        await _inherit(heir);
        turned = true;
        await _run(
          'DELETE FROM moved_items WHERE server_id = ?1 AND old_id = ?2',
          [heir.oldId],
        );
      }
      // Files still to be read move their own, and are noted again.
      if (complete) await _run('DELETE FROM moved_items WHERE server_id = ?1');
    });
    await _dropCovers(covers);
    return turned;
  }

  /// How many rows were written so far.
  Future<int> _changes() => _db
      .customSelect('SELECT total_changes() AS n')
      .map((r) => r.read<int>('n'))
      .getSingle();

  Future<void> _run(String sql, [List<Object?> more = const []]) =>
      _db.customStatement(sql, [_serverId, ...more]);

  static const _moved =
      '(SELECT old_id FROM moved_items WHERE server_id = ?1 '
      "AND kind = 'artist')";

  /// What names a track by its id knows its artist and album from the index.
  Future<void> _followTracks() async {
    await _run(
      'UPDATE play_events SET artist_id = t.artist_id, album_id = t.album_id '
      'FROM local_tracks t WHERE play_events.server_id = ?1 '
      'AND play_events.artist_id IN $_moved '
      'AND t.server_id = ?1 AND t.id = play_events.track_id '
      'AND (play_events.artist_id IS NOT t.artist_id '
      'OR play_events.album_id IS NOT t.album_id)',
    );
    for (final (table, id, json, columns) in const [
      ('downloads', 'item_id', 'track_json', 'album_id = t.album_id,'),
      ('queued_downloads', 'track_id', 'track_json', ''),
      ('album_snapshot_tracks', 'track_id', 'track_json', ''),
      ('collection_pieces', 'item_id', 'item_json', ''),
      ('recent_found', 'item_id', 'item_json', ''),
      (
        'collection_items',
        'item_id',
        'item_json',
        'artist_id = t.artist_id, album_id = t.album_id,',
      ),
    ]) {
      // A row gone bad keeps to itself: only what is JSON is looked into.
      await _run(
        "UPDATE $table SET $columns $json = json_set($json, '\$.artistId', "
        "t.artist_id, '\$.albumId', t.album_id) FROM local_tracks t "
        'WHERE $table.server_id = ?1 AND t.server_id = ?1 '
        'AND t.id = $table.$id AND CASE WHEN json_valid($json) '
        "THEN json_extract($json, '\$.artistId') IN $_moved "
        "AND (json_extract($json, '\$.artistId') IS NOT t.artist_id "
        "OR json_extract($json, '\$.albumId') IS NOT t.album_id) "
        'ELSE 0 END',
      );
    }
  }

  /// Nothing is left under the old id: whatever names it names the new one.
  Future<void> _inherit(MovedItemRow heir) async {
    final MovedItemRow(:oldId, :newId, :kind) = heir;
    final artist = kind == 'artist';
    final ids = [oldId, newId];
    final field = artist ? 'artistId' : 'albumId';
    final column = artist ? 'artist_id' : 'album_id';

    await _run(
      'INSERT OR IGNORE INTO local_favorites '
      '(item_id, server_id, item_type, created_at) '
      'SELECT ?3, server_id, item_type, created_at FROM local_favorites '
      'WHERE server_id = ?1 AND item_id = ?2',
      ids,
    );
    await _run(
      'DELETE FROM local_favorites WHERE server_id = ?1 AND item_id = ?2',
      [oldId],
    );
    // Of tracks that are not in the library any more.
    await _run(
      'UPDATE play_events SET $column = ?3 '
      'WHERE server_id = ?1 AND $column = ?2',
      ids,
    );
    if (!artist) {
      await _run(
        'UPDATE downloads SET album_id = ?3 '
        'WHERE server_id = ?1 AND album_id = ?2',
        ids,
      );
    }
    for (final (table, json) in const [
      ('downloads', 'track_json'),
      ('queued_downloads', 'track_json'),
      ('queued_downloads', 'collection_json'),
      ('album_snapshot_tracks', 'track_json'),
      ('album_snapshots', 'entity_json'),
      ('collection_pieces', 'item_json'),
      ('collection_items', 'item_json'),
      ('pins', 'item_json'),
      ('recent_found', 'item_json'),
    ]) {
      await _run(
        "UPDATE $table SET $json = json_set($json, '\$.$field', ?3) "
        'WHERE server_id = ?1 AND CASE WHEN json_valid($json) '
        "THEN json_extract($json, '\$.$field') = ?2 ELSE 0 END",
        ids,
      );
    }
    await _run(
      'UPDATE collection_items SET $column = ?3 '
      'WHERE server_id = ?1 AND $column = ?2',
      ids,
    );

    final row = await _db
        .customSelect(
          artist
              ? 'SELECT name, name AS artist, id AS artist_id '
                    'FROM local_artists WHERE server_id = ? AND id = ?'
              : 'SELECT name, artist_name AS artist, artist_id '
                    'FROM local_albums WHERE server_id = ? AND id = ?',
          variables: [Variable(_serverId), Variable(newId)],
        )
        .getSingleOrNull();
    if (row == null) return;
    final name = row.read<String>('name');
    final who = row.readNullable<String>('artist');
    final whose = row.readNullable<String>('artist_id');
    // Its own JSON: the id, and the names that made it.
    String renamed(String json) => artist
        ? "json_set($json, '\$.id', ?3, '\$.name', ?4)"
        : "json_set($json, '\$.id', ?3, '\$.name', ?4, "
              "'\$.artist', ?5, '\$.artistId', ?6)";
    final values = [
      ...ids,
      name,
      if (!artist) ...[who, whose],
    ];
    String own(String json) =>
        'CASE WHEN json_valid($json) THEN ${renamed(json)} ELSE $json END';

    // Already in under the new id: that one stays, and the old one goes.
    await _run(
      'UPDATE OR IGNORE collection_pieces SET item_id = ?3, '
      'filled_at = NULL, item_json = ${own('item_json')} '
      "WHERE server_id = ?1 AND item_id = ?2 AND kind = '$kind'",
      values,
    );
    await _run(
      'DELETE FROM collection_pieces WHERE server_id = ?1 AND item_id = ?2 '
      "AND kind = '$kind'",
      [oldId],
    );
    final n = values.length + 2;
    await _run(
      'UPDATE OR IGNORE collection_items SET item_id = ?3, name = ?4, '
      'name_key = ?$n, ${artist ? '' : 'artist_id = ?6, artist_name = ?5, '}'
      'item_json = ${own('item_json')} '
      "WHERE server_id = ?1 AND item_id = ?2 AND kind = '$kind'",
      [...values, nameKey(name)],
    );
    await _run(
      'DELETE FROM collection_items WHERE server_id = ?1 AND item_id = ?2 '
      "AND kind = '$kind'",
      [oldId],
    );
    await _run(
      'UPDATE OR IGNORE recent_found SET item_id = ?3, '
      'item_json = ${own('item_json')} '
      "WHERE server_id = ?1 AND item_id = ?2 AND kind = '$kind'",
      values,
    );
    await _run(
      'DELETE FROM recent_found WHERE server_id = ?1 AND item_id = ?2 '
      "AND kind = '$kind'",
      [oldId],
    );
    await _run(
      'UPDATE OR IGNORE queued_downloads SET batch_id = ?3 '
      'WHERE server_id = ?1 AND batch_id = ?2',
      ids,
    );
    if (artist) return;
    await _run(
      'UPDATE OR IGNORE pins SET item_id = ?3, item_json = ${own('item_json')} '
      "WHERE server_id = ?1 AND item_id = ?2 AND kind = 'album'",
      values,
    );
    await _run(
      "DELETE FROM pins WHERE server_id = ?1 AND item_id = ?2 AND kind = 'album'",
      [oldId],
    );
    final there = await _db
        .customSelect(
          'SELECT 1 FROM album_snapshots WHERE server_id = ? AND album_id = ?',
          variables: [Variable(_serverId), Variable(newId)],
        )
        .get();
    if (there.isNotEmpty) return;
    await _run(
      'UPDATE album_snapshots SET album_id = ?3, '
      'entity_json = ${own('entity_json')} '
      'WHERE server_id = ?1 AND album_id = ?2',
      values,
    );
    await _run(
      'UPDATE album_snapshot_tracks SET album_id = ?3 '
      'WHERE server_id = ?1 AND album_id = ?2',
      ids,
    );
  }

  /// The covers kept with the downloads are files named by the album: copied
  /// before the rows turn, so that no moment has none.
  Future<void> _copyCovers(List<MovedItemRow> albums) async {
    for (final m in albums) {
      try {
        final from = await ServerStoragePaths.existingOfflineCoverPath(
          _serverId,
          m.oldId,
        );
        if (from == null) continue;
        final to = await ServerStoragePaths.offlineCoverPath(
          _serverId,
          m.newId,
        );
        if (await File(to).exists()) continue;
        final part = await File(from).copy('$to.moved.tmp');
        await part.rename(to);
      } catch (e, s) {
        // The song's own cover is shown in its place.
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'downloads',
          key: 'moving-cover',
          context: 'moving the cover of a downloaded album',
        );
      }
    }
  }

  Future<void> _dropCovers(List<MovedItemRow> albums) async {
    final d = _db.downloads;
    for (final m in albums) {
      final used =
          await (_db.select(d)
                ..where(
                  (d) =>
                      d.serverId.equals(_serverId) & d.albumId.equals(m.oldId),
                )
                ..limit(1))
              .get();
      if (used.isNotEmpty) continue;
      try {
        final path = await ServerStoragePaths.existingOfflineCoverPath(
          _serverId,
          m.oldId,
        );
        if (path != null) await File(path).delete();
      } catch (_) {
        // Best effort: a small file nobody asks for.
      }
    }
  }
}
