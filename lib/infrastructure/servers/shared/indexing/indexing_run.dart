import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/servers/shared/database/id_groups.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_images.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_names.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_db_writer.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/moved_items.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/playlist_files.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// One indexing pass over a library: decides which files to read, writes
/// them in batches, and finishes the index when the walk is over.
///
/// - **Incremental** ("Update library"): a file is read only when it is new
///   or its modification time or size changed. [reReadAll] reads every file
///   ("Rebuild from scratch").
/// - **A file that could not be read** ([add], `unread`) is read by the next
///   run. Until then it stands under its file's name, or as the index already
///   had it.
/// - **A file in another place** keeps its row and its id, and with them
///   playlists, favourites, plays and downloads ([_settleMoved]). A track's id
///   is therefore asked for by path, [idOf], never worked out.
/// - **Covers**: after a complete walk, the images of every folder are compared
///   with those the index holds, without reading a file.
/// - **Deletions**: after a complete walk, tracks whose file was not seen
///   are removed, then the albums, artists and genres left without tracks. Not
///   those under a folder that could not be listed, and never after a
///   cancelled or failed walk.
/// - **A song that comes back**, there or in another place, is the one it was
///   ([_back]): a disk that was away for a run takes nothing along.
/// - **A rebuild keeps the user's data**: nothing is cleared up front, and each
///   file is written over its own row.
class IndexingRun {
  final LocalMusicDatabase db;
  final String serverId;
  final bool reReadAll;
  final String source;

  /// Whether the library was never read whole: its files are then as old as
  /// they say, not as the app is. Null: when nothing of it is known.
  final bool? firstTime;
  final IndexingBatchWriter writer;
  final IndexingErrors errors;
  final PlaylistFiles playlists;

  final DateTime _now = DateTime.now();

  /// By path.
  Map<String, IndexedFileState> _indexed = const {};
  final Map<String, String> _ids = {};

  /// Every id there is, or was given in this run.
  final Set<String> _taken = {};

  /// The paths seen, and of those the ones whose file is not what it was.
  final Set<String> _seen = {};
  final Set<String> _changed = {};

  /// The folders that could not be listed.
  Set<String> _unlisted = const {};

  /// What may be in another place now, by what tells it from the others.
  Map<String, List<IndexedFileState>> _lost = const {};
  List<IndexedFileState> _gone = const [];

  /// By id, the songs that went in an earlier run, and those of them that are
  /// here again.
  Map<String, IndexedFileState> _removed = const {};
  Map<String, IndexedFileState> _removedAt = const {};
  final Set<String> _returned = {};

  /// Files that may be one of [_lost]: which one is known when all are read.
  final List<(String mark, IndexedTrack track)> _held = [];

  /// Of the changed files, those whose place another song has taken.
  final Set<String> _replaced = {};

  /// Rows whose file may be one that could not be read.
  final Set<String> _waiting = {};
  final Set<String> _toReadAgain = {};
  int _read = 0;

  /// The albums and artists of the files that changed, for their covers.
  final Set<String> _covers = {};

  /// Not all of it could be read or written: the run does not count as one.
  bool failed = false;

  IndexingRun({
    required this.db,
    required this.serverId,
    required this.reReadAll,
    required this.source,
    this.firstTime,
    int batchSize = 250,
  }) : writer = IndexingBatchWriter(db, serverId, batchSize: batchSize),
       errors = IndexingErrors(source),
       playlists = PlaylistFiles(db, serverId);

  /// Loads the current index. Call once before [needsRead].
  Future<void> start() async {
    _indexed = await IndexingDbWriter.loadIndexedFiles(db, serverId);
    _taken.addAll(_indexed.values.map((f) => f.id));
    _removed = {
      for (final file in await IndexingDbWriter.loadRemoved(db, serverId))
        // One cut short before `takeBack` has its row already.
        if (_taken.add(file.id)) file.id: file,
    };
    _removedAt = {for (final file in _removed.values) file.path: file};
  }

