import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/album_snapshot_store.dart';
import 'package:flumael/infrastructure/downloads/download_failure.dart';
import 'package:flumael/infrastructure/downloads/download_index.dart';
import 'package:flumael/infrastructure/downloads/download_index_store.dart';
import 'package:flumael/infrastructure/downloads/download_queue_store.dart';
import 'package:flumael/infrastructure/downloads/download_state.dart';
import 'package:flumael/infrastructure/downloads/download_transfer.dart';
import 'package:flumael/infrastructure/downloads/offline_covers.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_controller.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/downloads/song_files.dart';
import 'package:flumael/infrastructure/downloads/stale_parts.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_loudness.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/device_space.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/infrastructure/storage/songs_in_use.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:flumael/infrastructure/downloads/download_state.dart';

part 'download_service.g.dart';

@Riverpod(keepAlive: true)
class DownloadService extends _$DownloadService {
  /// Album / playlist downloads, in order; the first is the one running.
  /// Mirrored into [DownloadState.batches] for the UI.
  final List<_Batch> _batches = [];
  bool _runningBatches = false;

  /// Tracks whose download was stopped — one at a time from a menu, the
  /// current track of a batch that was stopped, or whatever was running
  /// when the active server changed. Checked by the transfer and removed
  /// when that track's download ends.
  final Set<DownloadKey> _canceled = {};

  /// The tracks with a [downloadTrack] running. A second download of one
  /// of them (a single download, then its album) waits for the first: the two
  /// would share one stop, and write the same file.
  final Set<DownloadKey> _downloading = {};

  /// The end of each of those, for who asked for the same track meanwhile:
  /// true when it was stopped. One being let go ([_letGo]) is here too, so that
  /// who asks for it waits, and fetches it again.
  final Map<DownloadKey, Completer<bool>> _ending = {};

  /// Those of [_downloading] that "Auto download" began, and nobody asked for.
  final Set<DownloadKey> _unasked = {};

  /// The tracks with a [downloadTrack] that has not ended, the time it waits
  /// for an [_unasked] one included.
  final Set<DownloadKey> _pressed = {};

  /// Goes up with every track the server sent: it answers. One that was here
  /// already says nothing of it.
  int _landed = 0;

  /// The bytes the single downloads running or waiting should take, for the
  /// next one to know what is left of the disk.
  final Map<DownloadKey, int> _expected = {};

  /// What is still to do, for the next launch.
  late final DownloadQueueStore _queue = DownloadQueueStore(_db);

  /// The writes to [_queue], one after the other.
  Future<void> _queueWrites = Future<void>.value();

  /// Between the tries of a download that waits; the last one repeats.
  @visibleForTesting
  static List<Duration> waits = const [
    Duration(seconds: 15),
    Duration(minutes: 1),
    Duration(minutes: 3),
    Duration(minutes: 5),
  ];

  /// The tries a track gets while the server answers but does not send it, and
  /// the waits in a row a batch gets for the same.
  static const int _tries = 4;

  /// The waits in a row for a server that cannot be reached, before the next
  /// track, and the next batch, have their turn: it may be this one alone that
  /// never comes.
  static const int _awayRounds = 3;

  /// Ends the wait of [_pause] early.
  Completer<void>? _wake;

  void _wakeUp() {
    final wake = _wake;
    if (wake != null && !wake.isCompleted) wake.complete();
  }

  /// The copies running, and their partial files.
  final DownloadTransfer _transfer = DownloadTransfer();

  /// The last sweep of the active server's partial downloads, started
  /// when its index loads.
  Future<int>? _partsSweep;

  @visibleForTesting
  Future<int>? get staleSweep => _partsSweep;

  void _markCanceled(DownloadKey key) {
    _canceled.add(key);
    _transfer.cancel(key);
  }

  bool _isActive(DownloadKey key) => _serverIdOrNull() == key.serverId;

  /// Whether the download of [key] must stop: the user's stop, or a server
  /// that is no longer the active one (which is true before
  /// [_onServerChange] has run) or was removed.
  bool _isCanceled(DownloadKey key) =>
      _canceled.contains(key) ||
      !_isActive(key) ||
      _index.isPurged(key.serverId);

  late final LocalMusicDatabase _db = ref.read(localMusicDatabaseProvider);

  /// The offline index: the `downloads` rows and the active server's
  /// projection of them, its loading, import, wipes and purge
  /// ([DownloadIndex]). This service hears of a changed projection through
  /// [_publishIndex] and finishes a load in [_afterIndexLoad].
  late final DownloadIndex _index = DownloadIndex(
    _db,
    activeServerId: _serverIdOrNull,
    alive: () => ref.mounted,
    onChanged: _publishIndex,
    beforeLoad: () => _moved,
    afterLoad: _afterIndexLoad,
  );

  /// Album snapshots captured at download time (the `album_snapshots`
  /// tables). Consumed by the Downloads library section to show the full
  /// track list of a downloaded album even when offline, greying out tracks
  /// that aren't actually downloaded. Mutating it never notifies on its own —
  /// this service decides when listeners need to hear about it.
  late final AlbumSnapshotStore _snapshots = AlbumSnapshotStore(
    _db,
    () => ref.read(ownServerIdProvider),
  );

  /// The album covers kept beside the audio.
  late final OfflineCovers _covers = OfflineCovers(
    _index,
    activeServerId: _serverIdOrNull,
  );

  @override
  DownloadState build() {
    // Reactive: when the user switches the active server, drop the
    // in-memory metadata + snapshots and reload the new server's from the
    // database. Each server gets its own Downloads page.
    //
    // The listener can fire synchronously during a widget life-cycle
    // (e.g. when a ConsumerStatefulElement resumes its subscriptions
    // from `_updateTickerMode` → `didChangeDependencies`). Mutating
    // `state` in that window throws "Tried to modify a provider while
    // the widget tree was building". Defer to a microtask so the
    // mutation lands after the current frame settles.
    ref.listen(ownServerIdProvider, (prev, next) {
      if (prev == next) return;
      Future.microtask(() {
        // Guard: provider may have been disposed between the listener
        // firing and the microtask executing.
        if (!ref.mounted) return;
        _onServerChange(next);
      });
    });

    // The same server again, connected anew: what waited for it goes on.
    ref.listen(ownMusicServiceProvider, (_, _) => _wakeUp());
    // Less for the songs the app saves: what is beyond goes at once.
    ref.listen(autoSaveGbProvider, (before, now) {
      if (before != null && now < before) unawaited(enforceAutoSave());
    });
    // A phone's system stops the app, and its connections with it.
    final life = AppLifecycleListener(
      onPause: () {
        _outOfSight = true;
        _settleSleep();
      },
      onResume: () {
        _outOfSight = false;
        _settleSleep();
        _wakeUp();
      },
    );
    ref.onDispose(life.dispose);
    _moved = _moveOldLimit();

    // Server removal reaches this service through the hook registry: the
    // controller cannot read this provider (it depends on the controller).
    ref.onDispose(ref.read(serverPurgeHooksProvider).register(purgeServer));
    ref.onDispose(_wakeUp);

    _loadMetadataCache();
    return DownloadState(progress: {});
  }

  // ─── Server scoping ─────────────────────────────────────────────────────

  /// Returns the active server's id, or throws when invoked without a
  /// connected server. Throwing surfaces the bug to the caller — every
  /// download / lookup operation only makes sense in the context of
  /// "this server's library".
  String _requireServerId() {
    final id = _serverIdOrNull();
    if (id == null) {
      throw StateError('DownloadService called without an active server');
    }
    return id;
  }

  /// Lookup variant of [_requireServerId] — returns null instead of
  /// throwing. Used by load-on-startup paths that should silently
  /// no-op when the user opens the app with no server registered.
  ///
  /// Null once the notifier is disposed, too: everything after an `await`
  /// reads the server through here, and a load or a write that outlived its
  /// notifier must neither touch `ref` (it throws) nor write anything.
  String? _serverIdOrNull() =>
      ref.mounted ? ref.read(ownServerIdProvider) : null;

  /// Stops everything the previous server was downloading and loads the
  /// new one's index.
  void _onServerChange(String? newServerId) {
    // A server id is a UUID minted per configuration, so seeing a purged one
    // come back means it really was re-added.
    if (newServerId != null) _index.unpurge(newServerId);
    _index.reset();
    _snapshots.reset();
    // Whatever was downloading belonged to the old server. It stays in the
    // queue, and goes on when that server is back.
    for (final batch in _batches) {
      _stopBatch(batch);
    }
    _batches.clear();
    _dropQuestions();
    for (final key in _downloading) {
      if (key.serverId != newServerId) _markCanceled(key);
    }
    state = DownloadState(progress: {});
    if (newServerId != null) {
      _loadMetadataCache();
    } else {
      _notifyChange();
    }
  }

  /// The rows of [serverId] were changed by another hand (`MovedItemsFollower`):
  /// they are read again. What is downloading goes on.
  Future<void> rowsChanged(String serverId) async {
    if (_serverIdOrNull() != serverId) return;
    _index.reset();
    _snapshots.reset();
    await _loadMetadataCache();
    _notifyChange();
  }

  // ───────── Album snapshots ──────────────────────────────────────────────
  // Storage lives in [AlbumSnapshotStore]; what stays here is the decision
  // of when a change is worth telling listeners about.

  Future<AlbumSnapshot?> getAlbumSnapshot(String albumId) =>
      _snapshots.get(albumId);

  Future<List<AlbumSnapshot>> getAllAlbumSnapshots() => _snapshots.getAll();

  Future<void> _saveAlbumSnapshot(
    MediaEntity album,
    List<MediaEntity> tracks, {
    bool follows = false,
  }) async {
    await _snapshots.save(album, tracks, follows: follows);
    _notifyChange();
  }

  Future<void> _deleteAlbumSnapshot(String albumId) async {
    if (await _snapshots.delete(albumId)) _notifyChange();
  }

  /// Loads the active server's index (once; concurrent callers share it).
  Future<void> _loadMetadataCache() => _index.load();

  /// The projection changed: the ids the UI asks about follow it.
  void _publishIndex() {
    if (!ref.mounted) return;
    state = state.copyWith(fullyDownloadedIds: _index.ids);
  }

  /// The end of an index load that is still current.
  Future<void> _afterIndexLoad(bool Function() stale) async {
    // So [isAlbumDownloadedSync] can answer when a menu opens.
    try {
      await _snapshots.ensureLoaded();
    } catch (_) {
      // Best effort: the Downloads screen loads them again and reports.
    }
    if (stale()) return;
    _notifyChange();
    await _askAgainForCut();
    if (stale()) return;
    await _restoreQueue(stale);
    if (stale()) return;
    // Partial files a killed or crashed download left in this server's
    // folder (nothing else removes them). Running transfers keep theirs.
    _sweepStaleParts();
  }

