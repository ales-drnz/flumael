import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_limit.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_queue.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_versions.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/atomic_json.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/composite_artwork_blender.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

export 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart'
    show
        artworkCacheSize,
        artworkJpegQuality,
        largeArtworkQuality,
        largeArtworkSize;

/// Sentinel raised by `MusicService.fetchArtworkBytes` implementations
/// when a fetch fails for a reason that's likely to be temporary —
/// network timeout, 5xx, SMB pool exhausted, dropped TCP connection.
///
/// `ArtworkCacheService._doFetch` catches it and intentionally does NOT
/// write a negative-cache entry (which would freeze that thumbnail as
/// "missing" for 7 days). It answers with what is on disk and says that the
/// reason is passing ([CoverAnswer]): `ArtworkRetries` asks again for a cover
/// that is looked at.
///
/// Implementations should ONLY throw this for transient failures.
/// Confirmed-negative responses (404, "no artwork stored", empty
/// bytes) must return `null` so the negative cache CAN memoise them
/// — re-fetching every render for a track the server confirmed has
/// no artwork would defeat the cache entirely.
class ArtworkTransientException implements Exception {
  final String message;
  final Object? cause;
  const ArtworkTransientException(this.message, [this.cause]);
  @override
  String toString() =>
      'ArtworkTransientException: $message${cause == null ? '' : ' ($cause)'}';
}

/// Whether a server's [status] says that an item has no cover: it is not
/// there, or is there no more. No other refusal speaks of the cover.
bool saysNoArtwork(int status) => status == 404 || status == 410;

/// What became of a request for a cover: where it is on disk, null for none,
/// and whether that is only for now (a server away, a network lost).
typedef CoverAnswer = ({String? path, bool passing});

class ArtworkCacheService {
  // ─── Server-scoped pipeline ───────────────────────────────────────────────

  /// Returns the on-disk artwork path for [itemId] on [serverId]. On
  /// cache miss, calls [MusicService.fetchArtworkBytes] via [service],
  /// compresses + saves the result, and returns the new path.
  ///
  /// Single canonical entry point for every server type — Plex,
  /// Jellyfin, SMB, Local — because the underlying fetch is uniform
  /// behind [MusicService.fetchArtworkBytes].
  ///
  /// Returns null when no artwork is available; the `(serverId, itemId)`
  /// pair is then memoised in the persistent negative cache so
  /// subsequent calls — including across app restarts, up to
  /// [_negCacheTtl] — don't re-fetch until [forgetMissing] is called.
  ///
  /// Cache hits short-circuit before the fetch semaphore is acquired —
  /// they're a single `File.exists` check. Only actual misses pay the
  /// concurrency cost (capped to [_maxConcurrentFetches] inflight to
  /// keep upstream servers like Plex's `/photo/:/transcode` from
  /// thrashing on 50+ simultaneous resize requests).
  ///
  /// [version] is the server's stamp for the cover
  /// (`SingleArtworkRef.version`). A file on disk fetched under another
  /// version is **outdated**: it is fetched again (single-flight like any
  /// miss) and atomically replaced at the same path. Until the new bytes
  /// land — and if the fetch fails transiently — the outdated file is what
  /// is returned, so an unreachable server never blanks a cover. A null
  /// version never invalidates. See [ArtworkVersions].
  static Future<String?> getOrFetch({
    required MusicService service,
    required String serverId,
    required String itemId,
    String? albumId,
    String? version,
    bool skipNegativeCache = false,
  }) async => (await ask(
    service: service,
    serverId: serverId,
    itemId: itemId,
    albumId: albumId,
    version: version,
    skipNegativeCache: skipNegativeCache,
  )).path;