  /// The id of the file at [path]: the one its row has. A new file has a hash
  /// of its server and path, and another one where a file that was there before
  /// took that along to its new place.
  String idOf(String path) =>
      _ids[path] ??= _indexed[path]?.id ?? _back(path) ?? _newId(path);

  /// The id of the song that was at [path] once, unless it is elsewhere now.
  String? _back(String path) {
    final id = _removedAt[path]?.id;
    return id != null && _returned.add(id) ? id : null;
  }

  String _newId(String path) {
    var id = IndexingDbWriter.makeId(serverId + path);
    for (var n = 1; !_taken.add(id); n++) {
      id = IndexingDbWriter.makeId('$serverId$path\n$n');
    }
    return id;
  }

  /// Whether a file to read is new or changed, and not only one that could not
  /// be read the last time: that one is tried again with nobody told.
  bool get hasNews => _hasNews;
  bool _hasNews = false;

  /// Records that the file at [path] exists and says whether it must be read.
  bool needsRead(String path, {DateTime? modifiedAt, int? size}) {
    _seen.add(path);
    final stored = _indexed[path];
    final changed =
        stored != null &&
        stored.differsFrom(modifiedAt: modifiedAt, size: size);
    if (changed) _changed.add(path);
    final needed = reReadAll || stored == null || stored.readAgain || changed;
    if (needed && (stored == null || stored.modifiedAt != null)) {
      _hasNews = true;
    }
    return needed;
  }

  /// The walk saw everything but what is under the [unlisted] folders. Called
  /// before the first [add], never after a walk cut short.
  void walked({Set<String> unlisted = const {}}) {
    _unlisted = unlisted;
    _gone = [
      for (final file in _indexed.values)
        if (!_seen.contains(file.path) && !isUnder(file.path, unlisted)) file,
    ];
    _lost = {};
    for (final file in [
      ..._gone,
      for (final path in _changed) _indexed[path]!,
    ]) {
      if (file.mark case final mark?) (_lost[mark] ??= []).add(file);
    }
    final before = <String, List<IndexedFileState>>{};
    for (final file in _removed.values) {
      if (file.mark case final mark? when !_lost.containsKey(mark)) {
        (before[mark] ??= []).add(file);
      }
    }
    _lost.addAll(before);
  }

  /// Takes a file that was read, or that could not be ([IndexedTrack.unread]):
  /// what the index already knows of one of those is worth more than its name.
  void add(IndexedTrack track) {
    final stored = _indexed[track.filePath];
    if (track.unread) {
      if (stored != null) {
        _toReadAgain.add(stored.id);
        return;
      }
      // It may be one of those that are gone: the next run says.
      final alike = [
        for (final file in _gone)
          if (file.size == null || file.size == track.fileSize) file.id,
      ];
      if (alike.isNotEmpty) {
        _waiting.addAll(alike);
        return;
      }
    }
    _read++;
    if (stored != null &&
        !track.unread &&
        (reReadAll || _changed.contains(track.filePath))) {
      _covers.addAll([track.albumId, track.artistId]);
    }
    if (stored == null) {
      final was = _removedAt[track.filePath];
      if (was != null && _isAnother(was, track)) {
        _ids[track.filePath] = _newId(track.filePath);
      } else if (was != null && was.mark == track.fingerprint) {
        writer.add(_row(track));
        return;
      }
    }
    final mark = [
      track.fingerprint,
      track.mark,
    ].where((m) => m != null && m != stored?.mark && _lost.containsKey(m));
    if (stored == null || _changed.contains(track.filePath)) {
      if (stored != null && _isAnother(stored, track)) {
        _replaced.add(stored.path);
      }
      if (mark.firstOrNull case final mark?) {
        _held.add((mark, track));
        return;
      }
    }
    writer.add(_row(track));
  }

