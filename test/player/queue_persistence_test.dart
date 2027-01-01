import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/own_track_factory.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/audio/services/playback_reporter.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/services/queue_state_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';

/// The saved queue: the queue, its entry, position and flags come back on
/// relaunch, rebuilt through the own track factory, paused.

class _Player implements Player {
  @override
  PlayerState get state => const PlayerState();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Playback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  @override
  final Player player = _Player();
  @override
  Duration position = Duration.zero;
  @override
  bool playWhenReady = false;
  final intent = StreamController<bool>.broadcast();
  @override
  Stream<bool> get playWhenReadyStream => intent.stream;
  final seeks = StreamController<void>.broadcast();
  @override
  Stream<void> get seekCompletedStream => seeks.stream;

  final played =
      <({List<PlayableTrack> tracks, int index, bool play, Duration? at})>[];
  bool? shuffleFlag;
  @override
  List<int>? startRanks;
  @override
  List<String>? startOrder;
  TrackRepeatMode? repeat;

  @override
  Future<void> playQueue(
    List<PlayableTrack> tracks, {
    int index = 0,
    bool play = true,
    Duration? at,
    List<String>? startOrder,
  }) async {
    this.startOrder = startOrder;
    played.add((tracks: tracks, index: index, play: play, at: at));
    queue.add(tracks);
    current.add(tracks[index]);
    snapshot.add(PlaybackSnapshot(queueIndex: index));
    if (at != null) position = at;
  }

  @override
  Future<void> setShuffleFlag(bool enabled) async => shuffleFlag = enabled;
  @override
  Future<void> setRepeat(TrackRepeatMode mode) async => repeat = mode;

  /// The player as a user left it.
  void load(List<PlayableTrack> tracks, int index, {Duration? at}) {
    queue.add(tracks);
    current.add(tracks[index]);
    snapshot.add(PlaybackSnapshot(queueIndex: index));
    if (at != null) position = at;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Logs every call: a restore may ask the server for nothing.
class _LoggingService implements MusicService {
  final calls = <String>[];
  Set<String> gone = const {};

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) async {
    if (gone.contains(itemId)) throw TrackGone(itemId);
    calls.add('getStreamUrl');
    return 'http://server/$itemId';
  }

  @override
  Future<void> reportPlaybackStart(
    String itemId, {
    String? playSessionId,
    Duration? duration,
  }) async => calls.add('start');

  @override
  dynamic noSuchMethod(Invocation i) {
    calls.add(i.memberName.toString());
    return Future<void>.value();
  }
}

/// An index whose artist was called something else when the queue was saved.
class _IndexedService extends _LoggingService implements IndexedLibrary {
  @override
  Future<List<MediaEntity>> filedNow(List<MediaEntity> tracks) async => [
    for (final t in tracks)
      t.copyWith(artistId: 'new-artist', albumId: 'new-${t.id}'),
  ];

  @override
  Future<MediaEntity?> getItem(String itemId) async =>
      MediaEntity(id: itemId, name: 'Its name', type: MediaItemType.album);
}

class _CountingStore extends QueueStateStore {
  _CountingStore(Directory root)
    : super(
        dirFor: (id) async =>
            Directory('${root.path}/$id')..createSync(recursive: true),
      );
  final saved = <QueueSnapshot>[];

  /// While set, `load` waits on it (a restore still reading the file).
  Completer<void>? hold;

  @override
  Future<QueueSnapshot?> load(String serverId) async {
    await hold?.future;
    return super.load(serverId);
  }