  // ─── What is still to do ────────────────────────────────────────────────

  Future<void> _write(Future<void> Function() change) =>
      _queueWrites = _queueWrites.then((_) async {
        if (!ref.mounted) return;
        try {
          await change();
        } catch (e, s) {
          ErrorReporter.reportOnce(
            e,
            s,
            source: 'downloads',
            key: 'queue',
            context: 'saving the downloads still to do',
          );
        }
      });

  /// Completes when the queue on disk says what this service does.
  @visibleForTesting
  Future<void> get queueSaved => _queueWrites;

  /// Takes up what the last session, or the last visit to this server, left
  /// to do.
  Future<void> _restoreQueue(bool Function() stale) async {
    final serverId = _serverIdOrNull();
    if (serverId == null || _index.isPurged(serverId)) return;
    final List<SavedDownload> saved;
    try {
      await _queueWrites;
      saved = await _queue.load(serverId);
    } catch (e, s) {
      if (!stale()) {
        ErrorReporter.report(
          e,
          s,
          source: 'downloads',
          context: 'reading the downloads still to do',
        );
      }
      return;
    }
    if (stale() || _serverIdOrNull() != serverId) return;
    for (final left in saved) {
      if (_batches.any((b) => b.id == left.batchId)) continue;
      final batch =
          _Batch(
              left.batchId,
              serverId,
              left.tracks,
              // One song's name does not stand for several.
              left.batchId == DownloadQueueStore.looseBatch &&
                      left.tracks.length > 1
                  ? null
                  : left.name,
              collection: left.collection,
              // The whole collection, so that it says "4 of 6" and not "1 of 3".
              all: _snapshots.trackIdsOf(left.batchId),
            )
            ..onMobile = left.onMobile
            ..unattended = true;
      _batches.add(batch);
      unawaited(_begin(batch));
    }
    if (saved.isNotEmpty) _publishBatches();
  }

