import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/downloads/download_index_store.dart';
import 'package:flumael/infrastructure/downloads/legacy_downloads_import.dart';
import 'package:flumael/infrastructure/downloads/song_files.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// The offline index as `DownloadService` sees it: the `downloads` rows
/// ([DownloadIndexStore]) and the active server's projection of them, which
/// the sync questions the UI asks on every build read with no query.
///
/// Owns everything about the index that is not a download: loading the
/// projection (once per server, single-flight, with the files that are gone
/// pruned, unless all of them are: a disk not there yet), the legacy JSON import, recording and removing entries, the
/// wipes, and the purge of a removed server. `DownloadService` keeps the
/// batches, the transfers, the snapshots and the state the UI watches;
/// [onChanged] is how it hears that the projection changed, and
/// [afterLoad] is its part of a load (the snapshots, the notification).
///
/// **The row is written first, the projection after**, so a failed write
/// leaves it as it was. **A load belongs to a generation**: [reset] (a
/// server change) starts a new one, and a load of an earlier generation —
/// or one that outlived its notifier ([alive] false) — writes nothing.
class DownloadIndex {
  DownloadIndex(
    LocalMusicDatabase db, {
    required String? Function() activeServerId,
    required bool Function() alive,
    required void Function() onChanged,
    required Future<void> Function() beforeLoad,
    required Future<void> Function(bool Function() stale) afterLoad,
  }) : _db = db,
       _store = DownloadIndexStore(db),
       _activeServerId = activeServerId,
       _alive = alive,
       _onChanged = onChanged,
       _beforeLoad = beforeLoad,
       _afterLoad = afterLoad;

  final LocalMusicDatabase _db;
  final DownloadIndexStore _store;

  /// The own server in use; null with none, and once the notifier is
  /// disposed (everything after an `await` reads the server through here).
  final String? Function() _activeServerId;
  final bool Function() _alive;
  final void Function() _onChanged;
  final Future<void> Function() _beforeLoad;
  final Future<void> Function(bool Function() stale) _afterLoad;

  // ─── The projection ─────────────────────────────────────────────────────

  /// The active server's entries, by item id. Changed only after the row
  /// was written, so it never claims a download the database doesn't have.
  Map<String, DownloadEntry> _entries = {};
  bool _loaded = false;

  /// Whether the active server's projection has loaded.
  bool get isLoaded => _loaded;

  /// The active server's entry for [itemId], or null.
  DownloadEntry? operator [](String itemId) => _entries[itemId];

  bool contains(String itemId) => _entries.containsKey(itemId);

  Iterable<DownloadEntry> get entries => _entries.values;

  /// The ids of every downloaded track of the active server.
  Set<String> get ids => _entries.keys.toSet();

  /// Whether the active server's songs are all out of reach, so that what is
  /// not found says nothing ([SongCheck]).
  bool get isAway => _away;
  bool _away = false;

  /// Songs of the active server found cut short, whose files were let go: they
  /// are asked for again. Answers once.
  List<MediaEntity> takeCut() {
    final cut = _cut;
    _cut = [];
    return cut;
  }

  List<MediaEntity> _cut = [];

  /// Forgets the projection (a server change). A load in flight is now
  /// stale; the next [load] starts afresh.
  void reset() {
    _entries = {};
    _loaded = false;
    _away = false;
    _cut = [];
    _loading = null;
    _generation++;
  }

  /// Empties the projection after its rows were wiped, but for [keep].
  void forgetEntries({Set<String> keep = const {}}) =>
      _entries.removeWhere((id, _) => !keep.contains(id));

  // ─── Loading ────────────────────────────────────────────────────────────

  Future<void>? _loading;

  /// Bumped on every [reset]. A load started for an earlier generation (or
  /// by a notifier since disposed) writes nothing: its results belong to a
  /// server, or a notifier, that is no longer this one.
  int _generation = 0;

