import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/servers/shared/database/id_groups.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_names.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:path/path.dart' as p;

/// The playlist files (`.m3u`, `.m3u8`) of an indexed library, shown among its
/// playlists. They are never written: what they say is read again when they
/// change, or when the songs do.
///
/// A line counts only when it names a song of the index, so nothing outside
/// the library's folder is ever reached through one.
class PlaylistFiles {
  PlaylistFiles(this._db, this._serverId);

  final LocalMusicDatabase _db;
  final String _serverId;

  /// More of them is not a music library.
  static const _most = 500;

  final Map<String, DateTime?> _found = {};
  final Map<String, List<String>> _entries = {};

  /// Offers a file of the walk.
  void offer(String path, {DateTime? modifiedAt, int? size}) {
    if (_found.length == _most || (size ?? 0) > M3u.maxBytes) return;
    if (!M3u.extensions.contains(p.extension(path).toLowerCase())) return;
    _found[path] = modifiedAt;
  }

  Future<Map<String, LocalPlaylist>> _known() async => {
    for (final row
        in await (_db.select(_db.localPlaylists)..where(
              (t) => t.serverId.equals(_serverId) & t.sourcePath.isNotNull(),
            ))
            .get())
      row.sourcePath!: row,
  };

  /// Reads those that changed, or [all] of them.
  Future<void> read(
    Future<Uint8List> Function(String path) read, {
    required bool all,
  }) async {
    if (_found.isEmpty) return;
    final known = await _known();
    for (final MapEntry(key: path, value: modified) in _found.entries) {
      final before = known[path]?.sourceModifiedAt;
      final same =
          before != null &&
          modified != null &&
          before.millisecondsSinceEpoch ~/ 1000 ==
              modified.millisecondsSinceEpoch ~/ 1000;
      if (same && !all) continue;
      try {
        final bytes = await read(path);
        if (bytes.length <= M3u.maxBytes) _entries[path] = M3u.entries(bytes);
      } catch (e, s) {
        // It stays as it was.
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'library',
          key: 'playlist-file',
          context: 'reading a playlist file',
        );
      }
    }
  }

  /// Writes what was read, and takes out those that are gone but for the ones
  /// in [unlisted] folders. [idOf] has the songs of the library by path.
  /// Whether anything changed.
  Future<bool> write({
    required Map<String, String> idOf,
    Set<String> unlisted = const {},
  }) async {
    final known = await _known();
    final gone = [
      for (final MapEntry(key: path, value: row) in known.entries)
        if (!_found.containsKey(path) && !isUnder(path, unlisted)) row.id,
    ];
    if (gone.isEmpty && _entries.isEmpty) return false;

    final songs = _Songs(idOf);
    var changed = gone.isNotEmpty;
    await _db.transaction(() async {
      final t = _db.localPlaylists;
      final entries = _db.localPlaylistTracks;
      for (final ids in idGroups(gone)) {
        await (_db.delete(entries)..where(
              (e) => e.serverId.equals(_serverId) & e.playlistId.isIn(ids),
            ))
            .go();
        await (_db.delete(
          t,
        )..where((p) => p.serverId.equals(_serverId) & p.id.isIn(ids))).go();
      }
      for (final MapEntry(key: path, value: lines) in _entries.entries) {
        final id = M3u.idOf(IndexingDbWriter.makeId(_serverId + path));
        final tracks = {
          for (final line in lines) ?songs.find(path, line),
        }.toList();
        final before = [
          for (final row
              in await (_db.select(entries)
                    ..where(
                      (e) =>
                          e.serverId.equals(_serverId) &
                          e.playlistId.equals(id),
                    )
                    ..orderBy([(e) => OrderingTerm.asc(e.position)]))
                  .get())
            row.trackId,
        ];
        final name = p.basenameWithoutExtension(path);
        await _db
            .into(t)
            .insert(
              LocalPlaylistsCompanion.insert(
                id: id,
                serverId: _serverId,
                name: name,
                nameKey: Value(nameKey(name)),
                sourcePath: Value(path),
                sourceModifiedAt: Value(_found[path]),
              ),
              onConflict: DoUpdate(
                (_) => LocalPlaylistsCompanion(
                  sourceModifiedAt: Value(_found[path]),
                ),
              ),
            );
        if (known.containsKey(path) && listEquals(before, tracks)) continue;
        changed = true;
        await (_db.delete(entries)..where(
              (e) => e.serverId.equals(_serverId) & e.playlistId.equals(id),
            ))
            .go();
        await _db.batch((b) {
          b.insertAll(entries, [
            for (final (i, track) in tracks.indexed)
              LocalPlaylistTracksCompanion.insert(
                playlistId: id,
                trackId: track,
                serverId: _serverId,
                position: Value(i),
              ),
          ]);
        });
      }
    });
    return changed;
  }
}

/// The songs of a library as the lines of a playlist name them.
class _Songs {
  _Songs(this._byPath);

  final Map<String, String> _byPath;

  /// By a path without regard to case or accents, null where several are alike.
  late final Map<String, String?> _byKey = () {
    final out = <String, String?>{};
    for (final MapEntry(key: path, value: id) in _byPath.entries) {
      final key = nameKey(_plain(path));
      out[key] = out.containsKey(key) ? null : id;
    }
    return out;
  }();

  static String _plain(String path) => path.replaceAll(r'\', '/');

  /// The song [line] of the file at [playlist] names, if the library has it.
  String? find(String playlist, String line) {
    final folder = p.posix.dirname(_plain(playlist));
    for (final written in {line, _plain(line)}) {
      // Joined, a whole path takes the place of the folder.
      final path = p.posix.normalize(p.posix.join(folder, written));
      if (_byPath[path] ?? _byKey[nameKey(path)] case final id?) return id;
    }
    // "C:\Music\…", which is whole too.
    return _byKey[nameKey(_plain(line))];
  }
}