  /// Ends every download of [serverId], or of all, for good, and waits for
  /// the copies running to let go of their files: what is wiped next must not
  /// be followed by a song that was on its way.
  Future<void> stopAll({String? serverId}) async {
    final active = _serverIdOrNull();
    if (active != null && (serverId == null || serverId == active)) {
      cancelAllBatches();
      _dropQuestions();
      [..._downloading, ..._pressed].forEach(_markCanceled);
      // A copy that does not answer must not hold the wipe: it is stopped,
      // and keeps nothing.
      final clock = Stopwatch()..start();
      while (_downloading.any(
            (k) => serverId == null || k.serverId == serverId,
          ) &&
          clock.elapsed < const Duration(seconds: 5)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }
    await _write(() async {
      final servers = serverId != null ? [serverId] : await _queue.servers();
      for (final id in servers) {
        await _queue.clear(id);
      }
    });
  }

  // ─── Room ───────────────────────────────────────────────────────────────

  /// Closes [DownloadState.noRoom], once it was said.
  void closeNoRoom() {
    if (state.noRoom != null) state = state.copyWith(noRoom: () => null);
  }

  /// What [track] should take here, or null when nothing says: the file's own
  /// size when it comes as it is, else its length at the bitrate it comes at.
  int? _expectedBytes(MediaEntity track) {
    final target = _targetBitrate(track);
    if (target == null && track.size != null) return track.size;
    final ticks = track.durationTicks;
    if (ticks == null) return null;
    final bitrate =
        target ??
        track.bitRate ??
        (_lossless.contains(track.codec?.toLowerCase()) ? 1000000 : 256000);
    return (bitrate / 8 * ticks / 1e7).round();
  }

  static const _lossless = {'flac', 'alac', 'wav', 'pcm', 'ape', 'dsd'};

  /// What [tracks] still take: those here already take nothing.
  int _neededBy(Iterable<MediaEntity> tracks) {
    var bytes = 0;
    for (final track in tracks) {
      if (!_index.contains(track.id)) bytes += _expectedBytes(track) ?? 0;
    }
    return bytes;
  }

  /// Whether [tracks] have room on the device beside [others] bytes on their
  /// way. What the app saved by itself makes room for them: with [make] it is
  /// let go, as far as needed. Says it when they have none, unless [quiet].
  Future<bool> _hasRoom(
    Iterable<MediaEntity> tracks, {
    required String? name,
    int others = 0,
    bool make = false,
    bool quiet = false,
  }) async {
    if (tracks.every((t) => _index.contains(t.id))) return true;
    final space = await ref.read(deviceSpaceReaderProvider)();
    if (space == null || !ref.mounted) return true;
    final need = _neededBy(tracks);
    final short = need + others - space.room;
    if (space.room > 0 && short <= 0) return true;
    final spare = await _automaticBytes();
    if (!ref.mounted) return false;
    if (spare > 0 && short <= spare) {
      if (!make) return true;
      final wanted = math.max(1, short);
      if (await _makeRoom(wanted) >= wanted) return true;
      if (!ref.mounted) return false;
    }
    if (!quiet) {
      final open = state.noRoom;
      final free = math.max(0, space.room + spare - others);
      state = state.copyWith(
        noRoom: () => (
          // Several songs asked for at once are said once.
          name: open == null || open.name == name ? name : null,
          neededBytes: open == null || open.name == name
              ? need
              : open.neededBytes + need,
          freeBytes: free,
        ),
      );
    }
    return false;
  }

  // ─── What the app saves by itself ───────────────────────────────────────

  /// The move from the switch and the limit there were before [AutoSaveGb];
  /// false when it could not be made, and then nothing is let go.
  late Future<bool> _moved = _moveOldLimit();

  /// Once: what the app had saved beyond the new choice becomes something the
  /// user asked for, so that an update deletes nothing.
  Future<bool> _moveOldLimit() async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.containsKey(AutoSaveGb.prefKey)) return true;
    final gb = AutoSaveGb.fromOld(prefs);
    try {
      final beyond = <String, List<String>>{};
      for (final song in await _beyond(gb)) {
        (beyond[song.key.serverId] ??= []).add(song.key.itemId);
      }
      for (final MapEntry(key: server, value: ids) in beyond.entries) {
        await _index.markAsked(server, ids);
      }
      // Chosen in the settings meanwhile: that stands.
      if (!prefs.containsKey(AutoSaveGb.prefKey)) {
        await prefs.setInt(AutoSaveGb.prefKey, gb);
      }
      for (final key in const [
        AutoSaveGb.oldSwitchKey,
        AutoSaveGb.oldLimitKey,
        AutoSaveGb.oldCoversKey,
      ]) {
        await prefs.remove(key);
      }
      return true;
    } catch (e, s) {
      if (ref.mounted) {
        ErrorReporter.report(
          e,
          s,
          source: 'downloads',
          context: 'moving the old limit of the downloads',
        );
      }
      return false;
    }
  }

  static const int _gb = 1024 * 1024 * 1024;

  /// The songs the app saved, the least recently played first: a download's
  /// date moves to now each time it plays (`recordPlay`). Not those of a server
  /// whose songs are all out of reach.
  Future<List<_AutoSaved>> _autoSaved() async {
    final root = (await ServerStoragePaths.persistentRoot()).path;
    final out = <_AutoSaved>[];
    for (final server in await _index.servers()) {
      final songs = await _index.automaticOf(server);
      if (songs.isEmpty) continue;
      final paths = [
        for (final s in songs)
          ServerStoragePaths.songPathUnder(root, server, s.itemId, s.ext),
      ];
      final files = await readPlayed(paths);
      if (files.every((f) => f == null)) continue;
      for (final (i, song) in songs.indexed) {
        final file = files[i];
        if (file == null) continue;
        out.add((
          key: (serverId: server, itemId: song.itemId),
          path: paths[i],
          size: file.size,
          played: file.played,
        ));
      }
    }
    return out..sort((a, b) => a.played.compareTo(b.played));
  }

  /// Those that must go for the rest to be within [gb]. [spared] stay, and
  /// count.
  Future<List<_AutoSaved>> _beyond(
    int gb, {
    Set<DownloadKey> spared = const {},
  }) async {
    var total = 0;
    for (final server in await _index.servers()) {
      total += (await _index.usageOf(server, automatic: true)).bytes;
    }
    // The index says it: the files are looked at only when some must go.
    if (total <= gb * _gb && total > 0) return const [];
    final songs = await _autoSaved();
    total = songs.fold(0, (sum, s) => sum + s.size);
    final out = <_AutoSaved>[];
    for (final song in songs) {
      if (total <= gb * _gb) break;
      if (spared.contains(song.key)) continue;
      out.add(song);
      total -= song.size;
    }
    return out;
  }

  /// The songs in any queue, those kept on disk for a server's next time
  /// included.
  Future<Set<DownloadKey>> _inUse() async {
    final songs = ref.read(songsInUseProvider);
    return {...await songs.savedOf(await _index.servers()), ...songs.live};
  }

  /// The bytes a choice of [gb] would delete now.
  Future<int> autoSaveOver(int gb) async {
    await _moved;
    final beyond = await _beyond(gb, spared: await _inUse());
    return beyond.fold<int>(0, (sum, s) => sum + s.size);
  }

  /// The bytes the app saved that could go.
  Future<int> _automaticBytes() async {
    if (!await _moved) return 0;
    var any = false;
    for (final server in await _index.servers()) {
      any |= (await _index.usageOf(server, automatic: true)).count > 0;
    }
    return any ? autoSaveOver(0) : 0;
  }

  /// One at a time: two would count the same songs.
  Future<void> _lettingGo = Future<void>.value();

  Future<T> _oneAtATime<T>(Future<T> Function() work) {
    final done = _lettingGo.then((_) => work());
    _lettingGo = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// Brings what the app saved by itself within [AutoSaveGb], the least
  /// recently played first. Nothing that plays or is in a queue goes, nor what
  /// was asked for.
  Future<void> enforceAutoSave() => _oneAtATime(() async {
    try {
      if (!await _moved || !ref.mounted) return;
      final inUse = await _inUse();
      if (!ref.mounted) return;
      final gb = ref.read(autoSaveGbProvider);
      await _letAllGo(await _beyond(gb, spared: inUse), inUse);
    } catch (e, s) {
      if (!ref.mounted) return;
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'keeping what was saved by itself within its limit',
      );
    }
  });

  /// Lets go of what the app saved until [bytes] are free. Answers with those
  /// freed.
  Future<int> _makeRoom(int bytes) => _oneAtATime(() async {
    final inUse = await _inUse();
    final songs = await _beyond(0, spared: inUse);
    return _letAllGo(songs, inUse, enough: bytes);
  });

  Future<int> _letAllGo(
    List<_AutoSaved> songs,
    Set<DownloadKey> inUse, {
    int? enough,
  }) async {
    var freed = 0;
    for (final song in songs) {
      if (!ref.mounted || (enough != null && freed >= enough)) break;
      if (inUse.contains(song.key)) continue;
      freed += await _letGo(song);
    }
    if (freed > 0 && ref.mounted) {
      await _reapEmptySnapshots();
      _notifyChange();
    }
    return freed;
  }

  /// Deletes [song] if, looking again, the app still may. Answers with the
  /// bytes freed.
  Future<int> _letGo(_AutoSaved song) async {
    final key = song.key;
    bool taken() =>
        _downloading.contains(key) ||
        _pressed.contains(key) ||
        _index.isPurged(key.serverId) ||
        ref.read(songsInUseProvider).holds(key) ||
        _batches.any(
          (b) =>
              b.serverId == key.serverId &&
              (b.current == key.itemId ||
                  b.pending.any((t) => t.id == key.itemId)),
        );
    if (taken() || _ending.containsKey(key)) return 0;
    final ending = _ending[key] = Completer<bool>();
    try {
      final row = await _index.rowOf(key.serverId, key.itemId);
      if (row == null || !row.automatic || !ref.mounted || taken()) return 0;
      await File(song.path).delete();
      await _index.removeRow(key.serverId, key.itemId);
      await _covers.deleteIfOrphaned(key.serverId, row.coverKey);
      return song.size;
    } catch (e, s) {
      // Held by the system: the row stays with its file.
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'downloads',
        key: 'letting-go',
        context: 'deleting a song saved by itself',
      );
      return 0;
    } finally {
      _ending.remove(key);
      ending.complete(false);
    }
  }

  // ─── The index and the disk ─────────────────────────────────────────────

  /// What the downloads take, server by server, as the index has it.
  Future<List<DownloadUsage>> usage() async => [
    for (final server in await _index.servers())
      (
        serverId: server,
        asked: await _index.usageOf(server, automatic: false),
        automatic: await _index.usageOf(server, automatic: true),
      ),
  ];

  /// Compares the folders of [serverIds] with the index and mends what differs
  /// ([DownloadIndex.reconcile]): once after launch, and when the Storage page
  /// is read again.
  Future<void> reconcile(Iterable<String> serverIds) async {
    if (!await _moved) return;
    var changed = false;
    for (final server in serverIds) {
      if (!ref.mounted) return;
      try {
        changed |= await _index.reconcile(
          server,
          busy: (id) {
            final key = (serverId: server, itemId: id);
            return _downloading.contains(key) || _ending.containsKey(key);
          },
          inUse: _transfer.isActivePart,
        );
      } catch (e, s) {
        if (!ref.mounted) return;
        ErrorReporter.report(
          e,
          s,
          source: 'downloads',
          context: 'comparing the downloads with the index',
        );
      }
    }
    if (changed && ref.mounted) _notifyChange();
  }

  /// Songs the last session left cut short go back in the queue.
  Future<void> _askAgainForCut() async {
    final cut = _index.takeCut();
    final serverId = _serverIdOrNull();
    if (cut.isEmpty || serverId == null) return;
    await _write(
      () => _queue.save(
        serverId,
        DownloadQueueStore.looseBatch,
        cut,
        name: cut.length == 1 ? cut.first.name : null,
      ),
    );
  }

  // ─── Mobile data ────────────────────────────────────────────────────────

  /// What is asked for on mobile data goes on without a question up to this.
  @visibleForTesting
  static const int mobileFree = 100 * 1024 * 1024;

  /// The question open, whose answer is that of all who came while it was.
  Completer<bool>? _mobileQuestion;

  /// The single songs were let use mobile data, for as long as some are on
  /// their way: they come one by one, and are one question.
  bool _singlesOnMobile = false;

  /// The user's answer to [DownloadState.askMobile]: [now], or when there is
  /// Wi-Fi.
  void answerMobile({required bool now}) {
    final question = _mobileQuestion;
    _mobileQuestion = null;
    if (state.askMobile != null) state = state.copyWith(askMobile: () => null);
    if (question != null && !question.isCompleted) question.complete(now);
  }

  /// Whether [bytes] may come on mobile data now, asking the user when they
  /// are many. With [all], [bytes] has in it those of who came before.
  Future<bool> _mayUseMobile(
    int bytes, {
    required String? name,
    bool all = false,
  }) {
    if (bytes <= mobileFree) return Future.value(true);
    final open = state.askMobile;
    final question = _mobileQuestion ??= Completer<bool>();
    state = state.copyWith(
      askMobile: () => (
        name: open == null || open.name == name ? name : null,
        bytes: open == null
            ? bytes
            : all
            ? math.max(open.bytes, bytes)
            : open.bytes + bytes,
      ),
    );
    return question.future;
  }

  /// Closes what nobody can answer any more.
  void _dropQuestions() {
    answerMobile(now: false);
    closeNoRoom();
  }

  // ─── Waiting ────────────────────────────────────────────────────────────

  /// How many times the system put the app to sleep: a copy that broke off
  /// across one says nothing of its song.
  int _sleeps = 0;
  bool _asleep = false;
  bool _outOfSight = false;
  bool _heldBySystem = false;

  void _settleSleep() {
    final asleep = _outOfSight && !_heldBySystem;
    if (asleep && !_asleep) _sleeps++;
    _asleep = asleep;
  }

  /// Whether the system keeps the app going out of sight for its downloads
  /// (`BackgroundDownloads`): it does not sleep then.
  void heldBySystem({required bool held}) {
    if (held == _heldBySystem) return;
    _heldBySystem = held;
    _settleSleep();
    if (held) _wakeUp();
  }

  /// What the user asked for and is still to come: neither what the app saves
  /// by itself nor what a playlist kept up to date fetches, and not what waits
  /// for an answer.
  AskedDownloads askedDownloads() {
    final ids = <String>{};
    var bytes = 0;
    var mobile = false;
    String? name;
    final quiet = <String?>{};
    for (final batch in _batches) {
      if (batch.canceled || !batch.ready.isCompleted) continue;
      if (_goesOnQuietly(batch)) {
        quiet.add(batch.current);
        continue;
      }
      if (batch.pending.isEmpty) continue;
      if (ids.isEmpty) name = batch.name;
      mobile |= batch.onMobile;
      for (final track in batch.pending) {
        if (ids.add(track.id)) bytes += _expectedBytes(track) ?? 0;
      }
    }
    for (final key in _downloading) {
      if (_unasked.contains(key) ||
          _canceled.contains(key) ||
          !_isActive(key) ||
          quiet.contains(key.itemId)) {
        continue;
      }
      if (ids.add(key.itemId)) bytes += _expected[key] ?? 0;
    }
    return (ids: ids, bytes: bytes, mobile: mobile, name: name);
  }

  /// "Stop" where the system shows them: what [askedDownloads] says, songs by
  /// themselves included.
  void stopAsked() {
    final ids = askedDownloads().ids;
    final inBatches = {for (final b in _batches) ...b.trackIds};
    for (final id in ids.difference(inBatches)) {
      cancelDownload(id);
    }
    for (final batch in List.of(_batches)) {
      if (!_goesOnQuietly(batch)) cancelBatch(batch.id);
    }
  }

  /// Waits for something to change: the network, the server, the room, the app
  /// coming back, a press on Download, or the time for the next try.
  Future<void> _pause(DownloadWait reason, int round) async {
    final wake = _wake = Completer<void>();
    state = state.copyWith(waiting: () => reason);
    final timer = Timer(waits[round.clamp(0, waits.length - 1)], _wakeUp);
    final connections = ref
        .read(deviceNetworkProvider)
        .connections
        .listen(
          (_) => _wakeUp(),
          onError: (Object e, StackTrace s) => ErrorReporter.reportOnce(
            e,
            s,
            source: 'network',
            key: 'connections',
            context: 'waiting for a connection',
          ),
        );
    try {
      await wake.future;
    } finally {
      timer.cancel();
      // Cancelled while it still asks, it ends with the answer's error.
      connections.cancel().ignore();
      _wake = null;
      if (ref.mounted) state = state.copyWith(waiting: () => null);
    }
  }

  /// Sweeps the active server's partial downloads, keeping those of the
  /// running transfers; [staleSweep] completes with it.
  void _sweepStaleParts() {
    final serverId = _serverIdOrNull();
    if (serverId != null) {
      _partsSweep = ServerStoragePaths.songsDir(serverId).then(
        (dir) => removeStaleDownloadParts(dir, inUse: _transfer.isActivePart),
        onError: (Object _) => 0,
      );
    }
  }

  /// The sweep an index load runs, run again now.
  @visibleForTesting
  Future<int>? sweepStaleParts() {
    _sweepStaleParts();
    return _partsSweep;
  }

  /// Completes when the active server's index has loaded (the load `build`
  /// starts without awaiting).
  @visibleForTesting
  Future<void> get loaded => _loadMetadataCache();

  /// Publishes progress in whole-percent steps. The HTTP stream calls this
  /// once per chunk — hundreds of times for one FLAC — and every call is a
  /// new state for every widget watching download progress.
  void _setProgress(DownloadKey key, double progress) {
    if (!_isActive(key)) return;
    if (_canceled.contains(key) && progress >= 0) return;
    final itemId = key.itemId;
    final previous = state.progress[itemId];
    if (previous != null &&
        previous >= 0 &&
        progress >= 0 &&
        progress < 1 &&
        progress - previous < 0.01) {
      return;
    }
    final newProgress = Map<String, double>.from(state.progress);
    newProgress[itemId] = progress;
    state = state.copyWith(progress: newProgress);
  }

  void _removeProgress(DownloadKey key) {
    if (!_isActive(key) || !state.progress.containsKey(key.itemId)) return;
    state = state.copyWith(
      progress: Map<String, double>.from(state.progress)..remove(key.itemId),
    );
  }

  /// Staged failure message, published on the next [_notifyChange].
  DownloadFailure? _lastError;

  void _notifyChange() {
    if (!ref.mounted) return;
    final err = _lastError;
    _lastError = null;
    state = state.copyWith(
      // Never the same twice, also within one millisecond.
      lastChange: math.max(
        state.lastChange + 1,
        DateTime.now().millisecondsSinceEpoch,
      ),
      leftOut: _snapshots.leftOut,
      lastError: err,
    );
  }

  /// Clears the surfaced error. Call after showing it, or the same failure
  /// re-triggers on every subsequent state change.
  void clearLastError() {
    if (state.lastError == null) return;
    state = state.copyWith(clearLastError: true);
  }

  /// Stops the album / playlist download [batchId] — only that one: the
  /// track it is on is aborted, its queued tracks are dropped, and a batch
  /// behind it starts. With no id, stops the one running now.
  void cancelBatch([String? batchId]) {
    final batch = batchId == null
        ? _batches.firstOrNull
        : _batches.where((b) => b.id == batchId).firstOrNull;
    if (batch == null) return;
    _stopBatch(batch);
    _batches.remove(batch);
    unawaited(_write(() => _queue.removeBatch(batch.serverId, batch.id)));
    _publishBatches(dropProgressOf: batch);
    _notifyChange();
  }

  void _stopBatch(_Batch batch) {
    batch.canceled = true;
    // The track it is on, or about to be: one downloading by itself stops with
    // its album.
    final key = batch.keyOf(
      batch.current ?? batch.pending.firstOrNull?.id ?? '',
    );
    if (batch.current != null || _downloading.contains(key)) _markCanceled(key);
    if (!batch.ready.isCompleted) batch.ready.complete();
    if (!batch.done.isCompleted) batch.done.complete();
    if (_batches.firstOrNull == batch) _wakeUp();
  }

  /// Mirrors [_batches] into the state, removing the progress entries of
  /// [dropProgressOf] — and of nothing else: another batch's placeholders
  /// and a single download's progress stay where they are.
  void _publishBatches({_Batch? dropProgressOf}) {
    var progress = state.progress;
    if (dropProgressOf != null) {
      progress = Map<String, double>.from(progress)
        ..removeWhere(
          (id, _) =>
              dropProgressOf.trackIds.contains(id) &&
              // A single download of it is still running.
              !_downloading.contains(dropProgressOf.keyOf(id)),
        );
    }
    state = state.copyWith(
      batches: {for (final b in _batches) b.id: b.trackIds},
      batchNames: {
        for (final b in _batches)
          if (b.name != null) b.id: b.name!,
      },
      progress: progress,
    );
  }

  /// "Stop all" on the Downloads page: every running and queued batch.
  void cancelAllBatches() {
    if (_batches.isEmpty) return;
    final stopped = List<_Batch>.from(_batches);
    for (final batch in stopped) {
      _stopBatch(batch);
      unawaited(_write(() => _queue.removeBatch(batch.serverId, batch.id)));
    }
    _batches.clear();
    final progress = Map<String, double>.from(state.progress);
    for (final batch in stopped) {
      progress.removeWhere(
        (id, _) =>
            batch.trackIds.contains(id) &&
            !_downloading.contains(batch.keyOf(id)),
      );
    }
    state = state.copyWith(
      batches: const {},
      batchNames: const {},
      progress: progress,
    );
    _notifyChange();
  }

  void cancelDownload(String itemId) {
    final serverId = _serverIdOrNull();
    if (serverId == null) return;
    final key = (serverId: serverId, itemId: itemId);
    // Running, or about to: stopped where it is. Waiting: taken out.
    if (_downloading.contains(key) ||
        _pressed.contains(key) ||
        _batches.any((b) => b.current == itemId)) {
      _markCanceled(key);
    }
    for (final batch in _batches) {
      if (batch.current == itemId) continue;
      batch.pending.removeWhere((t) => t.id == itemId);
      if (batch.pending.isEmpty && batch == _batches.first) _wakeUp();
    }
    unawaited(_write(() => _queue.removeTrack(serverId, itemId)));
    _removeProgress(key);
    _notifyChange();
  }

  /// Downloads an album's, a playlist's, a mix's or an artist's tracks.
  /// Batches run one after the other: a second one started while one is
  /// downloading waits for it, with its tracks shown at 0 %. Starting the
  /// same batch again while it runs or waits does nothing — a double tap on
  /// Download is not two downloads. Completes when this batch has finished
  /// or was stopped.
  ///
  /// [album] is the collection the tracks came from, whatever its kind,
  /// and decides what the Downloads page lists:
  ///  * an album is snapshotted as an album;
  ///  * a playlist or a mix (anything else but an artist or a genre) is
  ///    snapshotted as a playlist, or nothing on the Downloads page would
  ///    lead to its tracks as a list;
  ///  * an artist or a genre is not: its tracks show up under their albums
  ///    and under Songs.
  /// [name] names the batch while it runs when there is no [album].
  Future<void> downloadAlbum(
    String batchId,
    List<MediaEntity> tracks, {
    MediaEntity? album,
    String? name,
  }) async {
    final existing = _batches.where((b) => b.id == batchId).firstOrNull;
    if (existing != null) {
      // Pressed again while it waits: now, on whatever connection there is.
      existing.unattended = false;
      _wakeUp();
      return existing.done.future;
    }

    final batch = _Batch(
      batchId,
      _requireServerId(),
      tracks,
      album?.name ?? name,
      collection: album,
    );
    _batches.add(batch);

    // Initialize all tracks in the progress map to avoid blinking
    _showWaiting(batch);
    _publishBatches();
    unawaited(_begin(batch));
    return batch.done.future;
  }

  void _showWaiting(_Batch batch) {
    final progress = Map<String, double>.from(state.progress);
    for (final track in batch.pending) {
      // One that is here already stays playable while the others wait.
      if (_index.contains(track.id)) continue;
      progress.putIfAbsent(track.id, () => 0.0);
    }
    state = state.copyWith(progress: progress);
  }

  /// Everything before the first track of [batch]: that there is room for it,
  /// its place in the queue on disk, its snapshot.
  Future<void> _begin(_Batch batch) async {
    if (batch.unattended) {
      _showWaiting(batch);
    } else {
      await _persist(batch);
      if (batch.canceled) return;
      await _settleMobile(
        batch,
        () => _mayUseMobile(_neededBy(batch.pending), name: batch.name),
      );
      if (batch.canceled || !ref.mounted) return;
    }
    // One that goes on by itself waits for room track by track.
    final room =
        batch.unattended ||
        await _hasRoom(
          batch.pending,
          name: batch.name,
          others: _onTheirWay(but: batch),
        );
    if (batch.canceled || !ref.mounted) return;
    if (!room) return cancelBatch(batch.id);

    // Freeze the collection's full track list up-front. The Downloads
    // page reads this snapshot offline to show every track — downloaded
    // ones as interactive, non-downloaded ones as greyed-out placeholders.
    // Saved before the downloads start so a mid-batch cancel still leaves
    // the snapshot available.
    final snapshot = snapshotEntityFor(batch.collection);
    if (snapshot != null &&
        (!batch.unattended || _snapshots.trackIdsOf(batch.id) == null)) {
      try {
        await _saveAlbumSnapshot(
          snapshot,
          batch.tracks,
          // One kept from before stays as it was chosen.
          follows: isKeepable(snapshot),
        );
      } catch (e, s) {
        ErrorReporter.report(
          e,
          s,
          source: 'downloads',
          context: 'saving the snapshot of ${batch.id}',
        );
      }
    }
    if (!batch.ready.isCompleted) batch.ready.complete();
    unawaited(_runBatches());
  }

  /// Puts [batch] in the queue on disk, at once: what stops it later comes
  /// after it there too. Kept there as one that waits for Wi-Fi, until
  /// [_settleMobile] knows better. Completes when it is known whether it was
  /// asked for on mobile data.
  Future<void> _persist(_Batch batch) async {
    final tracks = List.of(batch.pending);
    unawaited(_write(() => _save(batch, tracks)));
    batch.onMobile = await ref.read(deviceNetworkProvider).onMobileData();
  }

  /// Whether [batch] goes on now. One asked for on mobile data needs [may],
  /// and otherwise waits for Wi-Fi, which starts it by itself, after a launch
  /// too.
  Future<bool> _settleMobile(_Batch batch, Future<bool> Function() may) async {
    if (!batch.onMobile) return true;
    if (await may()) {
      if (!batch.canceled) {
        final tracks = List.of(batch.pending);
        unawaited(_write(() => _save(batch, tracks)));
      }
      return true;
    }
    batch
      ..onMobile = false
      ..unattended = true;
    return false;
  }

  Future<void> _save(_Batch batch, List<MediaEntity> tracks) => _queue.save(
    batch.serverId,
    batch.id,
    tracks,
    name: batch.name,
    collection: batch.collection,
    onMobile: batch.onMobile,
  );

  /// The bytes the other downloads should still take.
  int _onTheirWay({_Batch? but, DownloadKey? except}) {
    var bytes = 0;
    for (final batch in _batches) {
      if (batch == but || !batch.ready.isCompleted) continue;
      for (final track in batch.pending) {
        bytes += _expectedBytes(track) ?? 0;
      }
    }
    for (final MapEntry(:key, :value) in _expected.entries) {
      if (key != except) bytes += value;
    }
    return bytes;
  }

  /// The entity a batch's snapshot is saved under, or null for none (see
  /// [downloadAlbum]). A mix's header entity is an album-shaped stand-in
  /// with a `for_you_` id; it is kept as a playlist, which is what it is to
  /// the person who downloaded it.
  @visibleForTesting
  static MediaEntity? snapshotEntityFor(MediaEntity? collection) {
    if (collection == null) return null;
    final isMix = collection.id.startsWith(mixSnapshotPrefix);
    return switch (collection.type) {
      MediaItemType.artist || MediaItemType.genre => null,
      MediaItemType.album when !isMix => collection,
      _ => collection.copyWith(type: MediaItemType.playlist),
    };
  }

  /// The id prefix of a For You mix's header entity (`mix_page.dart`).
  static const String mixSnapshotPrefix = 'for_you_';

  /// Every downloaded track on this server, from the index — singles from
  /// a track's menu, an artist's or a playlist's tracks, auto-downloads —
  /// whatever snapshot they are or aren't part of. Sorted by title.
  List<MediaEntity> downloadedTracksSync() {
    if (!_index.isLoaded) return const [];
    // An entry whose JSON no longer parses is skipped; the Settings page
    // lists it by file.
    final out = [for (final e in _index.entries) ?e.track];
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  /// Drains [_batches], one batch and one track at a time. Only ever one
  /// runner: a batch added while it runs is picked up by the same loop.
  Future<void> _runBatches() async {
    if (_runningBatches) return;
    _runningBatches = true;
    try {
      while (_batches.isNotEmpty && ref.mounted) {
        final batch = _batches.first;
        await batch.ready.future;
        final letsOthersBy = await _runBatch(batch);
        if (!ref.mounted) return;
        if (letsOthersBy) {
          if (_batches.remove(batch)) _batches.add(batch);
          _publishBatches();
          continue;
        }
        // A stopped batch has already been taken out and published.
        if (_batches.remove(batch)) {
          _publishBatches(dropProgressOf: batch);
        }
        if (!batch.done.isCompleted) batch.done.complete();
      }
    } finally {
      _runningBatches = false;
    }
  }

  /// The tracks of [batch], one at a time. One that does not come is asked for
  /// again after the others; a server out of reach, or a full device, holds
  /// the whole batch until that changes. True when it is not finished, and the
  /// others go first.
  Future<bool> _runBatch(_Batch batch) async {
    bool gone() =>
        batch.canceled || !ref.mounted || _serverIdOrNull() != batch.serverId;
    final tries = batch.tries;
    final failures = batch.failures;
    // Failed one after the other, and waits one after the other, since
    // something last came.
    var inRow = 0;
    var rounds = 0;
    var roomRounds = 0;
    var asleepRounds = 0;

    void settle(MediaEntity track) {
      batch.pending.remove(track);
      unawaited(
        _write(() => _queue.remove(batch.serverId, batch.id, track.id)),
      );
    }

    void giveUp(MediaEntity track, DownloadProblem problem, String detail) {
      failures.add((track, problem, detail));
      if (_snapshots.follows(batch.id)) {
        // In the queue on disk until it is out of the playlist's list, below.
        batch.pending.remove(track);
      } else {
        settle(track);
      }
      _removeProgress(batch.keyOf(track.id));
    }

    while (batch.pending.isNotEmpty && !gone()) {
      if (batch.unattended &&
          !batch.onMobile &&
          await ref.read(deviceNetworkProvider).onMobileData()) {
        if (gone()) break;
        if (batch.unattended) {
          // Those that may use mobile data do not wait behind it.
          if (_batches.any(
            (b) => b != batch && (b.onMobile || !b.unattended),
          )) {
            return true;
          }
          await _pause(DownloadWait.wifi, waits.length);
          continue;
        }
      }
      if (gone()) break;
      // The last one was taken out meanwhile.
      if (batch.pending.isEmpty) break;
      // One that is arriving on its own account is seen to after the others.
      final track = batch.pending.firstWhere(
        (t) => !_downloading.contains(batch.keyOf(t.id)),
        orElse: () => batch.pending.first,
      );
      final key = batch.keyOf(track.id);
      batch.current = track.id;
      // Before each one, and nothing is written without it: a disk that is
      // full again would only be filled again.
      final quiet = _goesOnQuietly(batch);
      final room = await _hasRoom(
        [track],
        name: batch.name,
        make: true,
        quiet: quiet || batch.toldFull,
      );
      if (gone()) break;
      if (!room) {
        batch.current = null;
        if (quiet) {
          _giveUpRoom(batch);
          break;
        }
        batch
          ..toldFull = true
          ..unattended = true;
        await _pause(DownloadWait.room, roomRounds++);
        continue;
      }
      roomRounds = 0;
      final (sleeps, asleep) = (_sleeps, _asleep);
      var (:problem, :detail, :broken) = await _attempt(
        key,
        track,
        forPlaylist: _isPlaylist(batch.id),
      );
      batch.current = null;
      // A stop that landed as the track's download ended was consumed by
      // nothing. (A single download of the track still running consumes
      // its own.)
      if (batch.canceled && !_downloading.contains(key)) _canceled.remove(key);
      if (gone()) break;

      if (problem == null) {
        settle(track);
        inRow = rounds = asleepRounds = batch.away = 0;
        continue;
      }
      // From here on nobody is watching: not on mobile data by itself.
      batch.unattended = true;
      _setProgress(key, 0);
      if (broken && (asleep || sleeps != _sleeps)) {
        // The system stopped the app and closed its connections: it counts as
        // no try, and the song starts again when the app is back.
        if (asleep) {
          batch.pending
            ..remove(track)
            ..add(track);
        }
        if (_asleep) await _pause(DownloadWait.network, asleepRounds++);
        continue;
      }
      if (problem == DownloadProblem.away) {
        // Out of reach for this track, while others came since it last failed:
        // it is the track.
        final before = batch.unreached[track.id];
        batch.unreached[track.id] = _landed;
        if (before != null && _landed > before) batch.suspects.add(track.id);
        if (batch.suspects.contains(track.id)) problem = DownloadProblem.busy;
      }
      if (problem == DownloadProblem.away) {
        final passes = ++batch.away % _awayRounds == 0;
        if (passes) {
          batch.pending
            ..remove(track)
            ..add(track);
        }
        await _pause(DownloadWait.network, batch.away - 1);
        if (passes && _batches.length > 1 && !gone()) return true;
      } else if (problem == DownloadProblem.diskFull) {
        if (!batch.toldFull) {
          batch.toldFull = true;
          _tell(problem, track.name, 1, detail);
        }
        // The system said it, whatever the free space says: a long wait, or it
        // would be written full again and again.
        await _pause(DownloadWait.room, waits.length);
      } else if (problem.worthRetrying) {
        final tried = tries[track.id] = (tries[track.id] ?? 0) + 1;
        if (tried >= _tries) {
          giveUp(track, problem, detail);
          continue;
        }
        batch.pending
          ..remove(track)
          ..add(track);
        if (++inRow < 3 && inRow < batch.pending.length) continue;
        inRow = 0;
        if (++rounds >= _tries) {
          for (final left in List.of(batch.pending)) {
            giveUp(left, problem, detail);
          }
          break;
        }
        await _pause(DownloadWait.server, rounds - 1);
      } else {
        giveUp(track, problem, detail);
      }
    }
    if (failures.isEmpty || gone()) return false;
    if (_snapshots.follows(batch.id)) {
      await _leaveOut(batch.id, {
        for (final (track, _, _) in failures)
          if (!_index.contains(track.id)) track.id,
      });
      for (final (track, _, _) in failures) {
        settle(track);
      }
      // Nobody asked for it now, and the next look asks again.
      if (batch.following || gone()) return false;
    }
    _givenUp = (batch, [for (final (track, _, _) in failures) track]);
    final (track, problem, detail) = failures.first;
    _tell(problem, track.name, failures.length, detail);
    return false;
  }

  /// What the last [DownloadState.lastError] was about, for *Try again*.
  (_Batch, List<MediaEntity>)? _givenUp;

  /// Asks again for what the last failure told of.
  void retryFailed() {
    final last = _givenUp;
    _givenUp = null;
    if (last == null || _serverIdOrNull() != last.$1.serverId) return;
    final (batch, tracks) = last;
    if (batch.id == DownloadQueueStore.looseBatch) {
      for (final track in tracks) {
        unawaited(downloadTrack(track));
      }
      return;
    }
    final again = _Batch(
      batch.id,
      batch.serverId,
      tracks,
      batch.name,
      all: batch.trackIds,
    );
    if (_batches.any((b) => b.id == batch.id)) {
      // Its collection was asked for again meanwhile.
      return;
    }
    if (_snapshots.follows(batch.id)) {
      // Back in the list it was left out of.
      for (final track in tracks) {
        unawaited(_snapshots.appendTrack(batch.id, track));
      }
    }
    _batches.add(again);
    _showWaiting(again);
    _publishBatches();
    unawaited(_begin(again));
  }

  void _tell(DownloadProblem problem, String name, int count, String detail) {
    _lastError = DownloadFailure(
      problem: problem,
      name: name,
      count: count,
      detail: detail,
    );
    _notifyChange();
  }

  // ─── Playlists kept up to date ──────────────────────────────────────────

  /// Whether the download of [collection] can follow it: a playlist of the
  /// library, the favourite songs too, but not a mix, which is another each
  /// day.
  static bool isKeepable(MediaEntity collection) =>
      collection.type == MediaItemType.playlist &&
      !collection.id.startsWith(mixSnapshotPrefix);

  bool _isPlaylist(String batchId) =>
      !batchId.startsWith(mixSnapshotPrefix) &&
      _snapshots.playlistIds.contains(batchId);

  /// Whether [batch] is the download of a playlist kept up to date, going on
  /// by itself: it takes the room there is, and says nothing.
  bool _goesOnQuietly(_Batch batch) =>
      batch.unattended && _snapshots.follows(batch.id);

  /// Whether playlist [id], downloaded, follows its changes; null when it is
  /// not one that can.
  bool? followsSync(String id) =>
      _isPlaylist(id) ? _snapshots.follows(id) : null;

  Future<void> setFollows(String id, {required bool follows}) async {
    await _snapshots.ensureLoaded();
    await _snapshots.setFollows(id, follows: follows);
    _notifyChange();
  }

  /// The playlists on this device that follow their changes.
  Future<List<String>> followedPlaylists() async {
    await _index.load();
    await _snapshots.ensureLoaded();
    return [
      for (final id in _snapshots.playlistIds)
        if (_snapshots.follows(id) &&
            _snapshots.trackIdsOf(id)!.any(_index.contains))
          id,
    ];
  }

  /// [batch], a followed playlist's, stops for want of room. What it could not
  /// take is left out of it, so that it is new again the next time.
  void _giveUpRoom(_Batch batch) {
    final left = {
      for (final t in batch.pending)
        if (!_index.contains(t.id)) t.id,
    };
    cancelBatch(batch.id);
    unawaited(_leaveOut(batch.id, left, noRoom: true));
  }

  /// Takes [tracks] out of what playlist [id] holds here: the next look finds
  /// them new, where one it holds and that is not here was removed by the user.
  Future<void> _leaveOut(
    String id,
    Set<String> tracks, {
    bool noRoom = false,
  }) async {
    try {
      final saved = await _snapshots.get(id);
      if (saved == null) return;
      await _saveAlbumSnapshot(saved.album, [
        for (final t in saved.tracks)
          if (!tracks.contains(t.id)) t,
      ]);
      if (!noRoom) return;
      await _setLeftOut(id, (_snapshots.leftOut[id] ?? 0) + tracks.length);
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'leaving out of $id what did not come',
      );
    }
  }

  Future<void> _setLeftOut(String id, int count) async {
    if ((_snapshots.leftOut[id] ?? 0) == count) return;
    await _snapshots.setLeftOut(id, count);
    _notifyChange();
  }

  /// Brings the download of playlist [id] to [now], its songs on the server:
  /// those added are downloaded, as far as the device has room, and those taken
  /// out are let go, unless something else asked for them.
  ///
  /// A song it held already and that is not here was removed or stopped by the
  /// user, and stays away. An empty [now] changes nothing: nothing tells an
  /// emptied playlist from an answer gone wrong.
  Future<void> followPlaylist(String id, List<MediaEntity> now) async {
    final serverId = _serverIdOrNull();
    if (serverId == null || now.isEmpty) return;
    bool gone() => _serverIdOrNull() != serverId || !_snapshots.follows(id);
    // On its way still: the next look finds the same changes.
    bool busy() => _batches.any((b) => b.id == id);
    if (gone() || busy()) return;
    final saved = await _snapshots.get(id);
    final space = await ref.read(deviceSpaceReaderProvider)();
    var room = space == null
        ? null
        : space.room + await _automaticBytes() - _onTheirWay();
    if (saved == null || gone() || busy()) return;

    final before = {for (final t in saved.tracks) t.id};
    final added = <MediaEntity>[];
    final noRoom = <String>{};
    for (final track in now) {
      if (!before.add(track.id)) continue;
      if (room != null && !_index.contains(track.id)) {
        final need = _expectedBytes(track) ?? 0;
        if (room <= 0 || need > room) {
          noRoom.add(track.id);
          continue;
        }
        room -= need;
      }
      added.add(track);
    }

    final held = {for (final t in now) t.id};
    final stuck = <MediaEntity>[];
    var letGo = false;
    for (final track in saved.tracks) {
      if (held.contains(track.id) || !_onlyFor(id, track.id)) continue;
      if (ref.read(songsInUseProvider).holds((
        serverId: serverId,
        itemId: track.id,
      ))) {
        // It plays, or is about to: the next time.
        stuck.add(track);
        continue;
      }
      try {
        await deleteTrackForServer(serverId, track.id);
        letGo = true;
      } on FileSystemException {
        // Open in the player, on a system that locks it: the next time.
        stuck.add(track);
      }
      if (gone() || busy()) return;
    }

    final list = [
      for (final t in now)
        if (!noRoom.contains(t.id)) t,
      ...stuck,
    ];
    if (!listEquals(
      [for (final t in list) t.id],
      [for (final t in saved.tracks) t.id],
    )) {
      await _saveAlbumSnapshot(saved.album, list);
      if (gone() || busy()) return;
    }
    await _setLeftOut(id, noRoom.length);
    if (gone() || busy()) return;
    if (letGo) await _reapEmptySnapshots(but: id);
    if (added.isEmpty || gone() || busy()) return;
    final batch = _Batch(
      id,
      serverId,
      added,
      saved.album.name,
      collection: saved.album,
      all: [for (final t in list) t.id],
    );
    batch.unattended = batch.following = true;
    _batches.add(batch);
    unawaited(_write(() => _save(batch, added)));
    _publishBatches();
    unawaited(_begin(batch));
  }

  /// Whether playlist [id] alone is why [trackId] is here.
  bool _onlyFor(String id, String trackId) =>
      (_index[trackId]?.forPlaylist ?? false) &&
      !_downloading.contains((serverId: _requireServerId(), itemId: trackId)) &&
      !_batches.any((b) => b.pending.any((t) => t.id == trackId)) &&
      !_snapshots.playlistIds.any(
        (other) =>
            other != id && _snapshots.trackIdsOf(other)!.contains(trackId),
      );

  /// What goes if the downloads [trackIds] of collection [id] are taken off
  /// this device. A song another download has stays, unless [id] was never
  /// downloaded itself: then the others are why its songs are here, and they
  /// lose them.
  Future<DownloadRemoval> removalOf(
    String id,
    Iterable<String> trackIds, {
    String? serverId,
  }) async {
    final server = serverId ?? _requireServerId();
    final holders = await _snapshots.holdersOf(server, trackIds);
    final others = [
      for (final h in holders)
        if (h.id != id) h,
    ];
    final stays = others.length < holders.length
        ? {for (final h in others) ...h.trackIds}
        : const <String>{};
    return DownloadRemoval(
      serverId: server,
      id: id,
      going: [
        for (final t in trackIds)
          if (!stays.contains(t)) t,
      ],
      staying: stays,
      others: others,
    );
  }

  /// Does what [removalOf] said.
  Future<void> remove(DownloadRemoval removal) async {
    final serverId = removal.serverId;
    if (removal.staying.isNotEmpty) {
      // Why they are here from now on.
      final ofAlbums = {
        for (final h in removal.others)
          if (!h.isPlaylist) ...h.trackIds,
      };
      await _index.setForPlaylist(serverId, ofAlbums, forPlaylist: false);
      await _index.setForPlaylist(
        serverId,
        removal.staying.difference(ofAlbums),
        forPlaylist: true,
      );
    }
    // Before its songs: what is left of it is of the others.
    if (!_index.isPurged(serverId)) {
      await _snapshots.deleteOf(serverId, removal.id);
    }
    await _deleteTracks(serverId, removal.going);
    _notifyChange();
  }

  /// Takes songs off this device wherever they are: those that were picked.
  Future<void> deleteTracks(List<MediaEntity> tracks) =>
      _deleteTracks(_requireServerId(), [for (final t in tracks) t.id]);

  Future<void> _deleteTracks(String serverId, List<String> tracks) async {
    (Object, StackTrace)? held;
    for (final id in tracks) {
      try {
        await deleteTrackForServer(serverId, id);
      } on FileSystemException catch (e, s) {
        // Held by the system: the others go all the same.
        held ??= (e, s);
      }
    }
    if (_serverIdOrNull() == serverId) await _reapEmptySnapshots();
    if (held != null) Error.throwWithStackTrace(held.$1, held.$2);
  }

  Future<void> _reapEmptySnapshots({String? but}) async {
    // Reap snapshots whose entire track list is now undownloaded.
    // Iterate over a snapshot-of-keys to safely mutate during the
    // async loop, and only drop snapshots we're sure are empty.
    final serverId = _serverIdOrNull();
    await _snapshots.ensureLoaded();
    if (_index.isAway) return;
    final albumIds = List<String>.from(_snapshots.albumIds);
    for (final albumId in albumIds) {
      if (_serverIdOrNull() != serverId) return;
      // Nothing of it is here yet, and it is on its way.
      if (albumId == but || _batches.any((b) => b.id == albumId)) continue;
      final ids = _snapshots.trackIdsOf(albumId);
      if (ids == null) continue;
      final anyStillDownloaded = ids.any(isTrackDownloadedSync);
      if (!anyStillDownloaded) {
        await _deleteAlbumSnapshot(albumId);
      }
    }
  }

  Future<String> getLocalPath(String itemId) async {
    if (!_index.isLoaded) {
      await _loadMetadataCache();
    }

    final extension = _index[itemId]?.ext ?? 'mp3';
    return ServerStoragePaths.songPath(_requireServerId(), itemId, extension);
  }

  /// Wipes the offline index and album snapshots of [serverId] (rows, and any
  /// legacy JSON sidecar not imported yet, which would otherwise come back),
  /// whether or not it is the active server. Audio files are NOT touched —
  /// the caller does that (`CacheController.clearOfflineForServer`).
  ///
  /// For the active server the in-memory projection is cleared too, so the
  /// UI shows the empty state at once. The songs of [keep] stay: their files
  /// could not be deleted.
  Future<void> clearMetadataForServer(
    String serverId, {
    Set<String> keep = const {},
  }) async {
    await _index.clearServer(serverId, keep: keep);
    if (serverId == _serverIdOrNull()) _forgetActive(keep: keep);
    // There is room now, and the figures are others.
    if (state.waiting == DownloadWait.room) _wakeUp();
    _notifyChange();
  }

  /// The songs of [serverId] whose files are still in [paths], by id.
  Future<Set<String>> songsAt(String serverId, Set<String> paths) async {
    if (paths.isEmpty) return const {};
    final names = {for (final p in paths) File(p).uri.pathSegments.last};
    return {
      for (final e in await _index.entriesOf(serverId))
        if (names.contains(
          File(
            ServerStoragePaths.songPathUnder('', serverId, e.itemId, e.ext),
          ).uri.pathSegments.last,
        ))
          e.itemId,
    };
  }

  void _forgetActive({Set<String> keep = const {}}) {
    if (!ref.mounted) return;
    _index.forgetEntries(keep: keep);
    _snapshots.reset();
    state = state.copyWith(fullyDownloadedIds: _index.ids);
    _notifyChange();
  }

  /// Server-removal step, run by `MusicServiceController.removeServer`
  /// through `ServerPurgeHooks` BEFORE the server's directory is deleted.
  ///
  /// It marks the server purged first, so no write that starts afterwards
  /// (a download landing, the orphan prune of a load) can put a row back,
  /// and waits for an import of its sidecars and a load still in flight; a
  /// row write already issued runs before the delete (one connection, in
  /// order).
  Future<void> purgeServer(String serverId) async {
    await _index.purge(serverId);
    await _write(() => _queue.clear(serverId));
    if (serverId == _serverIdOrNull()) _forgetActive();
    _notifyChange();
  }

  /// Every offline track of [serverId], whichever server is active (the
  /// storage settings show another server's downloads beside the current).
  /// The active server's come from the projection, kept in sync with running
  /// downloads; another's from its rows.
  Future<List<OfflineTrack>> getAllOfflineTracksForServer(
    String serverId,
  ) async {
    final Iterable<DownloadEntry> entries;
    try {
      entries = await _index.entriesOf(serverId);
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'reading the offline index of $serverId',
      );
      return const [];
    }
    return [
      for (final e in entries)
        if (e.track case final track?)
          OfflineTrack(
            metadata: track,
            sizeBytes:
                0, // resolved by the controller (parallel `length` calls)
            format: e.format,
            bitrate: e.bitrate,
            qualityLabel: e.qualityLabel,
          ),
    ];
  }

  /// Cross-server delete — drops [trackId]'s audio file and its index row
  /// under [serverId], active or not, also if another is chosen meanwhile.
  /// Throws, and keeps the row, when the file cannot be deleted.
  Future<void> deleteTrackForServer(String serverId, String trackId) async {
    if (_index.isPurged(serverId)) return;
    final entry = await _index.rowOf(serverId, trackId);
    if (entry == null) return;
    await _deleteFile(
      await ServerStoragePaths.songPath(serverId, trackId, entry.ext),
    );
    await _index.removeRow(serverId, trackId);
    await _covers.deleteIfOrphaned(serverId, entry.coverKey);
    // There may be room now for what waits.
    if (state.waiting == DownloadWait.room) _wakeUp();
    _notifyChange();
  }

  static Future<void> _deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  Future<bool> isDownloaded(String itemId) async {
    final path = await getLocalPath(itemId);
    return File(path).exists();
  }

  bool isTrackDownloadedSync(String itemId) {
    if (!_index.isLoaded) return false;

    // Being copied again: the file may be gone. A place in a queue takes
    // nothing away.
    final serverId = _serverIdOrNull();
    if (state.progress.containsKey(itemId) &&
        serverId != null &&
        _downloading.contains((serverId: serverId, itemId: itemId))) {
      return false;
    }
    return _index.contains(itemId);
  }

  /// Whether every track of the album [albumId] is on this device,
  /// according to its snapshot — what a menu reads when it opens, without
  /// fetching the album's tracks first. False while the snapshots are not
  /// loaded yet, or when the album was never downloaded.
  bool isAlbumDownloadedSync(String albumId) {
    final ids = _snapshots.trackIdsOf(albumId);
    if (ids == null || ids.isEmpty) return false;
    return ids.every(isTrackDownloadedSync);
  }

  /// Bytes the downloaded copies of [itemIds] take, from the index — no
  /// disk access. Tracks with no recorded size count as zero.
  int downloadedBytesSync(Iterable<String> itemIds) {
    var total = 0;
    for (final id in itemIds) {
      total += _index[id]?.size ?? 0;
    }
    return total;
  }

  /// [track] with the server's loudness analysis (`trackGain`, `albumGain`,
  /// the peaks) when the backend sends it only with the full item
  /// (`ServiceCapabilities.loudnessOnItemOnly`, Plex) and [track] — from a
  /// list — has none: one `getItem` per track, only then. The row saved
  /// after the download then carries it, and so does the offline queue
  /// entry built from it (`PlayableTrackFactory.savedTrack`) — mpv applies
  /// it as `replaygain-fallback`, which is what a transcode (no tags of its
  /// own) needs to play normalised.
  ///
  /// Best effort: a failed read saves the track as it is (a network
  /// failure is not reported — the download itself just worked or will
  /// say so).
  Future<MediaEntity> _withServerLoudness(
    MediaEntity track,
    MusicService service,
  ) async {
    if (!service.capabilities.loudnessOnItemOnly || track.hasServerLoudness) {
      return track;
    }
    try {
      return track.withLoudnessOf(await service.getItem(track.id));
    } catch (e, s) {
      if (!isNetworkFailure(e)) {
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'downloads',
          key: 'loudness',
          context: 'reading a track\'s loudness before saving its download',
        );
      }
      return track;
    }
  }

  /// The track as its download row saved it — with the server's loudness
  /// when there was any (`_withServerLoudness`) — or null when [itemId]
  /// is not downloaded or its JSON no longer parses.
  Future<MediaEntity?> savedTrack(String itemId) async {
    if (!_index.isLoaded) await _loadMetadataCache();
    return _index[itemId]?.track;
  }

  Map<String, dynamic>? getDownloadInfo(String itemId) {
    if (!_index.isLoaded) return null;
    return _index[itemId]?.info;
  }

  /// Downloads [track] from the active server, or refreshes its row when
  /// the file is already here. Never throws once a server is connected: a
  /// failure is reported and published as [DownloadState.lastError], since
  /// callers fire this without awaiting it. One that can go on later waits
  /// with the other loose songs ([DownloadQueueStore.looseBatch]).
  Future<void> downloadTrack(MediaEntity track) async {
    if (track.id.isEmpty) return;
    final key = (serverId: _requireServerId(), itemId: track.id);
    // Asked for already. One that "Auto download" began is waited for: what
    // becomes of it says what is left to do.
    if (_downloading.contains(key) && !_unasked.contains(key)) return;
    if (!_pressed.add(key)) return;
    try {
      await _downloadAsked(key, track);
    } finally {
      _pressed.remove(key);
      if (!_downloading.contains(key)) _canceled.remove(key);
    }
  }

  Future<void> _downloadAsked(DownloadKey key, MediaEntity track) async {
    _expected[key] = _index.contains(track.id) ? 0 : _expectedBytes(track) ?? 0;
    final loose = _Batch(DownloadQueueStore.looseBatch, key.serverId, [
      track,
    ], track.name);
    if (!_index.contains(track.id)) {
      await _persist(loose);
      final now = await _settleMobile(loose, () async {
        if (_singlesOnMobile) return true;
        final bytes = _expected.values.fold(0, (sum, b) => sum + b);
        final yes = await _mayUseMobile(bytes, name: track.name, all: true);
        if (yes && bytes > mobileFree) _singlesOnMobile = true;
        return yes;
      });
      if (!now || _isCanceled(key)) {
        _forgetExpected(key);
        if (!_isCanceled(key)) {
          _waitLoose(loose, track);
        } else if (_canceled.contains(key)) {
          // Stopped with the question open: the answer had it saved again.
          unawaited(_write(() => _queue.removeTrack(key.serverId, key.itemId)));
        }
        return;
      }
    }
    final (:problem, :detail, broken: _) = await _attempt(
      key,
      track,
      room: () => _hasRoom(
        [track],
        name: track.name,
        others: _onTheirWay(except: key),
        make: true,
      ),
    );
    _forgetExpected(key);
    if (!_isActive(key)) return;
    if (problem == DownloadProblem.away ||
        problem == DownloadProblem.diskFull ||
        (problem?.worthRetrying ?? false)) {
      return _waitLoose(loose, track);
    }
    unawaited(_write(() => _queue.removeTrack(key.serverId, key.itemId)));
    if (problem == null) {
      // It may have waited with the others, too.
      for (final batch in _batches.where((b) => b.id == loose.id)) {
        if (batch.current == track.id) continue;
        batch.pending.removeWhere((t) => t.id == track.id);
        if (batch.pending.isEmpty) _wakeUp();
      }
      return;
    }
    _givenUp = (loose, [track]);
    _tell(problem, track.name, 1, detail);
  }

  void _forgetExpected(DownloadKey key) {
    _expected.remove(key);
    if (_expected.isEmpty) _singlesOnMobile = false;
  }

  /// Puts a song asked for by itself with the others that wait.
  void _waitLoose(_Batch loose, MediaEntity track) {
    unawaited(_write(() => _save(loose, [track])));
    final waiting = _batches.where((b) => b.id == loose.id).firstOrNull;
    if (waiting != null) {
      waiting.trackIds.add(track.id);
      // They go together, so all may use mobile data, or none.
      waiting.onMobile &= loose.onMobile;
      if (!waiting.pending.any((t) => t.id == track.id)) {
        waiting.pending.add(track);
      }
      if (waiting.trackIds.length > 1) waiting.name = null;
      _showWaiting(waiting);
      _publishBatches();
      return;
    }
    _batches.add(loose);
    _showWaiting(loose);
    _publishBatches();
    // Whoever asked has been answered.
    loose.unattended = true;
    unawaited(_begin(loose));
  }

  /// Saves [track], heard for a while, as "Auto download" asks; whoever calls
  /// waits for one before the next. Nobody pressed anything, so it says
  /// nothing, is not tried again, never uses mobile data and only takes room
  /// the device has to spare.
  Future<void> downloadAutomatically(MediaEntity track) async {
    if (track.id.isEmpty) return;
    final key = (serverId: _requireServerId(), itemId: track.id);
    if (_downloading.contains(key) || _pressed.contains(key)) return;
    final need = _expectedBytes(track) ?? 0;
    if (need > ref.read(autoSaveGbProvider) * _gb ||
        ref.read(autoSaveGbProvider) == 0) {
      return;
    }
    if (await ref.read(deviceNetworkProvider).onMobileData()) return;
    if (!ref.mounted) return;
    final space = await ref.read(deviceSpaceReaderProvider)();
    if (!_isActive(key) ||
        _downloading.contains(key) ||
        _pressed.contains(key)) {
      return;
    }
    if (space != null) {
      final room = space.roomForAutomatic - _onTheirWay();
      if (room <= 0 || need > room) return;
    }
    await _attempt(key, track, automatic: true);
    await enforceAutoSave();
  }

  /// One try at [track]: null for a problem when it is here, or was stopped.
  /// [room] is asked once its progress shows. With a download of the same
  /// track running, it waits for that one, then sees to what it left: a track
  /// saved by itself becomes one that was asked for, and one that did not come
  /// is asked for again.
  /// `broken` says that the connection gave way, and not the server.
  Future<({DownloadProblem? problem, String detail, bool broken})> _attempt(
    DownloadKey key,
    MediaEntity track, {
    bool automatic = false,
    bool forPlaylist = false,
    Future<bool> Function()? room,
  }) async {
    const fine = (problem: null, detail: '', broken: false);
    var running = _ending[key];
    while (running != null) {
      // Stopped is stopped, whoever began it.
      if (await running.future || !_isActive(key)) return fine;
      running = _ending[key];
    }
    if (_isCanceled(key)) {
      _canceled.remove(key);
      return fine;
    }
    _downloading.add(key);
    if (automatic) _unasked.add(key);
    final ending = _ending[key] = Completer<bool>();
    try {
      if (room != null) {
        if (!_index.contains(key.itemId)) _setProgress(key, 0);
        if (!await room()) return fine;
      }
      final here = _index.contains(key.itemId);
      await _downloadTrack(
        key,
        track,
        automatic: automatic,
        forPlaylist: forPlaylist,
      );
      if (!here && _index.contains(key.itemId)) _landed++;
      return fine;
    } catch (e, s) {
      // Stopped: not a failure, nothing to report.
      if (_isCanceled(key)) return fine;
      final problem = downloadProblemOf(e);
      final detail = ErrorReporter.redact('$e');
      if (problem == DownloadProblem.other) {
        ErrorReporter.report(
          e,
          s,
          source: 'downloads',
          context: 'downloading track ${track.id}',
        );
      } else {
        // Expected, and asked for again: once is enough in the log.
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'downloads',
          key: 'transfer-${problem.name}',
          context: 'downloading a track',
        );
      }
      return (
        problem: problem,
        detail: detail,
        broken:
            problem == DownloadProblem.away || e is InterruptedCopyException,
      );
    } finally {
      ending.complete(_isCanceled(key));
      _ending.remove(key);
      _downloading.remove(key);
      _unasked.remove(key);
      _canceled.remove(key);
      // Whatever happened, the row must not keep its progress: it would
      // spin on, and read as "not downloaded".
      _removeProgress(key);
      if (_isActive(key)) _notifyChange();
    }
  }

  Future<void> _downloadTrack(
    DownloadKey key,
    MediaEntity track, {
    required bool automatic,
    required bool forPlaylist,
  }) async {
    final (:serverId, :itemId) = key;
    // Read before the first await, as [key] was: after a switch the
    // provider answers with the new server's service.
    final service = ref.read(ownMusicServiceProvider);

    if (!_index.isLoaded) await _loadMetadataCache();
    final existing = _index[itemId];
    final file = File(
      await ServerStoragePaths.songPath(
        serverId,
        itemId,
        existing?.ext ?? 'mp3',
      ),
    );
    final alreadyDownloaded = await file.exists();
    if (_isCanceled(key)) return;

    // Indeterminate until the transfer knows its length.
    if (!alreadyDownloaded) _setProgress(key, -1);

    if (alreadyDownloaded) {
      await _refreshEntry(
        key,
        track,
        existing,
        await file.length(),
        automatic: automatic,
        forPlaylist: forPlaylist,
      );
      await _ensureAlbumSnapshotForTrack(key, track, service);
    } else {
      await _fetchTrack(
        key,
        track,
        service,
        // Known, but with its file gone: it is fetched again as it was.
        automatic: _staysAutomatic(existing, automatic),
        forPlaylist: _staysForPlaylist(existing, automatic, forPlaylist),
      );
    }
  }

  /// Writes the row of a file already on disk, for a track the index does
  /// not have or whose details may have changed. What the file is (format,
  /// bitrate, quality, codec, date) stays as [existing] recorded it: the
  /// settings of today say nothing about a copy made earlier.
  Future<void> _refreshEntry(
    DownloadKey key,
    MediaEntity track,
    DownloadEntry? existing,
    int size, {
    required bool automatic,
    required bool forPlaylist,
  }) async {
    final ext = existing?.ext ?? 'mp3';
    final codec = existing == null
        ? codecFromExtension(ext)
        : existing.codec ?? track.codec;
    final bitrate = existing?.bitrate ?? track.bitRate;
    await _index.save(
      key.serverId,
      DownloadEntry.of(
        track
            .withLoudnessOf(existing?.track)
            .copyWith(
              codec: codec,
              container: ext,
              bitRate: bitrate,
              size: size,
            ),
        format: existing?.format ?? ext,
        ext: ext,
        bitrate: bitrate,
        qualityLabel: existing?.qualityLabel,
        codec: codec,
        downloadedAt: existing?.downloadedAt,
        automatic: _staysAutomatic(existing, automatic),
        forPlaylist: _staysForPlaylist(existing, automatic, forPlaylist),
      ),
    );
  }

  /// Asked for once is asked for.
  static bool _staysAutomatic(DownloadEntry? existing, bool automatic) =>
      automatic && (existing?.automatic ?? true);

  /// For a playlist alone only until it is asked for otherwise.
  static bool _staysForPlaylist(
    DownloadEntry? existing,
    bool automatic,
    bool forPlaylist,
  ) => automatic
      ? existing?.forPlaylist ?? false
      : forPlaylist &&
            (existing == null || existing.automatic || existing.forPlaylist);

  /// The bitrate the server converts [track] to for its download, or null for
  /// the file as it is: over the quality chosen for downloads, and only where
  /// the server converts.
  int? _targetBitrate(MediaEntity track, [MusicService? service]) {
    final MusicService from = service ?? ref.read(ownMusicServiceProvider);
    if (!from.capabilities.serverTranscode) return null;
    final settings = ref.read(playbackSettingsControllerProvider);
    return settings.downloadQuality.bitrateFor(
      track.bitRate,
      settings.transcodingBitrate,
    );
  }

  Future<void> _fetchTrack(
    DownloadKey key,
    MediaEntity track,
    MusicService service, {
    required bool automatic,
    required bool forPlaylist,
  }) async {
    final settings = ref.read(playbackSettingsControllerProvider);

    // Samba and local folders are copied byte for byte, whatever the
    // transcoding and download-quality preferences say: none of them may
    // end up on the row.
    final isDirectService = !service.capabilities.serverTranscode;

    final targetBitrate = _targetBitrate(track, service);

    final (url, serviceExt) = await service.getDownloadUrl(
      key.itemId,
      maxStreamingBitrate: targetBitrate,
      audioCodec: isDirectService ? null : settings.transcodingCodec.value,
    );
    // How a service says it could not work one out (Plex).
    if (url.isEmpty) {
      // Not signed in yet, or no longer: the download waits for it.
      if (!service.isAuthenticated) {
        throw const SocketException('not connected to the server');
      }
      throw StateError('the server gave no address for the track');
    }

    // The server's loudness, for a list entity that lacks it (Plex): a
    // transcode carries no ReplayGain tags, and offline there is no
    // `getItem` to ask. Before the copy, so that nothing stands between the
    // file and its row.
    final loudTrack = await _withServerLoudness(track, service);

    final file = await _transfer.run(
      key,
      url: url,
      // The track's own container or codec when the service couldn't
      // determine the extension (direct download).
      extension: serviceExt.isNotEmpty
          ? serviceExt
          : containerForCodec(
              track.container?.toLowerCase() ??
                  track.codec?.toLowerCase() ??
                  'mp3',
            ),
      service: service,
      onProgress: (p) => _setProgress(key, p),
      isCanceled: () => _isCanceled(key),
      // A file sent as it is comes with its length.
      expected: targetBitrate == null ? null : _expectedBytes(track),
    );
    if (file == null) return;

    // The codec of a transcode is read from the file it came as, which is
    // right even after a fallback.
    final codec = targetBitrate != null
        ? codecFromExtension(file.extension)
        : track.codec;
    final bitrate = targetBitrate ?? track.bitRate;
    final saved = loudTrack.copyWith(
      codec: codec,
      container: file.extension,
      bitRate: bitrate,
      size: file.size,
    );
    // Stopped since the copy ended (a wipe, most of all): nothing is kept.
    if (_isCanceled(key)) {
      await File(file.path).delete();
      return;
    }
    try {
      await _index.save(
        key.serverId,
        DownloadEntry.of(
          saved,
          format: file.extension,
          ext: file.extension,
          bitrate: bitrate,
          // None for a direct copy: the badge tells lossless from lossy by
          // the codec.
          qualityLabel: isDirectService ? null : settings.downloadQuality.label,
          codec: codec,
          automatic: automatic,
          forPlaylist: forPlaylist,
        ),
      );
    } catch (_) {
      // A full disk, most of all: a file with no row is of no use.
      await _deleteFile(file.path);
      rethrow;
    }

    // Keep the album's cover beside the audio, so the OS media session and
    // the Downloads screen have it with no server.
    await _covers.save(key.serverId, saved, service);
    await _ensureAlbumSnapshotForTrack(key, saved, service);

    if (!ref.mounted) return;
    ref.invalidate(offlineSongsControllerProvider(key.serverId));
  }

  /// Makes sure an album snapshot lists [track], so it shows up in the
  /// Downloads library: the first track of an album fetches the album's
  /// whole track list, the next ones join it. When the server can't be
  /// reached, a snapshot of this track alone. The snapshots are the active
  /// server's, so nothing is written once [key]'s is not.
  Future<void> _ensureAlbumSnapshotForTrack(
    DownloadKey key,
    MediaEntity track,
    MusicService service,
  ) async {
    final albumId = track.albumId;
    if (albumId == null || albumId.isEmpty) {
      debugPrint(
        'DownloadService: track ${track.id} has no albumId — skipping snapshot',
      );
      return;
    }
    await _snapshots.ensureLoaded();
    if (!_isActive(key)) return;
    if (_snapshots.trackIdsOf(albumId) != null) {
      // Snapshot already covers this album; add the track if it isn't
      // listed yet (rare: album grew after the snapshot). One row.
      if (await _snapshots.appendTrack(albumId, track)) _notifyChange();
      return;
    }

    // No snapshot yet — try to freeze the full album structure.
    try {
      final album = await service.getItem(albumId);
      final tracks = await service.getAlbumTracks(albumId);
      if (!_isActive(key)) return;
      if (album != null && tracks.isNotEmpty) {
        debugPrint(
          'DownloadService: saved album snapshot $albumId '
          '(${tracks.length} tracks)',
        );
        await _saveAlbumSnapshot(album, tracks);
        return;
      }
    } catch (e, s) {
      if (!_isActive(key)) return;
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'fetching the album snapshot of $albumId',
      );
    }

    // Fallback: synthesise a minimal snapshot from what we have. The
    // album's name / year / image won't be populated, but the track
    // is discoverable from the Downloads screen.
    debugPrint('DownloadService: using fallback snapshot for album $albumId');
    final fallbackAlbum = MediaEntity(
      id: albumId,
      name: track.album ?? 'Album',
      type: MediaItemType.album,
      artist: track.artist,
      artistId: track.artistId,
    );
    await _saveAlbumSnapshot(fallbackAlbum, [track]);
  }

  /// The file of downloaded track [trackId]'s cover, when there is one —
  /// what the OS media session shows for an offline track
  /// ([OfflineCovers.pathFor]).
  Future<String?> offlineCoverPathFor(String trackId) =>
      _covers.pathFor(trackId);

  /// The cover of downloaded track [trackId] on the active server, or null.
  Future<Uint8List?> readOfflineArtwork(String trackId) =>
      _covers.read(trackId);

  /// Track number read from the downloaded file's own tags — the fallback
  /// for entities the server sent without an index.
  Future<int?> readOfflineTrackNumber(String trackId) async {
    try {
      final path = await getLocalPath(trackId);
      if (!await File(path).exists()) return null;
      return (await MetadataExtractor.fromLocalFile(path)).trackNumber;
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'reading track number for $trackId',
      );
      return null;
    }
  }

  Future<void> deleteTrack(String itemId) =>
      deleteTrackForServer(_requireServerId(), itemId);
}