  /// [getOrFetch] for a cover that is looked at: says too whether a failure is
  /// passing, and throws [ArtworkNotWanted] when [wanted] says no as its turn
  /// comes, and nobody else asked for the same cover.
  static Future<CoverAnswer> ask({
    required MusicService service,
    required String serverId,
    required String itemId,
    String? albumId,
    String? version,
    bool skipNegativeCache = false,
    bool Function()? wanted,
  }) async {
    // File existence is the ground truth — check it FIRST, before the
    // negative cache. This handles the case where a previous fetch
    // failed (neg cache entry recorded), then a later foreground call
    // with skipNegativeCache=true succeeded and wrote the file. The
    // stale neg cache entry would otherwise hide the now-existing
    // file from background callers (list scrolls, palette pre-fetch)
    // for the full 7d TTL.
    final path = await ServerStoragePaths.artworkPath(serverId, itemId);
    final key = _negKey(serverId, itemId);
    final onDisk = await _hit(path);
    if (onDisk && await _isCurrent(key, version)) {
      return (path: path, passing: false);
    }

    await _ensureNegCacheLoaded();
    // [skipNegativeCache] is for foreground actions where the cost of
    // re-hitting the server is acceptable — typically the now-playing
    // track's artUri patch. List-scroll loads keep the default so a
    // single bad response doesn't waste bandwidth for 7 days. (An
    // outdated file on disk is not "missing": it skips the memo.)
    if (!onDisk && !skipNegativeCache && _isMissing(key, version)) {
      return (path: null, passing: false);
    }

    // In-flight dedup. The player's now-playing listeners and the UI
    // watchers (via `artworkPathProvider`) can all race for the same item
    // the moment a track changes. The first caller does the work, every
    // sibling caller awaits the same Future and gets the same path.
    final inflight = _inflightFetches[key];
    if (inflight != null && !inflight.ticket.isDropped) {
      inflight.ticket.join(wanted);
      _queue.raise(inflight.ticket);
      return inflight.answer;
    }
    final completer = Completer<CoverAnswer>();
    // Nobody else may be there to hear of a failure.
    completer.future.ignore();
    final ticket = ArtworkTicket()..join(wanted);
    _inflightFetches[key] = (ticket: ticket, answer: completer.future);
    try {
      final result = await _doFetch(
        service: service,
        serverId: serverId,
        itemId: itemId,
        albumId: albumId,
        version: version,
        path: path,
        key: key,
        ticket: ticket,
      );
      completer.complete(result);
      return result;
    } catch (e, st) {
      completer.completeError(e, st);
      rethrow;
    } finally {
      // One let go may have another in its place already.
      if (identical(_inflightFetches[key]?.ticket, ticket)) {
        _inflightFetches.remove(key);
      }
    }
  }