  /// Loads the active server's projection (once; concurrent callers share
  /// it).
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final generation = _generation;
    bool stale() => !_alive() || generation != _generation;
    final serverId = _activeServerId();
    if (serverId == null || _purged.contains(serverId)) {
      _loaded = true;
      return;
    }
    try {
      await _beforeLoad();
      await ensureImported(serverId);
      if (stale()) return;
      final entries = await _store.loadAll(serverId);
      if (stale() || _activeServerId() != serverId) return;
      // Removed meanwhile: statting would recreate its directory.
      if (_purged.contains(serverId)) return;

      // Drop entries whose audio file no longer exists (a manual cleanup, a
      // wiped folder): the Downloads page would list tracks that aren't
      // playable offline.
      final root = (await ServerStoragePaths.persistentRoot()).path;
      final check = await checkSongs(root, serverId, [
        for (final e in entries) (itemId: e.itemId, ext: e.ext, size: e.size),
      ]);
      if (stale()) return;
      final cut = <DownloadEntry>[];
      final sizes = <String, int>{};
      for (final e in check.sizes.isEmpty ? const <DownloadEntry>[] : entries) {
        final size = check.sizes[e.itemId];
        if (size == null) continue;
        e.isCutAt(size) ? cut.add(e) : sizes[e.itemId] = size;
      }
      final dropped = {...check.missing, for (final e in cut) e.itemId};
      if (!check.away && !_purged.contains(serverId)) {
        if (dropped.isNotEmpty) {
          for (final e in entries) {
            // Most have no file: those are the pages and the cut ones.
            if (dropped.contains(e.itemId)) {
              await _deleteQuietly(root, serverId, e);
            }
          }
          await _store.removeMany(serverId, dropped);
          debugPrint(
            'DownloadIndex: pruned ${dropped.length} index entries '
            '(no usable file on disk)',
          );
        }
        if (sizes.isNotEmpty) await _store.setSizes(serverId, sizes);
      }
      if (stale() || _activeServerId() != serverId) return;
      _away = check.away;
      _cut = [
        for (final e in cut)
          if (!e.automatic) ?e.track,
      ];
      // A download saved while this ran is already in [_entries]: keep it.
      _entries = {
        for (final e in entries)
          if (!dropped.contains(e.itemId))
            e.itemId: switch (sizes[e.itemId]) {
              final size? => e.sized(size),
              null => e,
            },
        ..._entries,
      };
      _onChanged();
    } catch (e, s) {
      if (stale()) return;
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'loading the offline index of $serverId',
      );
    }
    if (stale()) return;
    _loaded = true;
    await _afterLoad(stale);
  }

  static Future<void> _deleteQuietly(
    String root,
    String serverId,
    DownloadEntry e,
  ) async {
    try {
      await File(
        ServerStoragePaths.songPathUnder(root, serverId, e.itemId, e.ext),
      ).delete();
    } catch (_) {
      // Best effort: gone already, or seen to by the next [reconcile].
    }
  }

  // ─── Legacy import ──────────────────────────────────────────────────────

  /// Imports of a server's legacy JSON sidecars, one per server per session
  /// ([LegacyDownloadsImport]). Every path that reads a server's index goes
  /// through [ensureImported] first, the active server's or another.
  final Map<String, Future<void>> _imports = {};

  Future<void> ensureImported(String serverId) =>
      _imports[serverId] ??= _import(serverId);

  Future<void> _import(String serverId) async {
    try {
      final dir = await ServerStoragePaths.songsDir(serverId);
      final result = await LegacyDownloadsImport.run(_db, serverId, dir);
      if (!result.isEmpty) {
        debugPrint(
          'DownloadIndex: imported ${result.downloads} downloads and '
          '${result.snapshots} snapshots of $serverId into the database',
        );
      }
    } catch (e, s) {
      // Asked again next time; the files are only renamed after a commit.
      _imports.remove(serverId)?.ignore();
      // Disposed meanwhile (its database may be closed): nothing to report.
      if (!_alive()) return;
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'importing the offline index of $serverId',
      );
    }
  }

  // ─── Writes ─────────────────────────────────────────────────────────────

  /// Records [entry] for the active server [serverId]: one row upsert, then
  /// the projection. Nothing for a purged server; the projection only while
  /// [serverId] is still the active one.
  Future<void> save(String serverId, DownloadEntry entry) async {
    if (_purged.contains(serverId)) return;
    // The row first: if it throws, the projection stays as it was.
    await _store.upsert(serverId, entry);
    if (_activeServerId() != serverId || _purged.contains(serverId)) return;
    _entries[entry.itemId] = entry;
    _onChanged();
  }

  /// The entries of [serverId]: the projection for the active server
  /// (kept in sync with running downloads), the rows for another. Throws
  /// when another server's rows cannot be read.
  Future<Iterable<DownloadEntry>> entriesOf(String serverId) async {
    if (_activeServerId() == serverId) {
      if (!_loaded) await load();
      return _entries.values;
    }
    if (_purged.contains(serverId)) return const [];
    await ensureImported(serverId);
    return _store.loadAll(serverId);
  }

  /// [serverId]'s entry for [itemId], from its rows (another server's).
  Future<DownloadEntry?> rowOf(String serverId, String itemId) async {
    await ensureImported(serverId);
    return _store.get(serverId, itemId);
  }

  /// The servers with downloads here.
  Future<List<String>> servers() async => [
    for (final id in await _store.serverIds())
      if (!_purged.contains(id)) id,
  ];

  /// What the app saved by itself of [serverId].
  Future<List<SongFile>> automaticOf(String serverId) async =>
      _purged.contains(serverId) ? const [] : _store.automatic(serverId);

  /// What [serverId]'s downloads take, as the index has it.
  Future<({int bytes, int count})> usageOf(
    String serverId, {
    required bool automatic,
  }) => _store.usage(serverId, automatic: automatic);

  /// Makes [itemIds] of [serverId] songs that were asked for.
  Future<void> markAsked(String serverId, Iterable<String> itemIds) async {
    await _store.markAsked(serverId, itemIds);
    if (_activeServerId() != serverId) return;
    for (final id in itemIds) {
      if (_entries[id] case final entry?) _entries[id] = entry.asked();
    }
  }

  /// Says of [itemIds] of [serverId] whether only a playlist is why they are
  /// here.
  Future<void> setForPlaylist(
    String serverId,
    Iterable<String> itemIds, {
    required bool forPlaylist,
  }) async {
    await _store.setForPlaylist(serverId, itemIds, forPlaylist: forPlaylist);
    if (_activeServerId() != serverId) return;
    for (final id in itemIds) {
      if (_entries[id] case final entry?) {
        _entries[id] = entry.here(forPlaylist: forPlaylist);
      }
    }
  }

  /// Drops [itemId]'s row of [serverId], and its entry if that is the active
  /// server.
  Future<void> removeRow(String serverId, String itemId) async {
    await _store.remove(serverId, itemId);
    if (_activeServerId() != serverId) return;
    if (_entries.remove(itemId) != null) _onChanged();
  }

  /// Compares [serverId]'s folder with its rows, and mends both: a row whose
  /// file is gone goes, one with a wrong size is corrected, and a file no row
  /// knows is deleted, since nothing could play it or count it. Answers whether
  /// anything changed.
  ///
  /// Never touched: a folder whose songs are all out of reach
  /// ([SongCheck.away]), one of a server with no rows at all, or whose old
  /// index could not be imported (the index was lost, not the music), what [inUse] answers for, what is not named as a
  /// song is, and what is less than an hour old.
  Future<bool> reconcile(
    String serverId, {
    required bool Function(String itemId) busy,
    required bool Function(String path) inUse,
  }) async {
    if (_purged.contains(serverId)) return false;
    await ensureImported(serverId);
    // One that failed is forgotten, to be asked for again.
    final imported = _imports.containsKey(serverId);
    final root = (await ServerStoragePaths.persistentRoot()).path;
    final songs = await _store.files(serverId);
    final check = await checkSongs(root, serverId, songs, everything: true);
    if (!_alive() || _purged.contains(serverId)) return false;
    for (final path in [
      ...check.leftovers,
      if (songs.isNotEmpty && imported) ...check.strangers,
    ]) {
      if (inUse(path) || _purged.contains(serverId)) continue;
      try {
        await File(path).delete();
      } on FileSystemException {
        // Best effort: held, or gone meanwhile. The next time.
      }
    }
    if (songs.isEmpty || check.away) return false;
    var changed = false;
    final exts = {for (final s in songs) s.itemId: s.ext};
    final gone = <String>[];
    for (final id in check.missing) {
      if (busy(id)) continue;
      final file = File(
        ServerStoragePaths.songPathUnder(root, serverId, id, exts[id]!),
      );
      // A page or an empty file is there, and is left to the next load.
      if (!await file.exists()) gone.add(id);
    }
    for (final id in gone) {
      if (busy(id) || _purged.contains(serverId)) continue;
      await removeRow(serverId, id);
      changed = true;
    }
    final sizes = {
      for (final MapEntry(:key, :value) in check.sizes.entries)
        if (!busy(key)) key: value,
    };
    if (sizes.isNotEmpty) {
      await _store.setSizes(serverId, sizes);
      if (_activeServerId() == serverId) {
        for (final MapEntry(:key, :value) in sizes.entries) {
          if (_entries[key] case final e?) _entries[key] = e.sized(value);
        }
      }
      changed = true;
    }
    return changed;
  }

  /// Whether a download of [serverId] still uses the offline cover
  /// [coverKey].
  Future<bool> usesCover(String serverId, String coverKey) =>
      _store.usesCover(serverId, coverKey);

  // ─── Wipes ──────────────────────────────────────────────────────────────

  /// Wipes [serverId]'s rows and any legacy JSON sidecar not imported yet
  /// (which would otherwise come back). The projection is the caller's:
  /// see [forgetEntries]. The rows of [keep] stay: their files could not be
  /// deleted.
  Future<void> clearServer(
    String serverId, {
    Set<String> keep = const {},
  }) async {
    await _imports[serverId];
    try {
      await _store.clearServer(serverId, keep: keep);
      await _deleteLegacySidecars(
        Directory(
          '${(await ServerStoragePaths.persistentRoot()).path}/$serverId',
        ),
      );
      _imports[serverId] = Future<void>.value();
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'clearing the offline index of $serverId',
      );
    }
  }

  static Future<void> _deleteLegacySidecars(Directory dir) async {
    for (final name in LegacyDownloadsImport.fileNames) {
      final file = File('${dir.path}/$name');
      if (await file.exists()) await file.delete();
    }
  }

  // ─── Server removal ─────────────────────────────────────────────────────

  /// Servers removed from the configuration during this session. Nothing
  /// may write their rows again: see [purge].
  final Set<String> _purged = {};

  bool isPurged(String serverId) => _purged.contains(serverId);

  /// A server id is a UUID minted per configuration, so seeing a purged one
  /// come back means it really was re-added.
  void unpurge(String serverId) => _purged.remove(serverId);

  /// Marks [serverId] purged first, so no write that starts afterwards (a
  /// download landing, the orphan prune of a load) can put a row back,
  /// waits for an import of its sidecars and a load still in flight, then
  /// deletes its rows; a row write already issued runs before the delete
  /// (one connection, in order).
  Future<void> purge(String serverId) async {
    _purged.add(serverId);
    await _imports[serverId];
    // A load in flight writes rows: let it finish before they go.
    await _loading;
    await _store.clearServer(serverId);
  }
}