/// The songs asked for that are still to come, about how many bytes they are,
/// whether they may use mobile data, and what the first are the songs of.
typedef AskedDownloads = ({
  Set<String> ids,
  int bytes,
  bool mobile,
  String? name,
});

/// What a server's downloads take: those asked for, and those the app saved by
/// itself.
typedef DownloadUsage = ({
  String serverId,
  ({int bytes, int count}) asked,
  ({int bytes, int count}) automatic,
});

/// A song the app saved by itself, on disk.
typedef _AutoSaved = ({
  DownloadKey key,
  String path,
  int size,
  DateTime played,
});

/// One album / playlist download in [DownloadService]'s queue.
/// What taking a collection off this device does ([DownloadService.removalOf]).
class DownloadRemoval {
  const DownloadRemoval({
    required this.serverId,
    required this.id,
    required this.going,
    required this.staying,
    required this.others,
  });

  final String serverId;
  final String id;
  final List<String> going;

  /// The songs that stay, for [others].
  final Set<String> staying;

  /// The other downloads that have some of its songs. With nothing [staying]
  /// they lose them.
  final List<SnapshotHolder> others;
}

class _Batch {
  final String id;

  /// The server the tracks are on.
  final String serverId;

  /// As they were asked for.
  final List<MediaEntity> tracks;