  /// Tags that are corrected leave the sound as it was.
  static bool _isAnother(IndexedFileState stored, IndexedTrack now) {
    final (before, after) = (stored.durationMs, now.durationMs);
    return before != null &&
        after != null &&
        (before - after).abs() > 1000 &&
        stored.title != now.title;
  }

  IndexedRow _row(IndexedTrack track, {bool moved = false}) {
    final modified = track.fileModifiedAt;
    final first = firstTime ?? _indexed.isEmpty;
    return (
      id: idOf(track.filePath),
      track: track,
      same:
          moved ||
          idOf(track.filePath) == _indexed[track.filePath]?.id &&
              !_changed.contains(track.filePath),
      addedAt: first && modified != null && modified.isBefore(_now)
          ? modified
          : _now,
    );
  }

  /// Writes the pending tracks when a batch is full.
  Future<void> flushIfFull() async {
    try {
      await writer.flushIfFull();
    } catch (e, s) {
      failed = true;
      errors.add(e, s, 'writing a batch');
    }
  }

  /// Ends the run. With [complete] (the walk reached its end, and nothing was
  /// cancelled or failed) tracks not seen are deleted. With [follow] (it was
  /// not cancelled) favourites and the like go to the new ids of the artists
  /// and albums that moved. Pending writes are flushed and the counts updated
  /// either way, so a cancelled run keeps — and counts — what it read.
  /// [imagesOf] gives the images of a file's folders, by its path.
  Future<IndexingOutcome> finish({
    required bool complete,
    bool follow = true,
    TrackImages Function(String path)? imagesOf,
  }) async {
    var removed = 0;
    var moved = false;
    var lists = false;
    try {
      await writer.flush();
      await _forgetTimes();
      if (complete) await _settleMoved();
      await IndexingDbWriter.takeBack(db, serverId);
      if (complete && imagesOf != null) await _updateImages(imagesOf);
      // A walk that found nothing at all is far more likely an unmounted
      // drive or an unreachable share than a library emptied on purpose.
      if (complete && _seen.isNotEmpty) {
        removed = await IndexingDbWriter.removeMissing(db, serverId, {
          for (final path in _seen) idOf(path),
          for (final file in _indexed.values)
            if (isUnder(file.path, _unlisted)) file.id,
          ..._waiting,
        });
        lists = await playlists.write(
          idOf: {
            for (final file in _indexed.values)
              if (isUnder(file.path, _unlisted)) file.path: file.id,
            for (final path in _seen) path: idOf(path),
          },
          unlisted: _unlisted,
        );
      } else if (complete || follow) {
        await IndexingDbWriter.removeOrphans(db, serverId);
      }
      if (follow) {
        moved = await MovedItemsFollower(
          db,
          serverId,
        ).follow(complete: complete && _unlisted.isEmpty);
      }
      await IndexingDbWriter.settleNames(db, serverId);
      await IndexingDbWriter.updateCounts(db, serverId);
    } catch (e, s) {
      failed = true;
      ErrorReporter.report(
        e,
        s,
        source: source,
        context: 'finishing the index',
      );
    }
    errors.flush();
    return IndexingOutcome(
      read: _read,
      removed: removed,
      covers: _covers,
      moved: moved,
      playlists: lists,
      failed: failed,
    );
  }

  /// Reads the library's playlist files with [read], when they or the songs
  /// they name may have changed.
  Future<void> readPlaylists(Future<Uint8List> Function(String path) read) =>
      playlists.read(read, all: _hasNews || _gone.isNotEmpty);