  /// The path of [itemId]'s cover kept large, asked of [service] when it is not
  /// on disk, or null: a service that has none, or does not answer now. Never
  /// remembered as missing: the cover itself says whether there is one.
  /// [wanted] as in [ask].
  static Future<String?> getOrFetchLarge({
    required LargeCovers? service,
    required String serverId,
    required String itemId,
    String? version,
    bool Function()? wanted,
  }) async {
    final path = await ServerStoragePaths.largeArtworkPath(serverId, itemId);
    final key = _largeKey(serverId, itemId);
    Future<bool> here() async =>
        await _hit(path) && await _isCurrent(key, version);
    if (await here()) return path;
    if (service == null) return null;
    if (!await _queue.enter(ArtworkTicket()..join(wanted))) {
      throw const ArtworkNotWanted();
    }
    try {
      if (await here()) return path;
      final bytes = await service.fetchLargeArtwork(itemId, version: version);
      if (bytes == null || bytes.isEmpty) return null;
      final written = await _writeBytes(bytes, path, skipCompression: true);
      if (written != null) ArtworkVersions.record(key, version);
      return written;
    } on ArtworkTransientException {
      return null; // The next one drawn large asks again.
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'artwork',
        key: 'fetch-large',
        context: 'fetching large cover $key',
      );
      return null;
    } finally {
      _queue.leave();
    }
  }

  static String _largeKey(String serverId, String itemId) =>
      _negKey(serverId, 'large/$itemId');

  /// Drops the large copy of a cover that is another one now.
  static Future<void> _dropLarge(String serverId, String itemId) async {
    ArtworkVersions.remove(_largeKey(serverId, itemId));
    try {
      final file = File(
        await ServerStoragePaths.largeArtworkPath(serverId, itemId),
      );
      if (await file.exists()) await file.delete();
    } catch (_) {} // best effort: a cleanup
  }

  /// Per-item in-flight fetch map — see the dedup block in
  /// [getOrFetch]. Keyed by `_negKey(serverId, itemId)` so the
  /// same item across servers doesn't cross-talk.
  static final Map<String, ({ArtworkTicket ticket, Future<CoverAnswer> answer})>
  _inflightFetches = {};

  /// Internal — the actual network + write step. Split out from
  /// [getOrFetch] so the inflight-dedup wrapper can stay flat and
  /// readable.
  static Future<CoverAnswer> _doFetch({
    required MusicService service,
    required String serverId,
    required String itemId,
    required String? albumId,
    required String? version,
    required String path,
    required String key,
    required ArtworkTicket ticket,
  }) async {
    if (!await _queue.enter(ticket)) throw const ArtworkNotWanted();
    try {
      // Another caller may have written it (or its new version) while
      // this one waited for a slot.
      final file = File(path);
      if (await file.exists() && await _isCurrent(key, version)) {
        return (path: path, passing: false);
      }

      // What to answer when no new bytes come: the outdated file, if one is
      // on disk — better the previous cover than a placeholder.
      Future<CoverAnswer> outdated({bool passing = false}) async =>
          (path: await file.exists() ? path : null, passing: passing);

      final Uint8List? bytes;
      try {
        bytes = await service.fetchArtworkBytes(
          itemId,
          albumId: albumId,
          version: version,
        );
      } on ArtworkTransientException {
        // Handled: not memoised, and asked for again while looked at.
        return await outdated(passing: true);
      } catch (e, s) {
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'artwork',
          key: 'fetch',
          context: 'fetching cover $key',
        );
        return await outdated();
      }
      if (bytes == null || bytes.isEmpty) {
        // The server says there is no cover any more: an outdated file
        // on disk is a cover it took away.
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {} // best effort: the memo below hides it anyway
        ArtworkVersions.remove(key);
        await _dropLarge(serverId, itemId);
        if (version != null) {
          // It names a cover and does not give it: an album still being
          // imported. Not a "no" to keep for a week.
          _refused[key] = (version, DateTime.now());
        } else {
          _recordNegEntry(key);
          _scheduleNegSave();
        }
        return (path: null, passing: false);
      }
      // Success: drop any stale negative-cache entry so non-force
      // callers (background scrolls, palette pre-fetch) immediately
      // see this artwork rather than waiting for the 7d TTL.
      _refused.remove(key);
      if (_noArtwork.remove(key) != null) {
        _scheduleNegSave();
      }
      if (await file.exists()) await _dropLarge(serverId, itemId);
      final written = await _writeBytes(
        bytes,
        path,
        skipCompression: service.capabilities.preScaledArtwork,
      );
      if (written != null) ArtworkVersions.record(key, version);
      return written == null
          ? await outdated()
          : (path: written, passing: false);
    } finally {
      _queue.leave();
    }
  }

  // ─── Fetch concurrency limiter ────────────────────────────────────────────

  /// Max concurrent in-flight `fetchArtworkBytes` calls across the whole
  /// app. 6 is the sweet spot empirically: enough to saturate a fast
  /// network link without overwhelming Plex's transcode pool (the
  /// typical bottleneck — Plex serializes resize work per session and
  /// queues the rest). SMB pool also tops out around this number.
  static const int _maxConcurrentFetches = 6;
  static final _queue = ArtworkQueue(slots: _maxConcurrentFetches);

  /// Returns the cached path if it exists on disk, else null. Pure
  /// lookup — never calls the network or the file extractor. Useful for
  /// widgets that want to render synchronously (no FutureBuilder) when
  /// the artwork is already there, and only fall back to [getOrFetch]
  /// on miss.
  ///
  /// With a [version], a file fetched under another one is not a hit (see
  /// [getOrFetch]); [cachedEntry] tells the two apart.
  static Future<String?> cachedPath({
    required String serverId,
    required String itemId,
    String? version,
  }) async {
    final entry = await cachedEntry(
      serverId: serverId,
      itemId: itemId,
      version: version,
    );
    return entry == null || entry.outdated ? null : entry.path;
  }

  /// The cached file for [itemId] on [serverId], if one is on disk, and
  /// whether it is **outdated** — fetched under a version other than
  /// [version] (see [ArtworkVersions]). Null when nothing is on disk.
  static Future<({String path, bool outdated})?> cachedEntry({
    required String serverId,
    required String itemId,
    String? version,
  }) async {
    final path = await ServerStoragePaths.artworkPath(serverId, itemId);
    if (!await _hit(path)) return null;
    final current = await _isCurrent(_negKey(serverId, itemId), version);
    return (path: path, outdated: !current);
  }

  /// Whether the file on disk for [key] may be served to a ref carrying
  /// [version]. Loads the version memo only when there is a version.
  static Future<bool> _isCurrent(String key, String? version) async {
    if (version == null) return true;
    await ArtworkVersions.ensureLoaded();
    return ArtworkVersions.accepts(key, version);
  }

  /// Whether the cover at [path] is on disk — and, when it is, a recorded
  /// use of it (the LRU of `ArtworkCacheLimit`). One `stat`, no more than
  /// an `exists` costs.
  static Future<bool> _hit(String path) async {
    final st = await FileStat.stat(path);
    if (st.type == FileSystemEntityType.notFound) return false;
    ArtworkCacheLimit.touchIfStale(path, st.modified);
    return true;
  }

  /// Pure in-memory lookup: has [itemId] on [serverId] been confirmed
  /// to have no artwork, within the TTL window? Returns false on
  /// expired entries (and drops them from the in-memory map as a
  /// side effect, same as [_isNegCached]). With a [version] an older "no" does
  /// not count: the server names a cover now ([_isMissing]).
  ///
  /// Used by `artworkPathProvider` as a fast-path filter so widgets
  /// for known-missing items never trigger a fetch and never observe
  /// `musicServiceControllerProvider` (saving per-item rebuilds on
  /// every server switch).
  static Future<bool> isKnownMissing({
    required String serverId,
    required String itemId,
    String? version,
  }) async {
    await _ensureNegCacheLoaded();
    return _isMissing(_negKey(serverId, itemId), version);
  }

  /// Drop negative-cache entries — the "we already confirmed no artwork
  /// for this item" memory — for [serverId]. When null, drops the
  /// entire negative cache.
  ///
  /// Call on server removal or when the user explicitly asks to refresh
  /// artwork (e.g. after editing tags on the server). Does NOT delete
  /// any files on disk; pair with [ServerStoragePaths.deleteServer]
  /// when you want both.
  ///
  /// Also drops the versions recorded for those covers ([ArtworkVersions]):
  /// its callers are the Clear-cache and server-removal paths, whose files
  /// are gone.
  static void forgetMissing({String? serverId}) {
    if (serverId == null) {
      _noArtwork.clear();
      _refused.clear();
    } else {
      _noArtwork.removeWhere((k, _) => k.startsWith('$serverId '));
      _refused.removeWhere((k, _) => k.startsWith('$serverId '));
    }
    ArtworkVersions.forget(serverId: serverId);
    CompositeArtworkBlender.forgetMissing(serverId: serverId);
    _scheduleNegSave();
  }

  /// Drops the cover of one item, file and memory, so that it is asked for
  /// again. Through `renewCovers`, which has what shows it look again.
  static Future<void> forgetCover(String serverId, String itemId) async {
    await _ensureNegCacheLoaded();
    final key = _negKey(serverId, itemId);
    _refused.remove(key);
    if (_noArtwork.remove(key) != null) _scheduleNegSave();
    ArtworkVersions.remove(key);
    final file = File(await ServerStoragePaths.artworkPath(serverId, itemId));
    if (await file.exists()) await file.delete();
    await _dropLarge(serverId, itemId);
  }

  // ─── Negative cache (persistent with TTL) ─────────────────────────────────

  /// Map of `'<serverId> <itemId>'` → epoch milliseconds when the entry
  /// was added. Persisted to `<persistentRoot>/`[_negCacheFilename] so the
  /// "no artwork available" memory survives app restarts.
  ///
  /// Without persistence, every restart would re-trigger network /
  /// extraction calls for items the server has already said "no" to —
  /// for libraries with many tracks lacking artwork, that's a noticeable
  /// load spike on first scroll after launch.
  ///
  /// **Important**: only populated on confirmed-negative responses
  /// (server returned 0 bytes / 404 / extraction yielded nothing).
  /// Transient failures (timeout, 5xx, network down) raise an
  /// [ArtworkTransientException] that propagates up through
  /// `_doFetch` WITHOUT touching this map — otherwise a single
  /// connection blip during launch would freeze a thumbnail as
  /// "missing" for the full 7-day TTL.
  /// LinkedHashMap insertion order = LRU order. Cap at [_negCacheMaxEntries]
  /// so a long-running session over a 50k-item library doesn't pile up
  /// thousands of dead entries before the next 7-day TTL sweep. On
  /// overflow we evict the oldest insertion(s) — they're the least
  /// likely to be re-rendered.
  static final LinkedHashMap<String, int> _noArtwork = LinkedHashMap();

  /// Soft cap on the in-memory negative cache. Empirical: an
  /// average-size album (~12 tracks) lacking artwork generates ~12
  /// entries; 8000 covers ~660 albums, comfortably above any realistic
  /// "what fits in the user's recent listening" set without consuming
  /// noticeable RAM (~400KB worst case).
  static const int _negCacheMaxEntries = 8000;

  /// Covers a server names (their version) but did not give when asked, and
  /// when that was. Asked for again after [_refusedTtl], or at once under
  /// another version; never saved.
  static final Map<String, (String, DateTime)> _refused = {};
  static const _refusedTtl = Duration(minutes: 5);

  /// Whether the cover is known to be missing. A [version] is the server
  /// saying there is one: an older "no" does not count against it.
  static bool _isMissing(String key, String? version) {
    if (version == null) return _isNegCached(key);
    final refused = _refused[key];
    return refused != null &&
        refused.$1 == version &&
        DateTime.now().difference(refused.$2) < _refusedTtl;
  }

  static void _recordNegEntry(String key) {
    // Touch the entry's insertion position so re-fetched-then-still-missing
    // items are treated as fresh (don't get evicted before genuinely-old
    // entries that haven't been re-checked).
    _noArtwork.remove(key);
    _noArtwork[key] = DateTime.now().millisecondsSinceEpoch;
    if (_noArtwork.length > _negCacheMaxEntries) {
      // Evict oldest until back under cap. Usually only 1 eviction per
      // overflow, so this loop terminates immediately.
      while (_noArtwork.length > _negCacheMaxEntries) {
        _noArtwork.remove(_noArtwork.keys.first);
      }
    }
  }

  /// Shared future for the lazy load of [_noArtwork] from disk. Pattern
  /// is "compute once, hand the same future to every concurrent
  /// caller" so the second caller doesn't see a half-loaded map and
  /// fall through to a wasted fetch. Resetting to null is a manual
  /// override for tests only.
  static Future<void>? _negCacheLoadFuture;
  static Timer? _saveDebounceTimer;

  /// How long a "no artwork" entry stays valid. After this, the entry
  /// is treated as stale and a re-fetch is attempted on the next
  /// request — covers the case where the user fixed the artwork on the
  /// server side after we cached the negative result. 7 days is the
  /// midpoint between "responsive to server-side changes" and "doesn't
  /// re-load nothing every other day".
  static const _negCacheTtl = Duration(days: 7);
  static const _negCacheFilename = 'artwork_negative_cache.json';

  /// Lazy-load the persistent negative cache on first access.
  /// Concurrency-safe via the shared-Future pattern — a second caller
  /// arriving while the I/O is in flight awaits the same future
  /// rather than seeing an empty map and falling through to wasted
  /// fetches. A flag set before the read completes would let a second caller
  /// through to the still-empty map.
  static Future<void> _ensureNegCacheLoaded() {
    return _negCacheLoadFuture ??= _doLoadNegCache();
  }

  static Future<void> _doLoadNegCache() async {
    try {
      final root = await ServerStoragePaths.persistentRoot();
      final file = File('${root.path}/$_negCacheFilename');
      if (!await file.exists()) return;
      final raw = await file.readAsString();
      if (raw.isEmpty) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final now = DateTime.now().millisecondsSinceEpoch;
      final ttlMs = _negCacheTtl.inMilliseconds;
      // Restore from disk in chronological order so insertion-order LRU
      // matches the on-disk timestamps (oldest evicted first if we
      // overflow). Sorting once on load is cheaper than per-entry insert
      // bookkeeping.
      final fresh =
          json.entries
              .map((e) => MapEntry(e.key, (e.value as num).toInt()))
              .where((e) => now - e.value < ttlMs)
              .toList()
            ..sort((a, b) => a.value.compareTo(b.value));
      // If the persisted set is bigger than the runtime cap (e.g. cap was
      // lowered between releases), trim the oldest excess entries.
      final start = fresh.length > _negCacheMaxEntries
          ? fresh.length - _negCacheMaxEntries
          : 0;
      for (var i = start; i < fresh.length; i++) {
        _noArtwork[fresh[i].key] = fresh[i].value;
      }
      // If we dropped any expired entries, persist the cleaned set.
      if (_noArtwork.length != json.length) _scheduleNegSave();
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'artwork',
        context: 'loading the negative cache',
      );
    }
  }

  /// Test-only hook to reset the lazy-load future so a fresh load
  /// runs on the next `_ensureNegCacheLoaded` call. Production code
  /// MUST NOT call this — clearing the flag mid-runtime would race
  /// with concurrent fetches that already observed the loaded state.
  @visibleForTesting
  static void debugResetNegCacheForTests() {
    _noArtwork.clear();
    _refused.clear();
    _negCacheLoadFuture = null;
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = null;
    _inflightFetches.clear();
    ArtworkVersions.debugReset();
  }

  /// Bool check + lazy expiry sweep. Out-of-band: removes expired entries
  /// as it sees them so the in-memory map doesn't accumulate stale keys.
  static bool _isNegCached(String key) {
    final ts = _noArtwork[key];
    if (ts == null) return false;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - ts > _negCacheTtl.inMilliseconds) {
      _noArtwork.remove(key);
      _scheduleNegSave();
      return false;
    }
    return true;
  }

  /// Debounced disk write — many `add`/`remove` operations during a
  /// scroll burst become a single write 5 seconds after the last
  /// mutation. The debounce window is intentionally short so a sudden
  /// app kill doesn't lose more than a few seconds of negative-cache
  /// updates (which would just cause re-fetches on next launch).
  static void _scheduleNegSave() {
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = Timer(const Duration(seconds: 5), _saveNegCache);
  }

  /// Encodes and writes the memo **off the UI isolate**: up to
  /// [_negCacheMaxEntries] entries, every five seconds of a scroll that
  /// keeps finding missing covers. The copy handed
  /// to the isolate is a plain map of strings to ints. Atomic (tmp +
  /// rename), and not flushed: it is a memo, and losing the last write only
  /// costs a re-fetch.
  static Future<void> _saveNegCache() async {
    try {
      final root = await ServerStoragePaths.persistentRoot();
      final path = '${root.path}/$_negCacheFilename';
      final snapshot = Map<String, int>.of(_noArtwork);
      await Isolate.run(() => writeJsonAtomically(path, snapshot));
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'artwork',
        key: 'save-negative-cache',
        context: 'saving the negative cache',
      );
    }
  }

  /// Runs a pending debounced save now. For tests.
  @visibleForTesting
  static Future<void> debugFlushNegCache() async {
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = null;
    await _saveNegCache();
  }

  static String _negKey(String serverId, String itemId) => '$serverId $itemId';

  // ─── Internal ─────────────────────────────────────────────────────────────

  /// Atomic write of artwork bytes to [fullPath].
  ///
  /// When [skipCompression] is true, [bytes] are written as-is — used
  /// for sources that already return pre-scaled, properly-compressed
  /// artwork (Plex/Jellyfin server-side transcode at
  /// `artworkCacheSize`). Skipping the expensive isolate-spawn +
  /// decode/resize/encode round-trip saves a transcode per cover.
  ///
  /// When false (default), the bytes go through [transcodeArtwork] to
  /// enforce the [artworkCacheSize] px, [artworkJpegQuality] JPEG
  /// invariant — required for SMB/Local where embedded artwork in
  /// `m4a`/`mp3`/`flac` tags can be any resolution / format / size
  /// (often raw multi-MB PNG that would balloon the cache).
  ///
  /// Returns the final path on success, null on any failure (decode,
  /// I/O, rename collision). The temp file is best-effort cleaned up if
  /// the rename fails.
  ///
  /// [_doFetch] already short-circuits on file existence after acquiring its
  /// fetch slot, so reaching this method implies the file isn't there.
  static Future<String?> _writeBytes(
    Uint8List bytes,
    String fullPath, {
    bool skipCompression = false,
  }) async {
    try {
      final Uint8List? dataToSave = skipCompression
          ? bytes
          : await transcodeArtwork(bytes);
      if (dataToSave == null) return null;

      // Temp file lives in the same dir as the target so `rename()`
      // stays atomic on POSIX. A cross-filesystem rename silently
      // degrades to copy+delete and can leave the cache torn if the
      // process is killed mid-flight.
      final tmpPath =
          '$fullPath.${Random().nextInt(0xFFFFFF).toRadixString(16)}.tmp';
      final tmpFile = File(tmpPath);

      // Belt-and-suspenders: ensure the parent dir exists before the
      // write. `ServerStoragePaths.artworkPath()` should have created
      // it, but `CacheController.clearImages` does a recursive
      // `serverDir.delete()` while in-flight fetches may still be
      // racing — the parent shard dir can vanish between dir creation
      // and the actual write. `Directory.create(recursive: true)` is
      // a cheap no-op when the dir already exists.
      try {
        await tmpFile.parent.create(recursive: true);
      } catch (_) {}

      try {
        // No `flush`: an fsync per cover — six at once while a grid
        // scrolls — for a cache the OS may evict and we re-fetch on
        // demand. The rename keeps it atomic; a crash can lose the cover,
        // never tear it. (The offline covers, which cannot be re-fetched
        // offline, still flush.)
        await tmpFile.writeAsBytes(dataToSave);
        await tmpFile.rename(fullPath);
        ArtworkCacheLimit.noteWrite();
      } catch (e, s) {
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'artwork',
          key: 'write',
          context: 'writing cover $fullPath',
        );
        try {
          await tmpFile.delete();
        } catch (_) {}
        return null;
      }
      return fullPath;
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'artwork',
        key: 'write-prepare',
        context: 'preparing cover $fullPath',
      );
      return null;
    }
  }
}