  /// Those not here yet, in the order they are asked for.
  final List<MediaEntity> pending;
  final Set<String> trackIds;

  /// Completes when it may start, or was stopped before.
  final Completer<void> ready = Completer<void>();
  final Completer<void> done = Completer<void>();
  bool canceled = false;

  /// Asked for on mobile data, so it goes on there too.
  bool onMobile = false;

  /// Going on by itself, after a wait or a launch.
  bool unattended = false;

  /// Begun by [DownloadService.followPlaylist], and not by the user.
  bool following = false;

  /// The track downloading right now, so a stop can abort it.
  String? current;

  /// Its name on the Downloads page, if it has one.
  String? name;

  /// What the tracks were asked for as.
  final MediaEntity? collection;

  /// The tries a track had while the server answered, and those given up.
  final Map<String, int> tries = {};
  final List<(MediaEntity, DownloadProblem, String)> failures = [];

  /// How many tracks had come from the server when a track last could not be
  /// reached, and those that could not while others came.
  final Map<String, int> unreached = {};
  final Set<String> suspects = {};

  /// The waits in a row for a server out of reach.
  int away = 0;
  bool toldFull = false;

  _Batch(
    this.id,
    this.serverId,
    this.tracks,
    this.name, {
    this.collection,
    Iterable<String>? all,
  }) : pending = List.of(tracks),
       trackIds = {...?all, for (final t in tracks) t.id};

  DownloadKey keyOf(String trackId) => (serverId: serverId, itemId: trackId);
}