  @override
  Future<void> save(QueueSnapshot snapshot) {
    saved.add(snapshot);
    return super.save(snapshot);
  }
}

class _InRoom extends RoomGuest {
  @override
  RoomGuestState? build() => const RoomGuestState(
    phase: RoomGuestPhase.joined,
    address: RoomAddress('127.0.0.1', 1),
  );
}

final _album = QueueSource.of(
  const MediaEntity(id: 'al', name: 'Album', type: MediaItemType.album),
)!;

MediaEntity _song(String id) => MediaEntity(
  id: id,
  name: 'Song $id',
  type: MediaItemType.song,
  albumId: 'al-$id',
  artist: 'Artist',
);

PlayableTrack _playable(String id, {String server = 'plex-1'}) => PlayableTrack(
  track: _song(id),
  mediaId: 'http://old/$id',
  playSessionId: 's-$id',
  playbackSource: 'Streaming',
  serverId: server,
);

void main() {
  late Directory root;
  late _Playback playback;
  late _LoggingService service;
  late _CountingStore store;
  late ProviderContainer container;
  String? own;
  var factories = 0;

  ProviderContainer make({bool inRoom = false}) {
    final c = ProviderContainer(
      overrides: [
        playbackServiceProvider.overrideWithValue(playback),
        ownServerIdProvider.overrideWith((ref) => own),
        queueStateStoreProvider.overrideWithValue(store),
        if (inRoom) roomGuestProvider.overrideWith(_InRoom.new),
        ownTrackFactoryProvider.overrideWithValue(() async {
          factories++;
          return PlayableTrackFactory(
            service: service,
            serverId: own,
            wifiQuality: AudioQuality.max,
            mobileQuality: AudioQuality.max,
            transcodingBitrate: TranscodingBitrate.kb256,
            transcodingCodec: AudioCodec.aac,
            isMobile: false,
            // 'b' is downloaded: it plays from disk.
            isDownloaded: (id) async => id == 'b',
            localPath: (id) async => '/songs/$id',
          );
        }),
        queuePersistenceProvider.overrideWith((ref) {
          final p = QueuePersistence(
            ref,
            store: store,
            debounce: const Duration(milliseconds: 40),
            positionInterval: const Duration(milliseconds: 200),
          );
          ref.onDispose(p.dispose);
          p.start();
          return p;
        }),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle([int ms = 120]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// Until the saved queue is back, however busy the computer is.
  Future<void> restored() async {
    for (var i = 0; playback.played.isEmpty && i < 200; i++) {
      await settle(50);
    }
    await settle();
  }

  File fileFor(String id) =>
      File('${root.path}/$id/${QueueStateStore.fileName}');

  setUp(() {
    root = Directory.systemTemp.createTempSync('flumael_queue_');
    playback = _Playback();
    service = _LoggingService();
    store = _CountingStore(root);
    own = 'plex-1';
    factories = 0;
  });

  tearDown(() {
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('QueueSnapshot', () {
    test('round-trips through JSON', () {
      final snap = QueueSnapshot(
        serverId: 'plex-1',
        tracks: [_song('a'), _song('b')],
        index: 1,
        position: const Duration(seconds: 42),
        shuffle: true,
        repeat: TrackRepeatMode.all,
        ranks: const [1, 0],
        source: const QueueSource.mix(
          id: 'daily',
          name: 'Daily',
          serverId: 'plex-1',
        ),
      );
      final back = QueueSnapshot.fromJson(
        jsonDecode(jsonEncode(snap.toJson())),
      );
      expect(back, snap);
    });

    test('a torn, foreign-version or empty file is no snapshot', () {
      expect(QueueSnapshot.fromJson('nope'), isNull);
      expect(QueueSnapshot.fromJson({'v': 99}), isNull);
      expect(
        QueueSnapshot.fromJson({
          'v': QueueSnapshot.version,
          'serverId': 'x',
          'tracks': <Object>[],
        }),
        isNull,
      );
    });

    test('a queue saved without its starting order loads all the same', () {
      final json = QueueSnapshot(
        serverId: 'plex-1',
        tracks: [_song('a'), _song('b')],
        index: 1,
        shuffle: true,
        ranks: const [1, 0],
      ).toJson()..remove('ranks');
      QueueSnapshot? read(Object? ranks) => QueueSnapshot.fromJson(
        jsonDecode(jsonEncode({...json, 'ranks': ?ranks})),
      );
      expect(read(null)!.tracks, hasLength(2));
      expect(read(null)!.ranks, isNull);
      expect(read([1, 0])!.ranks, [1, 0]);
      // One that does not fit is no order.
      expect(read([0])!.ranks, isNull);
      expect(read([0, 'x'])!.ranks, isNull);
      expect(read('x')!.tracks, hasLength(2));
    });

    test('the starting order is cut with the queue', () {
      final snap = QueueSnapshot.windowed(
        serverId: 'plex-1',
        tracks: [for (var i = 0; i < 10; i++) _song('t$i')],
        ranks: [for (var i = 0; i < 10; i++) 9 - i],
        index: 9,
        cap: 3,
      );
      expect(snap.tracks.map((t) => t.id), ['t7', 't8', 't9']);
      expect(snap.ranks, [2, 1, 0]);
    });

    test('a long queue keeps a window around the current entry', () {
      final tracks = [for (var i = 0; i < 3000; i++) _song('t$i')];
      final snap = QueueSnapshot.windowed(
        serverId: 'plex-1',
        tracks: tracks,
        index: 2000,
      );
      expect(snap.tracks, hasLength(QueueSnapshot.maxTracks));
      expect(snap.tracks[snap.index].id, 't2000');
      // A tenth of the room before it, the rest after.
      expect(snap.index, QueueSnapshot.maxTracks ~/ 10);
      // Near the end the window slides back, the current entry still in.
      final end = QueueSnapshot.windowed(
        serverId: 'plex-1',
        tracks: tracks,
        index: 2999,
      );
      expect(end.tracks.last.id, 't2999');
      expect(end.tracks[end.index].id, 't2999');
      final start = QueueSnapshot.windowed(
        serverId: 'plex-1',
        tracks: tracks,
        index: 3,
      );
      expect(start.tracks.first.id, 't0');
      expect(start.index, 3);
    });
  });

  group('QueueStateStore', () {
    test(
      'writes atomically: overlapping saves leave the last, whole',
      () async {
        final s = QueueStateStore(
          dirFor: (id) async =>
              Directory('${root.path}/$id')..createSync(recursive: true),
        );
        await Future.wait([
          for (var i = 0; i < 20; i++)
            s.save(
              QueueSnapshot(
                serverId: 'plex-1',
                tracks: [_song('a'), _song('b')],
                index: 0,
                position: Duration(seconds: i),
              ),
            ),
        ]);
        final loaded = await s.load('plex-1');
        expect(loaded!.position, const Duration(seconds: 19));
        expect(
          Directory(
            '${root.path}/plex-1',
          ).listSync().map((e) => e.path.split('/').last),
          [QueueStateStore.fileName],
          reason: 'no temp file left behind',
        );
      },
    );

    test('a long queue goes through whole, and in order', () async {
      final s = QueueStateStore(
        dirFor: (id) async =>
            Directory('${root.path}/$id')..createSync(recursive: true),
      );
      QueueSnapshot of(int tracks, int at) => QueueSnapshot(
        serverId: 'plex-1',
        tracks: [for (var i = 0; i < tracks; i++) _song('t$i')],
        index: at,
        source: _album.on('plex-1'),
      );
      // The long one takes longer than the short one after it.
      unawaited(s.save(of(900, 1)));
      unawaited(s.save(of(2, 0)));
      expect(await s.load('plex-1'), of(2, 0));
      unawaited(s.save(of(2, 1)));
      unawaited(s.save(of(900, 700)));
      expect(await s.savePlace(of(900, 701)), isTrue);
      expect(await s.load('plex-1'), of(900, 701));
    });

    group('the place', () {
      late QueueStateStore s;
      final queue = QueueSnapshot(
        serverId: 'plex-1',
        tracks: [_song('a'), _song('b')],
        index: 0,
        position: const Duration(seconds: 5),
      );
      final later = QueueSnapshot(
        serverId: 'plex-1',
        tracks: queue.tracks,
        index: 1,
        position: const Duration(seconds: 90),
        shuffle: true,
        repeat: TrackRepeatMode.all,
      );
      File placeFile() =>
          File('${root.path}/plex-1/${QueueStateStore.placeFileName}');
      QueueStateStore open() => QueueStateStore(
        dirFor: (id) async =>
            Directory('${root.path}/$id')..createSync(recursive: true),
      );
      setUp(() => s = open());

      test('comes back with its queue, on the next launch too', () async {
        await s.save(queue);
        final written = fileFor('plex-1').readAsStringSync();
        expect(await s.savePlace(later), isTrue);
        expect(fileFor('plex-1').readAsStringSync(), written);
        expect(placeFile().readAsStringSync(), isNot(contains('Song a')));
        expect(await open().load('plex-1'), later);
      });

      test('is never put into another queue', () async {
        await s.save(queue);
        await s.savePlace(later);
        final other = QueueSnapshot(
          serverId: 'plex-1',
          tracks: [_song('x'), _song('y')],
          index: 0,
        );
        await s.save(other);
        expect(await open().load('plex-1'), other);
      });

      test('a torn one leaves the queue at its own', () async {
        await s.save(queue);
        placeFile().writeAsStringSync('{"stamp":');
        expect(await open().load('plex-1'), queue);
      });

      test('a file from before is read, and saved whole next', () async {
        Directory('${root.path}/plex-1').createSync(recursive: true);
        fileFor('plex-1').writeAsStringSync(jsonEncode(queue.toJson()));
        placeFile().writeAsStringSync(jsonEncode(later.placeToJson()));
        expect(await s.load('plex-1'), queue);
        expect(await s.savePlace(later), isFalse);
      });

      test('goes with the queue', () async {
        await s.save(queue);
        await s.savePlace(later);
        await s.delete('plex-1');
        expect(placeFile().existsSync(), isFalse);
        expect(await s.savePlace(later), isFalse);
      });
    });

    test('a snapshot filed under another server is not served', () async {
      final s = QueueStateStore(
        dirFor: (id) async =>
            Directory('${root.path}/$id')..createSync(recursive: true),
      );
      await s.save(
        QueueSnapshot(serverId: 'plex-1', tracks: [_song('a')], index: 0),
      );
      Directory('${root.path}/jf-2').createSync();
      fileFor('plex-1').copySync(fileFor('jf-2').path);
      expect(await s.load('jf-2'), isNull);
    });
  });

  group('restore', () {
    Future<void> seed({String server = 'plex-1', QueueSource? source}) =>
        store.save(
          QueueSnapshot(
            serverId: server,
            tracks: [_song('a'), _song('b'), _song('c')],
            index: 1,
            position: const Duration(seconds: 73),
            shuffle: true,
            repeat: TrackRepeatMode.one,
            source: source,
          ),
        );

    test('rebuilds through the factory, paused, at index and position, '
        'asking the server for nothing', () async {
      await seed();
      store.saved.clear();
      container = make();
      container.read(queuePersistenceProvider);
      await restored();
      expect(factories, 1);
      final p = playback.played.single;
      expect(p.play, isFalse, reason: 'no autoplay');
      expect(p.index, 1);
      expect(p.at, const Duration(seconds: 73));
      expect(p.tracks.map((t) => t.itemId), ['a', 'b', 'c']);
      expect(p.tracks.map((t) => t.serverId).toSet(), {'plex-1'});
      // The downloaded track plays from disk; the others get a URL built
      // locally — nothing else reaches the service.
      expect(p.tracks[1].mediaId, '/songs/b');
      expect(service.calls, ['getStreamUrl', 'getStreamUrl']);
      expect(playback.shuffleFlag, isTrue);
      expect(playback.repeat, TrackRepeatMode.one);
      // The restore itself does not rewrite what it just read.
      await settle();
      expect(store.saved, isEmpty);
    });

    test(
      'says once where it was left, and keeps where a paused seek goes',
      () async {
        await seed();
        container = make();
        final persistence = container.read(queuePersistenceProvider);
        await restored();
        expect(persistence.takeLeft(), (
          id: '/songs/b',
          position: const Duration(seconds: 73),
        ));
        expect(persistence.takeLeft(), isNull);
        playback
          ..position = const Duration(seconds: 12)
          ..seeks.add(null);
        await settle();
        expect((await store.load('plex-1'))!.position.inSeconds, 12);
      },
    );

    test('a track that is gone does not take the queue with it', () async {
      await seed();
      service.gone = {'a'};
      container = make();
      container.read(queuePersistenceProvider);
      await restored();
      final p = playback.played.single;
      expect(p.tracks.map((t) => t.itemId), ['b', 'c']);
      expect((p.index, p.at), (0, const Duration(seconds: 73)));
    });

    test('brings back what it was started from, on its server', () async {
      await seed(source: _album);
      container = make();
      container.read(queuePersistenceProvider);
      await restored();
      expect(container.read(queueSourceProvider), _album.on('plex-1'));
    });

    test('finds the artists and albums of an indexed library where they are '
        'now', () async {
      await seed(
        source: QueueSource.of(
          const MediaEntity(
            id: 'al-a',
            name: 'Album',
            type: MediaItemType.album,
          ),
        ),
      );
      store.saved.clear();
      service = _IndexedService();
      container = make();
      container.read(queuePersistenceProvider);
      await restored();
      final p = playback.played.single;
      expect(p.index, 1);
      expect(p.tracks.map((t) => t.track.albumId), ['new-a', 'new-b', 'new-c']);
      expect(p.tracks.map((t) => t.track.artistId).toSet(), {'new-artist'});
      final source = container.read(queueSourceProvider)!;
      expect((source.id, source.name), ('new-a', 'Its name'));
      expect(source.serverId, 'plex-1');
    });

    test('a snapshot of another server is ignored', () async {
      await seed(server: 'jf-2');
      container = make();
      container.read(queuePersistenceProvider);
      await settle();
      expect(playback.played, isEmpty);
      expect(factories, 0);
    });

    test('a queue already playing is not replaced', () async {
      await seed();
      playback.load([_playable('x')], 0);
      container = make();
      container.read(queuePersistenceProvider);
      await settle();
      expect(playback.played, isEmpty);
    });

    test('a switch of server, with nothing playing, brings that server\'s '
        'queue', () async {
      await seed(server: 'jf-2');
      playback.load([_playable('x')], 0);
      container = make();
      container.read(queuePersistenceProvider);
      await settle();
      expect(playback.played, isEmpty);
      own = 'jf-2';
      container.invalidate(ownServerIdProvider);
      container.read(ownServerIdProvider);
      await settle();
      expect(playback.played.single.tracks.map((t) => t.serverId).toSet(), {
        'jf-2',
      });
    });

    test(
      'a restored, paused queue sends no start and logs no listen',
      () async {
        await seed();
        container = make();
        final listens = <PlayableTrack>[];
        final reporter = PlaybackReporter(
          current: playback.current.stream,
          position: const Stream.empty(),
          audible: playback.snapshot.stream.map((s) => s.playing).distinct(),
          intent: playback.intent.stream,
          ended: const Stream.empty(),
          isAudible: () => playback.snapshot.value.playing,
          isIntendedPlaying: () => playback.playWhenReady,
          serviceFor: (_) => service,
          volume: () => 100,
          onListen: (t, _, _, _) => listens.add(t),
        );
        container.read(queuePersistenceProvider);
        await settle();
        expect(playback.played, hasLength(1));
        reporter.dispose();
        expect(service.calls.where((c) => c == 'start'), isEmpty);
        expect(
          service.calls.where((c) => c.contains('reportPlayback')),
          isEmpty,
        );
        expect(listens, isEmpty);
      },
    );
  });

  group('saving', () {
    test('queue changes are debounced into one write', () async {
      container = make();
      container.read(queuePersistenceProvider);
      await settle(); // Nothing to restore: ready.
      final tracks = [_playable('a'), _playable('b'), _playable('c')];
      playback.load(tracks, 0);
      store.saved.clear();
      // Three edits in quick succession.
      playback.queue.add(tracks.sublist(0, 2));
      playback.queue.add(tracks);
      playback.snapshot.add(const PlaybackSnapshot(shuffle: true));
      await settle();
      expect(store.saved, hasLength(1));
      final saved = (await store.load('plex-1'))!;
      expect(saved.tracks.map((t) => t.id), ['a', 'b', 'c']);
      expect(saved.shuffle, isTrue);
    });

    test('the position is saved on pause and while playing', () async {
      container = make();
      container.read(queuePersistenceProvider);
      await settle();
      playback.load([_playable('a'), _playable('b')], 1);
      await settle();
      store.saved.clear();
      playback.playWhenReady = true;
      playback.position = const Duration(seconds: 30);
      await settle(260);
      expect(
        (await store.load('plex-1'))!.position,
        const Duration(seconds: 30),
      );
      playback.playWhenReady = false;
      playback.position = const Duration(seconds: 31);
      playback.intent.add(false);
      await settle(30);
      final saved = (await store.load('plex-1'))!;
      expect(saved.position, const Duration(seconds: 31));
      expect(saved.index, 1);
      expect(store.saved, isEmpty, reason: 'the queue did not change');
    });

    test('flush writes at once (exit)', () async {
      container = make();
      final p = container.read(queuePersistenceProvider);
      await settle();
      playback.load([_playable('a')], 0, at: const Duration(seconds: 5));
      await p.flush();
      expect(
        (await store.load('plex-1'))!.position,
        const Duration(seconds: 5),
      );
    });

    test('a long queue being written is waited for on exit', () async {
      container = make();
      final p = container.read(queuePersistenceProvider);
      await settle();
      playback.load([for (var i = 0; i < 600; i++) _playable('t$i')], 3);
      unawaited(p.flush());
      // Nothing new to write, but not on the disk yet.
      await p.flush();
      expect(fileFor('plex-1').existsSync(), isTrue);
      expect((await store.load('plex-1'))!.tracks, hasLength(600));
    });

    test('a write under way outlives what asked for it', () async {
      container = make();
      final p = container.read(queuePersistenceProvider);
      await settle();
      playback.load([for (var i = 0; i < 600; i++) _playable('t$i')], 3);
      unawaited(p.flush());
      container.dispose();
      expect((await store.load('plex-1'))!.index, 3);
    });

    test('what the queue was started from is saved with it', () async {
      container = make();
      final p = container.read(queuePersistenceProvider);
      await settle();
      playback.load([_playable('a')], 0);
      final source = container.read(queueSourceProvider.notifier);
      source.set(_album.on('plex-1'));
      await p.flush();
      expect((await store.load('plex-1'))!.source, _album.on('plex-1'));
      // Another server can have an item of the same id.
      source.set(_album.on('jf-2'));
      await p.flush();
      expect((await store.load('plex-1'))!.source, isNull);
    });

    test('the order before a shuffle is saved, and comes back', () async {
      container = make();
      final p = container.read(queuePersistenceProvider);
      await settle();
      // One entry is another server's, and is left out.
      playback
        ..startRanks = [2, 3, 0, 1]
        ..load([
          _playable('c'),
          _playable('x', server: 'old'),
          _playable('a'),
          _playable('b'),
        ], 0);
      await p.flush();
      expect((await store.load('plex-1'))!.ranks, [2, 0, 1]);
      container.dispose();

      playback = _Playback();
      container = make();
      container.read(queuePersistenceProvider);
      await settle();
      expect(playback.queue.value.map((t) => t.itemId), ['c', 'a', 'b']);
      // As the new entries are called, not the saved ones.
      expect(playback.startOrder, [
        for (final i in [1, 2, 0]) playback.queue.value[i].id,
      ]);
    });

    test('a room guest never writes', () async {
      container = make(inRoom: true);
      final p = container.read(queuePersistenceProvider);
      await settle();
      playback.load([_playable('a')], 0);
      await settle();
      await p.flush();
      expect(store.saved, isEmpty);
      expect(fileFor('plex-1').existsSync(), isFalse);
    });

    test('room tracks and other servers\' entries are never written', () async {
      container = make();
      final p = container.read(queuePersistenceProvider);
      await settle();
      final roomTrack = PlayableTrack(
        track: _song('host-1'),
        mediaId: 'http://host/stream/host-1',
        playSessionId: 'k1',
        playbackSource: 'Streaming',
        room: const RoomTrackRef(serverId: 'room-ns', key: 'k1'),
      );
      playback.load([roomTrack], 0);
      await p.flush();
      expect(store.saved, isEmpty);
      // A queue of the previous server, after a switch.
      playback.load([_playable('a', server: 'old')], 0);
      await p.flush();
      expect(store.saved, isEmpty);
      // Mixed: only the own server's entries, the index following.
      playback.load([
        _playable('x', server: 'old'),
        _playable('a'),
        _playable('b'),
      ], 2);
      await p.flush();
      final saved = (await store.load('plex-1'))!;
      expect(saved.tracks.map((t) => t.id), ['a', 'b']);
      expect(saved.index, 1);
    });

    test('nothing is written before the restore has run', () async {
      // The restore is still reading the snapshot: the empty or half-made
      // queue of these moments must not replace it.
      store.hold = Completer<void>();
      container = make();
      final p = container.read(queuePersistenceProvider);
      playback.load([_playable('a')], 0);
      await settle();
      await p.flush();
      expect(store.saved, isEmpty);
      expect(p.ready, isFalse);
      store.hold!.complete();
      await settle();
      expect(p.ready, isTrue);
    });
  });

  test('a server chosen while the queue of another is put back has its own '
      'put back', () async {
    for (final id in ['plex-1', 'plex-2']) {
      await store.save(
        QueueSnapshot(serverId: id, tracks: [_song('of-$id')], index: 0),
      );
    }
    final hold = store.hold = Completer<void>();
    container = make();
    container.read(queuePersistenceProvider);
    await settle();
    own = 'plex-2';
    container.invalidate(ownServerIdProvider);
    container.read(ownServerIdProvider);
    await settle();
    hold.complete();
    await restored();
    expect(
      [for (final p in playback.played) p.tracks.single.itemId],
      ['of-plex-2'],
    );
  });
}
