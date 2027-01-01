import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/own_track_factory.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/services/queue_state_store.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The store behind [queuePersistenceProvider] (a test hands in one on a
/// temp directory).
final queueStateStoreProvider = Provider<QueueStateStore>(
  (ref) => QueueStateStore(),
);

/// Puts the queue back on launch and keeps its snapshot up to date.
/// Read once at startup (`main.dart`); lives as long as the app.
final queuePersistenceProvider = Provider<QueuePersistence>((ref) {
  final persistence = QueuePersistence(
    ref,
    store: ref.watch(queueStateStoreProvider),
  );
  ref.onDispose(persistence.dispose);
  persistence.start();
  return persistence;
});

/// The queue survives a relaunch: the entities, the entry, the position
/// and the shuffle / repeat flags are saved per server
/// (`<persistentRoot>/<serverId>/queue_state.json`, [QueueStateStore]) and
/// rebuilt at startup through `ownTrackFactoryProvider` — no request beyond
/// what any queue build makes, a downloaded track stays offline — loaded
/// **paused**, at the saved entry and position.
///
/// What is saved, and when:
/// - the queue, its index and the flags, [debounce] after they change;
/// - the position every [positionInterval] while playing, and at once on a
///   pause, a seek while paused or a track change; [flush] on exit. While the
///   tracks are the same only the place in them is written
///   ([QueueStateStore.savePlace]).
/// - **Never** a listening room's queue: nothing while a guest, and never
///   a room track (its ids are the host's). Only while the current track
///   was built on the own server in use (its [PlayableTrack.serverId]
///   stamp), and only that server's entries, into that server's file — a
///   queue that outlived a switch or a removal is not written.
///
/// What is restored: at startup, the own server's snapshot; after a switch
/// of server, the new server's — but only while nothing plays and the queue
/// holds nothing of that server (a paused queue of the old one is still in
/// the old one's file).
///
/// A restored queue is paused, so the server hears no "start" and nothing
/// is logged in `PlayEvents` until it is actually played
/// (`PlaybackReporter` starts on audible playback).
class QueuePersistence {
  QueuePersistence(
    this._ref, {
    required this.store,
    this.debounce = const Duration(seconds: 2),
    this.positionInterval = const Duration(seconds: 10),
  });

  final Ref _ref;
  final QueueStateStore store;
  final Duration debounce;
  final Duration positionInterval;

  final _subs = <StreamSubscription<Object?>>[];
  Timer? _pending;
  Timer? _ticker;
  bool _disposed = false;

  /// Nothing is written before the startup restore has run: the empty
  /// queue the app starts with would otherwise replace the snapshot.
  bool _ready = false;
  bool _restoring = false;

  /// The server changed again while a queue was being put back.
  bool _changed = false;

  /// The restored entry and position, until mpv reports a position of its
  /// own (a write in between must not save 0:00).
  ({String id, Duration position})? _restored;

  /// Where the queue put back was left, until [takeLeft].
  ({String id, Duration position})? _left;

  /// The entry the queue put back was left on and where, told once: what is
  /// heard of it goes on with a listen already written.
  ({String id, Duration position})? takeLeft() {
    final left = _left;
    _left = null;
    return left;
  }

  QueueSnapshot? _lastWritten;
  String? _lastWrittenServer;
  PlaybackSnapshot? _lastControl;
  String? _lastCurrentId;

  PlaybackService get _service => _ref.read(playbackServiceProvider);

  /// Whether a startup restore has run (or there was nothing to run).
  @visibleForTesting
  bool get ready => _ready;

  /// The queue of the launch before is back, or there was none.
  Future<void> get restored => _wasRestored.future;
  final _wasRestored = Completer<void>();

  /// Where the current track is, or was left when it was put back: the player
  /// says so only once it has opened it.
  Duration get place {
    final position = _service.position;
    final restored = _restored;
    return restored != null &&
            restored.id == _service.current.value?.id &&
            position == Duration.zero
        ? restored.position
        : position;
  }

  void start() {
    final s = _service;
    _subs
      ..add(s.queue.stream.listen((_) => _schedule()))
      ..add(
        s.snapshot.stream.listen((snap) {
          final last = _lastControl;
          _lastControl = snap;
          if (last == null ||
              last.queueIndex != snap.queueIndex ||
              last.shuffle != snap.shuffle ||
              last.repeatMode != snap.repeatMode) {
            _schedule();
          }
        }),
      )
      ..add(
        s.current.stream.listen((track) {
          if (track?.id == _lastCurrentId) return;
          _lastCurrentId = track?.id;
          _schedule(now: true);
        }),
      )
      ..add(
        s.playWhenReadyStream.listen((playing) {
          if (!playing) _schedule(now: true);
        }),
      )
      ..add(
        s.seekCompletedStream.listen((_) {
          if (!s.playWhenReady) _schedule(now: true);
        }),
      );
    _ticker = Timer.periodic(positionInterval, (_) {
      if (_service.playWhenReady) _schedule(now: true);
    });
    _ref.listen<String?>(ownServerIdProvider, (previous, next) {
      if (next != null) unawaited(_restoreFor(next, startup: !_ready));
    }, fireImmediately: true);
  }

  void dispose() {
    _disposed = true;
    _pending?.cancel();
    _ticker?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();
  }

  void _schedule({bool now = false}) {
    if (!_ready || _disposed) return;
    _pending?.cancel();
    _pending = Timer(now ? Duration.zero : debounce, () => unawaited(flush()));
  }

  bool get _inRoom => _ref.read(roomGuestProvider)?.joined == true;

  /// Writes the queue as it is now (no-op when nothing changed). Called on
  /// exit; best-effort, never throws.
  Future<void> flush() async {
    _pending?.cancel();
    _pending = null;
    if (!_ready || _disposed || _inRoom) return;
    try {
      final s = _service;
      final queue = s.queue.value;
      final current = s.current.value;
      if (queue.isEmpty) {
        // The queue was emptied: there is nothing to come back to.
        final own = _ref.read(ownServerIdProvider);
        if (own != null && _lastWrittenServer == own) {
          _lastWritten = null;
          _lastWrittenServer = null;
          await store.delete(own);
        }
        return;
      }
      // Only the own server's queue, into its file. A queue left over from
      // the previous server (a switch, a removal) is not written: its file
      // was kept up to date while it was the own one, and a removed
      // server's directory must not come back.
      final serverId = current?.serverId;
      if (current == null ||
          current.room != null ||
          serverId == null ||
          serverId != _ref.read(ownServerIdProvider)) {
        return;
      }
      final entries = <PlayableTrack>[];
      final before = s.startRanks;
      final ranks = before == null ? null : <int>[];
      var index = -1;
      final at = s.snapshot.value.queueIndex;
      for (var i = 0; i < queue.length; i++) {
        final t = queue[i];
        if (t.room != null || t.serverId != serverId) continue;
        if (i == at && t.id == current.id) index = entries.length;
        entries.add(t);
        if (before != null) ranks!.add(before[i]);
      }
      if (index < 0) index = entries.indexWhere((t) => t.id == current.id);
      if (index < 0) return;
      var position = s.position;
      final restored = _restored;
      if (restored != null) {
        if (restored.id == current.id && position == Duration.zero) {
          position = restored.position;
        } else {
          _restored = null;
        }
      }
      final control = s.snapshot.value;
      final source = _ref.read(queueSourceProvider);
      final snap = QueueSnapshot.windowed(
        serverId: serverId,
        tracks: [for (final t in entries) t.track],
        index: index,
        position: position,
        shuffle: control.shuffle,
        repeat: control.repeatMode,
        source: source?.serverId == serverId ? source : null,
        ranks: ranks,
      );
      final last = _lastWritten;
      // Asked for already, but on exit it must be through too.
      if (snap == last) return await store.idle;
      _lastWritten = snap;
      _lastWrittenServer = serverId;
      final sameQueue =
          last != null &&
          last.serverId == serverId &&
          last.source == snap.source &&
          listEquals(last.ranks, snap.ranks) &&
          listEquals(last.tracks, snap.tracks);
      if (sameQueue && await store.savePlace(snap)) return;
      await store.save(snap);
    } catch (e, st) {
      ErrorReporter.report(e, st, source: 'player', context: 'save queue');
    }
  }

  /// [saved] with the ids its artists and albums have now, where the library is
  /// indexed by the app: the names they are made of may have been corrected.
  /// As it was when that cannot be read.
  Future<QueueSnapshot> _filedNow(
    QueueSnapshot saved,
    MusicService service,
  ) async {
    final Object library = service;
    if (library is! IndexedLibrary) return saved;
    try {
      final tracks = await library.filedNow(saved.tracks);
      if (listEquals(tracks, saved.tracks)) return saved;
      var source = saved.source;
      final field = switch (source?.type) {
        MediaItemType.artist => (MediaEntity t) => t.artistId,
        MediaItemType.album => (MediaEntity t) => t.albumId,
        _ => null,
      };
      if (source != null && field != null) {
        // Where the first of its tracks went; nowhere while one is still there.
        final id = source.id;
        final moved = [
          for (final (i, t) in saved.tracks.indexed)
            if (field(t) == id) field(tracks[i]),
        ];
        if (moved.firstOrNull case final now? when !moved.contains(id)) {
          final item = await service.getItem(now);
          source =
              QueueSource.of(
                item ??
                    MediaEntity(id: now, name: source.name, type: source.type!),
              )?.on(saved.serverId) ??
              source;
        }
      }
      return QueueSnapshot(
        serverId: saved.serverId,
        tracks: tracks,
        index: saved.index,
        position: saved.position,
        shuffle: saved.shuffle,
        repeat: saved.repeat,
        source: source,
        ranks: saved.ranks,
      );
    } catch (e, st) {
      ErrorReporter.report(e, st, source: 'player', context: 'restore queue');
      return saved;
    }
  }

  /// Puts [serverId]'s saved queue in the player, paused.
  Future<void> _restoreFor(String serverId, {required bool startup}) async {
    if (_disposed) return;
    if (_restoring) {
      _changed = true;
      return;
    }
    _restoring = true;
    try {
      final s = _service;
      if (!startup) {
        // A switch: the old server's queue is in its own file already.
        if (s.playWhenReady) return;
        if (s.queue.value.any((t) => t.isFromOwnServer(serverId))) return;
      } else if (s.queue.value.isNotEmpty) {
        return;
      }
      if (_inRoom) return;
      final saved = await store.load(serverId);
      if (saved == null || _disposed) return;
      final factory = await _ref.read(ownTrackFactoryProvider)();
      final snap = await _filedNow(saved, factory.service);
      if (snap.tracks.isEmpty) return;
      final built = await factory.buildAll(
        snap.tracks,
        index: snap.index.clamp(0, snap.tracks.length - 1),
        ranks: snap.ranks,
      );
      final tracks = built.tracks;
      // Another track in the place of one that is gone starts from its start.
      final position = built.hasCurrent ? snap.position : Duration.zero;
      // The server may have changed, or something started playing, while
      // the queue was being built.
      if (_disposed ||
          _ref.read(ownServerIdProvider) != serverId ||
          _inRoom ||
          s.playWhenReady ||
          (startup && s.queue.value.isNotEmpty)) {
        return;
      }
      final index = built.index;
      _left = _restored = (id: tracks[index].id, position: position);
      _lastWritten = saved;
      _lastWrittenServer = serverId;
      _ref.read(queueSourceProvider.notifier).set(snap.source);
      await s.playQueue(
        tracks,
        index: index,
        play: false,
        at: position > Duration.zero ? position : null,
        startOrder: PlaybackService.orderOf(tracks, built.ranks),
      );
      await s.setShuffleFlag(snap.shuffle);
      await s.setRepeat(snap.repeat);
    } catch (e, st) {
      ErrorReporter.report(e, st, source: 'player', context: 'restore queue');
    } finally {
      _restoring = false;
      if (!_ready) {
        _ready = true;
        // What the restore itself stirred up is already on disk.
        _pending?.cancel();
        _pending = null;
        _wasRestored.complete();
      }
      if (_changed && !_disposed) {
        _changed = false;
        if (_ref.read(ownServerIdProvider) case final now?) {
          unawaited(_restoreFor(now, startup: false));
        }
      }
    }
  }
}
