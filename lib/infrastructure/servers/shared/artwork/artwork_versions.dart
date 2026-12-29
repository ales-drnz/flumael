import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flumael/infrastructure/servers/shared/artwork/atomic_json.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// Which server version each cached cover was fetched under.
///
/// A cover's cache file sits at a path made of `serverId + itemId` alone
/// (`<cache>/<serverId>/<id[:2]>/<id>.jpg`), so a cover replaced on the
/// server would be served from disk forever. `SingleArtworkRef.version`
/// carries the server's stamp (Jellyfin's image tag, Plex's thumb
/// timestamp); this memo says which stamp the file on disk belongs to, and
/// `ArtworkCacheService` refetches — to the same path — when a ref brings a
/// different one.
///
/// **Why a memo and not the filename or a sidecar.** A versioned filename
/// would leave one file per version (and the album, track and composite
/// views of one cover would have to agree on the version to share a file);
/// a sidecar per cover is a second `stat` + read on every cache hit, the
/// hottest path of the app. This is one in-memory lookup, loaded once,
/// persisted like the negative cache: `<persistentRoot>/artwork_versions.json`,
/// debounced, encoded off the UI isolate, atomic.
///
/// **What a ref is checked against.** The current version *and the few it
/// replaced* (`_historyDepth`). Entities persisted before a change — a saved
/// queue, a For You snapshot — still carry the old stamp; without the
/// history, an old ref and a new one on screen together would refetch the
/// cover from each other in turn. An old stamp is older, never newer, so it
/// is served the current file.
///
/// **A cover cached with no record is adopted**, not refetched: the first
/// versioned ref to see it records its version. Covers with no entry (never
/// recorded, or evicted from the memo) would otherwise all be
/// downloaded again at once. The price: a cover changed *before* its first
/// versioned sight stays as it is until the next change, or a Clear cache.
///
/// A null version never invalidates anything.
class ArtworkVersions {
  ArtworkVersions._();

  static const _filename = 'artwork_versions.json';

  /// How many versions one entry remembers, the current one first.
  static const _historyDepth = 4;

  /// Entries kept, least recently written dropped first. An entry dropped
  /// only costs an adoption (see the class doc), never a wrong cover.
  @visibleForTesting
  static int maxEntries = 20000;

  /// `'<serverId> <itemId>'` → versions, current first. Insertion order is
  /// write order.
  static final LinkedHashMap<String, List<String>> _versions = LinkedHashMap();

  static Future<void>? _loadFuture;
  static Timer? _saveTimer;

  /// Loads the memo once; concurrent first callers share the same future.
  static Future<void> ensureLoaded() => _loadFuture ??= _load();

  static Future<void> _load() async {
    try {
      final root = await ServerStoragePaths.persistentRoot();
      final file = File('${root.path}/$_filename');
      if (!await file.exists()) return;
      final raw = await file.readAsString();
      if (raw.isEmpty) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      for (final e in json.entries) {
        final v = e.value;
        if (v is List && v.isNotEmpty) {
          _versions[e.key] = [for (final s in v) s.toString()];
        }
      }
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'artwork',
        context: 'loading the cover versions',
      );
    }
  }

  /// Whether the cover cached for [key] may be served to a ref carrying
  /// [version]. Call only for a file that is on disk, after [ensureLoaded].
  ///
  /// True for a null version, a version the file was fetched under or one
  /// it has since replaced, and — adopting it — for any version when
  /// nothing is recorded. False only when a different, unknown version
  /// arrives: the server's cover changed.
  static bool accepts(String key, String? version) {
    if (version == null) return true;
    final known = _versions[key];
    if (known == null) {
      _put(key, [version]);
      return true;
    }
    return known.contains(version);
  }

  /// Records that the file for [key] was just written from a fetch under
  /// [version]. A null version forgets the entry: the file is the server's
  /// current cover but its stamp is unknown, and the next versioned ref
  /// adopts it.
  static void record(String key, String? version) {
    if (version == null) {
      if (_versions.remove(key) != null) _scheduleSave();
      return;
    }
    final previous = _versions[key] ?? const <String>[];
    _put(key, [
      version,
      ...previous.where((v) => v != version).take(_historyDepth - 1),
    ]);
  }

  /// Drops the entry for [key] (its file was deleted).
  static void remove(String key) {
    if (_versions.remove(key) != null) _scheduleSave();
  }

  /// Drops [serverId]'s entries, or every entry when null. Called with the
  /// negative cache's `forgetMissing` — on Clear cache and server removal,
  /// whose files are gone.
  static void forget({String? serverId}) {
    if (serverId == null) {
      _versions.clear();
    } else {
      _versions.removeWhere((k, _) => k.startsWith('$serverId '));
    }
    _scheduleSave();
  }

  static void _put(String key, List<String> versions) {
    _versions.remove(key);
    _versions[key] = versions;
    while (_versions.length > maxEntries) {
      _versions.remove(_versions.keys.first);
    }
    _scheduleSave();
  }

  static void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 5), _save);
  }

  static Future<void> _save() async {
    try {
      final root = await ServerStoragePaths.persistentRoot();
      final path = '${root.path}/$_filename';
      final snapshot = {
        for (final e in _versions.entries) e.key: List<String>.of(e.value),
      };
      await Isolate.run(() => writeJsonAtomically(path, snapshot));
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'artwork',
        key: 'save-versions',
        context: 'saving the cover versions',
      );
    }
  }

  /// The versions recorded for [key], current first. For tests.
  @visibleForTesting
  static List<String>? debugVersionsOf(String key) => _versions[key];

  /// Runs a pending save now. For tests.
  @visibleForTesting
  static Future<void> debugFlush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _save();
  }

  /// Forgets the memo and reloads it from disk on next use. For tests
  /// (through `ArtworkCacheService.debugResetNegCacheForTests`, which is
  /// why it is not `@visibleForTesting` itself).
  static void debugReset() {
    _versions.clear();
    _loadFuture = null;
    _saveTimer?.cancel();
    _saveTimer = null;
  }
}