  /// Gives the files of [_held] their rows, in one transaction.
  ///
  /// A file is one that was elsewhere only when it is the only one like it on
  /// both sides. Where the other place is not empty, what stands there now must
  /// be another song: one whose tags were changed, beside a copy of what it
  /// was, stays the same.
  Future<void> _settleMoved() async {
    if (_held.isEmpty) return;
    final arrived = <String, List<IndexedTrack>>{};
    for (final (mark, track) in _held) {
      (arrived[mark] ??= []).add(track);
    }
    // New place → what it was.
    final moves = <String, IndexedFileState>{
      for (final MapEntry(key: mark, value: tracks) in arrived.entries)
        if (tracks.length == 1 && _lost[mark]!.length == 1)
          tracks.single.filePath: _lost[mark]!.single,
    };
    // Two files that changed places vouch for each other.
    bool isFree(IndexedFileState file) => _removed.containsKey(file.id)
        ? !_returned.contains(file.id)
        : !_seen.contains(file.path) ||
              _replaced.contains(file.path) ||
              moves.containsKey(file.path);
    while (true) {
      final before = moves.length;
      moves.removeWhere((_, file) => !isFree(file));
      if (moves.length == before) break;
    }

    final held = {for (final (_, track) in _held) track.filePath};
    final left = [
      for (final file in moves.values)
        if (!_removed.containsKey(file.id) &&
            _seen.contains(file.path) &&
            !moves.containsKey(file.path))
          file.path,
    ];
    final taken = <String>[];
    for (final path in left) {
      _ids[path] = _newId(path);
      if (!held.contains(path)) taken.add(path);
    }
    for (final MapEntry(key: path, value: file) in moves.entries) {
      _ids[path] = file.id;
      _returned.add(file.id);
    }
    await db.transaction(() async {
      for (final path in taken) {
        await _copyRow(_indexed[path]!.id, idOf(path));
      }
      await writer.write([
        for (final (_, track) in _held)
          _row(
            track,
            // One written over says no more what it was.
            moved: switch (moves[track.filePath]) {
              final from? => !taken.contains(from.path),
              null => false,
            },
          ),
      ]);
    });
  }

  /// The song written over the row [from], whose own went elsewhere, gets one
  /// for itself.
  Future<void> _copyRow(String from, String to) async {
    final t = db.localTracks;
    final row =
        await (db.select(t)
              ..where((t) => t.serverId.equals(serverId) & t.id.equals(from)))
            .getSingleOrNull();
    if (row == null) return;
    await db
        .into(t)
        .insert(
          row
              .toCompanion(true)
              .copyWith(
                id: Value(to),
                addedAt: Value(_now),
                playCount: const Value(0),
                lastPlayedAt: const Value(null),
              ),
        );
    await db.customStatement(
      'INSERT OR IGNORE INTO local_track_genres (track_id, genre_id, server_id) '
      'SELECT ?, genre_id, server_id FROM local_track_genres '
      'WHERE server_id = ? AND track_id = ?',
      [to, serverId, from],
    );
  }

  /// Has the files of [_toReadAgain] read by the next run.
  Future<void> _forgetTimes() async {
    for (final ids in idGroups(_toReadAgain)) {
      await (db.update(db.localTracks)
            ..where((t) => t.serverId.equals(serverId) & t.id.isIn(ids)))
          .write(const LocalTracksCompanion(fileModifiedAt: Value(null)));
    }
  }

  /// Writes the images that are not the ones the index holds, and notes the
  /// albums and artists whose cover comes from one of them.
  Future<void> _updateImages(TrackImages Function(String path) imagesOf) async {
    final changed = <String, TrackImages>{};
    for (final path in _seen) {
      final stored = _indexed[path];
      if (stored == null) continue;
      final now = imagesOf(path);
      if (now == stored.images) continue;
      changed[idOf(path)] = now;
      _covers.addAll([
        if (now.folder != stored.images.folder) ?stored.albumId,
        ?stored.artistId,
      ]);
    }
    if (changed.isEmpty) return;
    await db.batch((b) {
      for (final MapEntry(key: id, value: images) in changed.entries) {
        b.update(
          db.localTracks,
          LocalTracksCompanion(
            folderImagePath: Value(images.folder),
            artistFolderImagePath: Value(images.artistFolder),
          ),
          where: (t) => t.serverId.equals(serverId) & t.id.equals(id),
        );
      }
    });
  }
}
