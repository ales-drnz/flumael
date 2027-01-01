import 'dart:async';
import 'dart:math' as math;

import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/player/audio/core/mpv_player.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/own_track_factory.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/providers/replaced_queue.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The service over a player with no engine: what it asks of it, and what
/// it makes of what the player says.

class _Streams implements PlayerStream {
  @override
  final duration = StreamController<Duration>.broadcast().stream;
  final estimated = StreamController<bool>.broadcast();
  final loading = StreamController<bool>.broadcast();
  final intent = StreamController<bool>.broadcast();
  final list = StreamController<Playlist>.broadcast();
  final errors = StreamController<PlayerError>.broadcast();
  final logs = StreamController<MpvLogEntry>.broadcast();
  final ends = StreamController<MpvFileEndedEvent>.broadcast(sync: true);
  final commands = StreamController<MediaSessionCommand>.broadcast();

  @override
  Stream<bool> get durationEstimated => estimated.stream;
  @override
  Stream<bool> get buffering => loading.stream;
  @override
  Stream<bool> get playWhenReady => intent.stream;
  @override
  Stream<Playlist> get playlist => list.stream;
  @override
  Stream<PlayerError> get error => errors.stream;
  @override
  Stream<MpvLogEntry> get internalLog => logs.stream;
  @override
  Stream<bool> get playing => const Stream.empty();
  @override
  Stream<bool> get pausedForCache => const Stream.empty();
  @override
  Stream<bool> get completed => const Stream.empty();
  @override
  Stream<MpvFileEndedEvent> get endFile => ends.stream;
  @override
  Stream<bool> get shuffle => const Stream.empty();
  @override
  Stream<Loop> get loop => const Stream.empty();
  @override
  Stream<double> get volume => const Stream.empty();
  @override
  Stream<MediaSessionCommand> get mediaSessionCommands => commands.stream;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Player implements Player {
  final calls = <String>[];
  SourceResolver? resolver;
  MediaSession? session;

  /// While set, `openAll` waits on it.
  Completer<void>? hold;

  /// While set, `add` waits on it.
  Completer<void>? holdAdd;

  /// While set, `stop` waits on it.
  Completer<void>? holdStop;

  @override
  PlayerState state = const PlayerState();
  @override
  final _Streams stream = _Streams();

  @override
  Future<void> setSourceResolver(
    SourceResolver? resolver, {
    Duration? timeout = const Duration(seconds: 15),
  }) async => this.resolver = resolver;

  @override
  Future<void> setMediaSession(MediaSession? session) async =>
      this.session = session;

  @override
  Future<void> openAll(List<Media> medias, {bool? play, int index = 0}) async {
    calls.add('openAll ${medias.length}');
    await hold?.future;
  }

  @override
  Future<void> seek(
    Duration position, {
    bool relative = false,
    bool exact = false,
  }) async => calls.add('seek ${position.inSeconds}');

  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> stop({bool keepPlaylist = false}) async {
    calls.add('stop');
    await holdStop?.future;
  }

  @override
  Future<bool> next({bool force = false}) async {
    calls.add('next');
    return true;
  }

  @override
  Future<void> remove(int index) async => calls.add('remove $index');
  @override
  Future<void> setRawProperty(String name, String value) async {}
  @override
  Future<void> add(Media media) async {
    calls.add('add ${media.uri}');
    await holdAdd?.future;
  }

  @override
  Future<void> move(int from, int to) async => calls.add('move $from $to');
  @override
  Future<void> jump(int index, {bool? play}) async => calls.add('jump $index');
  @override
  Future<void> setShuffle(bool shuffle) async {
    calls.add('shuffle $shuffle');
    state = state.copyWith(shuffle: shuffle);
  }

  @override
  Future<void> insert(int index, Media media) async =>
      calls.add('insert $index ${media.uri}');

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// One that keeps a playlist as mpv does: a command takes a moment, and the
/// word of it comes later still.
class _Engine extends _Player {
  var _items = <(int, Media)>[];
  int _playing = -1;
  int _made = 0;

  List<String> get uris => [for (final (_, m) in _items) m.uri];
  int get index => _items.indexWhere((e) => e.$1 == _playing);

  Future<void> _do(void Function() change) async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    change();
    final list = Playlist([for (final (_, m) in _items) m], index: index);
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 2), () {
        state = state.copyWith(playlist: list);
        stream.list.add(list);
      }),
    );
  }

  (int, Media) _entry(Media media) => (_made++, media);

  @override
  Future<void> openAll(List<Media> medias, {bool? play, int index = 0}) =>
      _do(() {
        _items = [for (final m in medias) _entry(m)];
        _playing = _items[index].$1;
      });

  /// The system's Stop: the command, and an empty playlist.
  Future<void> systemStop() {
    stream.commands.add(MediaSessionCommand.stop);
    return _do(() => _items = []);
  }

  @override
  Future<void> remove(int index) => _do(() {
    RangeError.checkValidIndex(index, _items);
    expect(_items[index].$1, isNot(_playing), reason: 'the one playing');
    _items.removeAt(index);
  });

  @override
  Future<void> add(Media media) => _do(() => _items.add(_entry(media)));

  @override
  Future<void> insert(int index, Media media) =>
      _do(() => _items.insert(index, _entry(media)));

  @override
  Future<void> move(int from, int to) => _do(() {
    final entry = _items.removeAt(from);
    _items.insert(to > from ? to - 1 : to, entry);
  });

  @override
  Future<void> setShuffle(bool shuffle) => _do(() {
    state = state.copyWith(shuffle: shuffle);
    _items = shuffle
        ? _items.reversed.toList()
        : (_items..sort((a, b) => a.$1.compareTo(b.$1)));
  });
}

PlayableTrack _track(String id, {int? ticks}) => PlayableTrack(
  track: MediaEntity(
    id: id,
    name: id,
    type: MediaItemType.song,
    durationTicks: ticks,
  ),
  mediaId: id,
  playSessionId: id,
  playbackSource: 'Streaming',
);

void main() {
  late _Player player;
  late PlaybackService service;

  setUp(() async {
    ErrorReporter.resetForTest();
    player = _Player();
    service = PlaybackService.withEngine(MpvPlayer.withPlayer(player));
    await service.attach();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  /// mpv on the entry [index] of the service's queue.
  void at(int index) => player.state = player.state.copyWith(
    playlist: Playlist([
      for (final t in service.queue.value) Media(t.id),
    ], index: index),
  );

  test('the media session has the name of the app', () {
    expect(player.session!.appName, 'Flumael');
    expect(player.session!.desktopEntry, 'io.github.ales_drnz.flumael');
  });

  group('the source resolver', () {
    const marker = 'plex-transcode://s1';
    SourceResolveRequest request(String uri, {bool isRetry = false}) =>
        SourceResolveRequest(
          media: Media(uri),
          uri: isRetry ? 'http://plex/old' : uri,
          isRetry: isRetry,
        );

    test('turns a marker into its stream, and leaves the rest', () async {
      final asked = <(String, bool)>[];
      service.setStreamResolver((url, {required isRetry}) async {
        asked.add((url, isRetry));
        return url == marker ? 'http://plex/start' : null;
      });
      expect(await player.resolver!(request('/music/a.flac')), isNull);
      expect(await player.resolver!(request(marker)), 'http://plex/start');
      await player.resolver!(request(marker, isRetry: true));
      expect(asked, [
        ('/music/a.flac', false),
        (marker, false),
        (marker, true),
      ]);
    });

    test('says a server out of reach in words the player waits for', () async {
      service.setStreamResolver(
        (url, {required isRetry}) async => throw const PlexException(
          'no route',
          type: PlexErrorType.connection,
        ),
      );
      await expectLater(
        player.resolver!(request(marker)),
        throwsA(isA<TimeoutException>()),
      );
    });

    test('reports a marker nobody knows', () async {
      service.setStreamResolver((url, {required isRetry}) async => null);
      expect(await player.resolver!(request(marker)), isNull);
      expect(ErrorReporter.recent, hasLength(1));
    });
  });

  group('a queue from a position', () {
    test('seeks as soon as it is loaded, with no wait for a length', () async {
      await service.playQueue(
        [_track('a'), _track('b')],
        index: 1,
        play: false,
        at: const Duration(seconds: 42),
      );
      expect(player.calls, ['openAll 2', 'seek 42']);
    });

    test('does not move the queue that replaced it', () async {
      player.hold = Completer<void>();
      final first = service.playQueue([
        _track('a'),
      ], at: const Duration(seconds: 42));
      final second = service.playQueue([_track('b')]);
      player.hold!.complete();
      await (first, second).wait;
      expect(player.calls, ['openAll 1', 'openAll 1']);
    });
  });

  group("the system's Stop", () {
    setUp(() async {
      await service.playQueue([_track('a'), _track('b'), _track('c')]);
      at(1);
      player.stream.list.add(player.state.playback.playlist);
      await settle();
      player
        ..state = player.state.copyWith(position: const Duration(seconds: 42))
        ..calls.clear();
    });

    /// What mpv_audio_kit does with it: the command, and an empty playlist.
    Future<void> stop({bool settled = true}) async {
      player.stream.commands.add(MediaSessionCommand.stop);
      await settle();
      player.state = player.state.copyWith(
        playlist: const Playlist([], index: -1),
        position: Duration.zero,
      );
      player.stream.list.add(player.state.playback.playlist);
      if (settled) await settle();
    }

    test('is a pause: the queue is back, where it was', () async {
      await stop();
      await settle();
      expect(service.queue.value.map((t) => t.id), ['a', 'b', 'c']);
      expect(service.current.value?.id, 'b');
      expect(player.calls, ['openAll 3', 'seek 42']);
      expect(service.position, const Duration(seconds: 42));
    });

    test('and a play right after goes on from there', () async {
      final stopped = stop(settled: false);
      await settle();
      await service.play();
      await stopped;
      expect(player.calls, ['openAll 3', 'seek 42', 'play']);
    });

    test('a jump while paused starts from the beginning', () async {
      await stop();
      await settle();
      expect(service.position, const Duration(seconds: 42));
      await service.skipToIndex(2);
      expect(service.position, Duration.zero);
    });

    test('and so does the next track, once the queue is back', () async {
      at(0);
      player.stream.intent.add(true);
      await settle();
      final stopped = stop(settled: false);
      await settle();
      final skipped = service.skipToNext();
      await (stopped, skipped).wait;
      expect(player.calls, ['openAll 3', 'seek 42', 'next']);
      expect(service.position, Duration.zero);
    });

    test('"previous" goes back to the start of the track', () async {
      await stop();
      await settle();
      expect(service.previousRestarts, isTrue);
      await service.skipToPrevious();
      expect(player.calls.last, 'seek 0');
      expect(service.position, Duration.zero);
    });

    test('gives way to a queue started meanwhile', () async {
      player.stream.commands.add(MediaSessionCommand.stop);
      await settle();
      await service.playQueue([_track('x')]);
      player.stream.list.add(const Playlist([], index: -1));
      await settle();
      expect(player.calls, ['openAll 1']);
      expect(service.queue.value.map((t) => t.id), ['x']);
    });
  });

  test('an add stops when another queue takes its place', () async {
    await service.playQueue([_track('a')]);
    player.calls.clear();
    final held = player.holdAdd = Completer<void>();
    final adding = service.addAllToQueue([_track('b'), _track('c')]);
    await settle();
    final playing = service.playQueue([_track('x')]);
    held.complete();
    await (adding, playing).wait;
    expect(player.calls, ['add b', 'openAll 1']);
    expect(service.queue.value.map((t) => t.id), ['x']);
  });

  test('a clear gives way to a queue started while it stops', () async {
    await service.playQueue([_track('a'), _track('b')]);
    final held = player.holdStop = Completer<void>();
    final clearing = service.clear();
    await settle();
    final playing = service.playQueue([_track('x')]);
    held.complete();
    await (clearing, playing).wait;
    expect(service.queue.value.map((t) => t.id), ['x']);
    expect(service.current.value?.id, 'x');
  });

  group('an edit while the player is busy with another', () {
    late _Engine engine;
    late PlaybackService service;

    List<String> ids() => [for (final t in service.queue.value) t.id];

    /// Lets every command and its word come through.
    Future<void> quiet() =>
        Future<void>.delayed(const Duration(milliseconds: 60));

    Future<void> start(String tracks, {int index = 0}) async {
      await service.playQueue([
        for (final id in tracks.split('')) _track(id),
      ], index: index);
      await quiet();
    }

    /// The queue shown is the player's, on the same entry.
    void expectSame(String playing) {
      expect(engine.uris, ids());
      expect(engine.uris[engine.index], playing);
      expect(service.currentIndex, engine.index);
    }

    setUp(() async {
      engine = _Engine();
      service = PlaybackService.withEngine(MpvPlayer.withPlayer(engine));
      await service.attach();
    });

    test('an add after a shuffle', () async {
      await start('abcd');
      final shuffled = service.setShuffle(true);
      final added = service.addAllToQueue([_track('z')]);
      expect(ids(), ['a', 'b', 'c', 'd', 'z'], reason: 'at once');
      await (shuffled, added).wait;
      await quiet();
      expectSame('a');
      expect(ids()..sort(), ['a', 'b', 'c', 'd', 'z']);
    });

    for (final wait in [0, 2]) {
      test('a removal after a shuffle, $wait ms on', () async {
        await start('abcd');
        final shuffled = service.setShuffle(true);
        await Future<void>.delayed(Duration(milliseconds: wait));
        final removed = service.removeQueueItem(ids().indexOf('b'));
        expect(ids(), isNot(contains('b')), reason: 'at once');
        await (shuffled, removed).wait;
        await quiet();
        expectSame('a');
        expect(ids()..sort(), ['a', 'c', 'd']);
      });
    }

    test('what follows cleared after a shuffle', () async {
      await start('abcd', index: 1);
      final shuffled = service.setShuffle(true);
      final cleared = service.clearUpcoming();
      await (shuffled, cleared).wait;
      await quiet();
      expectSame('b');
      expect(ids()..sort(), ['a', 'b']);
    });

    test('one put next while shuffle is undone', () async {
      await start('abcd', index: 1);
      await service.setShuffle(true);
      await quiet();
      final undone = service.setShuffle(false);
      final put = service.playAllNext([_track('n')]);
      await (undone, put).wait;
      await quiet();
      expectSame('b');
      expect(ids(), ['a', 'b', 'n', 'c', 'd']);
    });

    test('a track queued twice keeps the copy playing', () async {
      await start('abac', index: 2);
      final shuffled = service.setShuffle(true);
      final removed = service.removeQueueItem(0);
      await (shuffled, removed).wait;
      await quiet();
      expectSame('a');
      expect(ids()..sort(), ['a', 'b', 'c']);
    });

    test('any run of them leaves the queue and the player alike', () async {
      for (var seed = 0; seed < 40; seed++) {
        final draw = math.Random(seed);
        await start('abcab', index: draw.nextInt(5));
        final playing = service.current.value!.id;
        final edits = <Future<void>>[];
        for (var i = 0; i < 8; i++) {
          final length = ids().length;
          final track = _track('xyzab'[draw.nextInt(5)]);
          edits.add(switch (draw.nextInt(7)) {
            0 => service.setShuffle(true),
            1 => service.setShuffle(false),
            2 => service.addAllToQueue([track]),
            3 => service.playAllNext([track, _track('n')]),
            4 => service.clearUpcoming(),
            5 => service.removeQueueItem(draw.nextInt(length)),
            _ => service.moveQueueItem(
              draw.nextInt(length),
              draw.nextInt(length + 1),
            ),
          });
          if (draw.nextBool()) {
            await Future<void>.delayed(Duration(milliseconds: draw.nextInt(4)));
          }
        }
        await edits.wait;
        await quiet();
        expect(engine.uris, ids(), reason: 'seed $seed');
        expect(engine.uris[engine.index], playing, reason: 'seed $seed');
        expect(service.currentIndex, engine.index, reason: 'seed $seed');
      }
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('one made while a stopped queue comes back is made once', () async {
      await start('abcd');
      final stopped = engine.systemStop();
      await Future<void>.delayed(Duration.zero);
      final removed = service.removeQueueItem(1);
      final added = service.addAllToQueue([_track('z')]);
      await (stopped, removed, added).wait;
      await quiet();
      expect(ids(), ['a', 'c', 'd', 'z']);
      expectSame('a');
    });
  });

  group('shuffle off', () {
    List<String> ids() => [for (final t in service.queue.value) t.id];

    setUp(() async {
      await service.playQueue(
        [
          for (final id in ['c', 'a', 'd', 'b']) _track(id),
        ],
        startOrder: ['a', 'b', 'c', 'd'],
      );
      player.state = player.state.copyWith(shuffle: true);
      at(0);
      player.calls.clear();
    });

    /// The player's playlist after its moves.
    List<String> moved(List<String> list) {
      final out = [...list];
      for (final call in player.calls) {
        final [name, ...at] = call.split(' ');
        if (name == 'move') {
          final [from, to] = at.map(int.parse).toList();
          out.insert(to > from ? to - 1 : to, out.removeAt(from));
        }
      }
      return out;
    }

    test('puts back a queue that was started shuffled', () async {
      await service.setShuffle(false);
      expect(ids(), ['a', 'b', 'c', 'd']);
      expect(moved(['c', 'a', 'd', 'b']), ids());
      expect(service.current.value?.id, 'c');
      await settle();
      expect(service.snapshot.value.queueIndex, 2);
      expect(service.startOrder, isNull);
    });

    test('has what was added since in its place', () async {
      await service.addAllToQueue([_track('e')]);
      await service.playAllNext([_track('n')]);
      await service.removeQueueItem(2);
      final before = ids();
      player.calls.clear();
      await service.setShuffle(false);
      expect(ids(), ['b', 'c', 'n', 'd', 'e']);
      expect(moved(before), ids());
    });

    test('knows the places again from their ranks', () {
      final ranks = service.startRanks!;
      expect(ranks, [2, 0, 3, 1]);
      expect(PlaybackService.orderOf(service.queue.value, ranks), [
        'a',
        'b',
        'c',
        'd',
      ]);
      expect(PlaybackService.orderOf(service.queue.value, [0]), isNull);
    });

    test('leaves a queue with no order of its own as it is', () async {
      await service.playQueue([_track('z'), _track('y')]);
      player.calls.clear();
      await service.setShuffle(false);
      expect(ids(), ['z', 'y']);
      expect(player.calls.where((c) => c.startsWith('move')), isEmpty);
    });
  });

  group('a track queued twice', () {
    setUp(() async {
      await service.playQueue([
        for (final id in ['a', 'b', 'a', 'c']) _track(id),
      ]);
      at(2);
      player.stream.intent.add(true);
      await settle();
      player.calls.clear();
    });

    test('is found where mpv is', () {
      expect(service.snapshot.value.queueIndex, 2);
      expect(service.snapshot.value.hasNext, isTrue);
    });

    test('keeps the one playing when what follows is cleared', () async {
      await service.clearUpcoming();
      expect(service.queue.value.map((t) => t.id), ['a', 'b', 'a']);
      expect(player.calls, ['remove 3']);
    });

    test('takes back what was cleared, where it was', () async {
      final gone = service.queue.value.sublist(3);
      await service.clearUpcoming();
      await service.restoreToQueue(gone, at: 3, after: 'a');
      expect(service.queue.value.map((t) => t.id), ['a', 'b', 'a', 'c']);
      expect(player.calls, ['remove 3', 'add c']);
    });

    test('takes back a removed one after the track has changed', () async {
      await service.addAllToQueue([_track('d')]);
      player.calls.clear();
      final gone = service.queue.value[3];
      await service.removeQueueItem(3);
      // On the one that came next: what was removed plays after it.
      at(3);
      player.stream.list.add(player.state.playback.playlist);
      await settle();
      await service.restoreToQueue([gone], at: 3, after: 'a');
      expect(service.queue.value.map((t) => t.id), ['a', 'b', 'a', 'd', 'c']);
      expect(player.calls, ['remove 3', 'add c']);
      expect(service.snapshot.value.hasNext, isTrue);
    });

    test('takes back all of a cleared queue, in order', () async {
      await service.addAllToQueue([_track('d')]);
      final gone = service.queue.value.sublist(3);
      await service.clearUpcoming();
      player.calls.clear();
      await service.restoreToQueue(gone, at: 3, after: 'a');
      expect(service.queue.value.map((t) => t.id), ['a', 'b', 'a', 'c', 'd']);
      expect(player.calls, ['add c', 'add d']);
    });

    test('finds the place again in a queue that moved', () async {
      final gone = service.queue.value[3];
      await service.removeQueueItem(3);
      await service.playQueue([
        for (final id in ['z', 'b', 'a', 'x', 'y']) _track(id),
      ]);
      at(0);
      player.calls.clear();
      await service.restoreToQueue([gone], at: 5, after: 'x');
      expect(player.calls, ['insert 4 c']);
    });

    test('a queue replaced since takes nothing back', () async {
      await service.restoreToQueue([_track('x')], at: 9, after: 'gone');
      expect(player.calls, isEmpty);
    });

    test('has the next ones put after the one playing', () async {
      await service.playAllNext([_track('x'), _track('y')]);
      expect(service.queue.value.map((t) => t.id), [
        'a',
        'b',
        'a',
        'x',
        'y',
        'c',
      ]);
      expect(player.calls, ['insert 3 x', 'insert 4 y']);
    });
  });

  test('buffering leaves playback wanted', () async {
    player.state = player.state.copyWith(
      playing: false,
      playWhenReady: true,
      buffering: true,
    );
    player.stream.intent.add(true);
    await settle();
    expect(service.snapshot.value.playing, isFalse);
    expect(service.snapshot.value.playWhenReady, isTrue);
  });

  group('a track with no length', () {
    const length = Duration(minutes: 3);

    Future<void> loaded({required bool estimated}) async {
      player.state = player.state.copyWith(
        duration: length,
        durationEstimated: estimated,
      );
      player.stream.estimated.add(estimated);
      await settle();
    }

    setUp(() async {
      await service.playQueue([_track('a'), _track('b')]);
      at(0);
    });

    test('shows an estimate without taking it for its own', () async {
      await loaded(estimated: true);
      final track = service.queue.value.first;
      expect(track.duration, length);
      expect(track.track.durationTicks, isNull);
    });

    test('takes the real one', () async {
      await loaded(estimated: false);
      expect(
        service.queue.value.first.track.durationTicks,
        length.inMicroseconds * 10,
      );
    });

    test('takes nothing while the next one opens', () async {
      player.state = player.state.copyWith(buffering: true);
      await loaded(estimated: false);
      expect(service.queue.value.first.duration, isNull);
    });
  });

  group('errors of the engine', () {
    const failed = EndFileError(
      reason: MpvEndFileReason.error,
      code: -13,
      message: 'loading failed',
    );

    test('never start music that is paused', () async {
      player.stream.errors.add(failed);
      await settle();
      expect(player.calls, isEmpty);
    });

    test('what silences a track is reported, once', () async {
      player.stream.errors
        ..add(failed)
        ..add(failed)
        ..add(
          const LogError(
            prefix: 'mpv_audio_kit',
            level: LogLevel.error,
            text: 'No audio device could be opened',
          ),
        )
        ..add(
          const NetworkError(
            cause: NetworkCause.network,
            attempt: 9,
            givenUp: true,
          ),
        );
      await settle();
      expect(ErrorReporter.recent, hasLength(3));
    });

    test('a track that ends with a part never heard is', () async {
      MpvFileEndedEvent end(int skipped, [MpvEndFileReason? why]) =>
          MpvFileEndedEvent(
            reason: why ?? MpvEndFileReason.eof,
            error: 0,
            readError: false,
            skippedSegments: skipped,
          );
      player.stream.ends
        ..add(end(0))
        ..add(end(3, MpvEndFileReason.stop));
      await settle();
      expect(ErrorReporter.recent, isEmpty);
      player.stream.ends.add(end(23));
      await settle();
      expect(ErrorReporter.recent.single.message, contains('skipped: 23'));
    });

    test('an attempt that another follows is not', () async {
      player.stream.errors
        ..add(const NetworkError(cause: NetworkCause.network, attempt: 1))
        ..add(
          const LogError(
            prefix: 'ffmpeg',
            level: LogLevel.error,
            text: 'Header missing',
          ),
        );
      await settle();
      expect(ErrorReporter.recent, isEmpty);
    });

    test('a resolver that failed is', () async {
      player.stream.logs.add(
        const MpvLogEntry(
          prefix: 'mpv_audio_kit',
          level: LogLevel.warn,
          text: 'Source resolver threw for on_load: TimeoutException',
        ),
      );
      await settle();
      expect(ErrorReporter.recent, hasLength(1));
    });
  });

  group('the controller over it', () {
    late ProviderContainer container;
    late PlayerController controller;

    /// While set, the tracks of a queue wait on it to be built.
    Completer<void>? holdBuild;
    final album = QueueSource.of(
      const MediaEntity(id: 'al', name: 'Album', type: MediaItemType.album),
    )!;

    MediaEntity song(String id) =>
        MediaEntity(id: id, name: id, type: MediaItemType.song);

    setUp(() async {
      holdBuild = null;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackServiceProvider.overrideWithValue(service),
          ownServerIdProvider.overrideWithValue('srv'),
          currentServerIdProvider.overrideWithValue('srv'),
          ownMusicServiceProvider.overrideWithValue(NullMusicService()),
          ownTrackFactoryProvider.overrideWithValue(
            () async => PlayableTrackFactory(
              service: NullMusicService(),
              serverId: 'srv',
              wifiQuality: AudioQuality.max,
              mobileQuality: AudioQuality.max,
              transcodingBitrate: TranscodingBitrate.kb256,
              transcodingCodec: AudioCodec.aac,
              isMobile: false,
              isDownloaded: (_) async {
                await holdBuild?.future;
                return true;
              },
              localPath: (id) async => '/songs/$id',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(playerControllerProvider, (_, _) {});
      controller = container.read(playerControllerProvider.notifier);
    });

    List<String> ids() => [for (final t in service.queue.value) t.itemId];

    test('starts only the last thing tapped', () async {
      final held = holdBuild = Completer<void>();
      final slow = controller.playAlbum([song('a'), song('b')], from: album);
      final track = controller.playTrack(song('c'));
      await settle();
      holdBuild = null;
      await controller.shufflePlay([song('d')]);
      held.complete();
      await (slow, track).wait;
      expect(ids(), ['d']);
      expect(service.current.value?.itemId, 'd');
      expect(container.read(queueSourceProvider), isNull);
    });

    test('a list fetched for a tap gives way to a later one', () async {
      final ask = controller.askToPlay();
      await controller.playAlbum([song('b')]);
      expect(controller.isLastAsk(ask), isFalse);
      await controller.playAlbum([song('a')], ask: ask);
      expect(ids(), ['b']);
    });

    test('an album started shuffled goes back in its order', () async {
      final songs = [for (final id in 'abcdefgh'.split('')) song(id)];
      await controller.shufflePlay(songs, from: album);
      expect(ids()..sort(), [for (final s in songs) s.id]);
      final playing = service.current.value!.itemId;
      at(0);
      await service.setShuffle(false);
      expect(ids(), [for (final s in songs) s.id]);
      expect(service.current.value!.itemId, playing);
      // Songs drawn from a whole library have no order to go back to.
      await controller.shufflePlay(songs, unordered: true);
      expect(service.startOrder, isNull);
    });

    test('a song played from its menu comes next, and the rest after '
        'it', () async {
      await controller.playAlbum([for (final id in 'abc'.split('')) song(id)]);
      at(0);
      player.calls.clear();
      await controller.playTrack(song('x'));
      expect(ids(), ['a', 'x', 'b', 'c']);
      expect(player.calls, containsAllInOrder(['jump 1', 'play']));
      expect(player.calls.where((c) => c.startsWith('open')), isEmpty);
      // One that was still to come moves up: it is not heard twice.
      at(1);
      service.current.add(service.queue.value[1]);
      await controller.playTrack(song('c'));
      expect(ids(), ['a', 'x', 'c', 'b']);
      expect(service.handMade, isFalse);
    });

    test('a song played with nothing queued is the queue', () async {
      await controller.playTrack(song('x'));
      expect(ids(), ['x']);
    });

    group('a queue made by hand', () {
      Future<void> make() async {
        await controller.playAlbum([
          for (final id in 'ab'.split('')) song(id),
        ], from: album);
        at(0);
        await controller.addAllToQueue([song('c')]);
      }

      ReplacedQueue? replaced() => container.read(replacedQueueProvider);

      test('can be put back where it was', () async {
        await make();
        player.state = player.state.copyWith(
          position: const Duration(seconds: 42),
        );
        await controller.playAlbum([song('z')]);
        final queue = replaced()!;
        expect(ids(), ['z']);
        player.calls.clear();
        await controller.putBackQueue(queue);
        expect(ids(), ['a', 'b', 'c']);
        expect(service.current.value!.itemId, 'a');
        expect(player.calls, contains('seek 42'));
        expect(container.read(queueSourceProvider), album.on('srv'));
        expect(service.handMade, isTrue);
      });

      test('is said also when it was only put in another order', () async {
        await controller.playAlbum([
          for (final id in 'abc'.split('')) song(id),
        ]);
        at(0);
        await controller.moveQueueItem(2, 1);
        await controller.playAlbum([song('z')]);
        expect(replaced(), isNotNull);
      });

      test('is nothing to put back once it is over', () async {
        await make();
        at(2);
        service.current.add(service.queue.value[2]);
        await settle();
        await controller.playAlbum([song('z')]);
        expect(replaced(), isNull);
      });

      test('one only started from an album is not said', () async {
        await controller.playAlbum([song('a'), song('b')]);
        at(0);
        await controller.playAlbum([song('z')]);
        expect(replaced(), isNull);
      });
    });

    test('takes back the copy it added, never the one playing', () async {
      await controller.playAlbum([song('a'), song('b')]);
      at(0);
      await controller.addAllToQueue([song('a')]);
      expect(ids(), ['a', 'b', 'a']);
      await controller.removeAdded(['a']);
      expect(ids(), ['a', 'b']);
      expect(player.calls.last, 'remove 2');
      await controller.removeAdded(['a']);
      await controller.removeAdded(['gone']);
      expect(ids(), ['a', 'b']);
    });

    test('puts songs after one to come, and takes back those alone', () async {
      await controller.playAlbum([for (final id in 'abcd'.split('')) song(id)]);
      at(0);
      final b = service.queue.value[1].id;
      final more = [song('x'), song('c')];
      await controller.playAllNext(more, after: b);
      expect(ids(), ['a', 'b', 'x', 'c', 'c', 'd']);
      await controller.removeAdded(['x', 'c'], after: b);
      expect(ids(), ['a', 'b', 'c', 'd']);
      // Behind what plays by now, they come right after it.
      at(2);
      service.current.add(service.queue.value[2]);
      await controller.playAllNext([song('x')], after: b);
      expect(ids(), ['a', 'b', 'c', 'x', 'd']);
    });

    test('takes out an entry wherever the queue has gone since', () async {
      await controller.playAlbum([for (final id in 'abcd'.split('')) song(id)]);
      String entry(int i) => service.queue.value[i].id;
      final [a, b, c, d] = [for (var i = 0; i < 4; i++) entry(i)];
      at(0);
      await controller.removeUpcoming(b, at: 1);
      expect(ids(), ['a', 'c', 'd']);
      // One before it has gone: not what stands there now.
      await controller.removeUpcoming(c, at: 2);
      expect(ids(), ['a', 'd']);
      await controller.removeUpcoming(c, at: 1);
      expect(ids(), ['a', 'd']);
      at(1);
      await controller.removeUpcoming(a, at: 0);
      expect(ids(), ['a', 'd'], reason: 'already heard');
      at(0);
      player.calls.clear();
      await controller.removeUpcoming(a, at: 0);
      expect(player.calls, ['next'], reason: 'it has just started');
      expect(d, entry(1));
    });

    test(
      'knows what the queue came from until another takes its place',
      () async {
        QueueSource? source() => container.read(queueSourceProvider);
        await controller.playAlbum([song('a')], from: album);
        expect(source(), album.on('srv'));
        await controller.addAllToQueue([song('b')]);
        expect(source(), album.on('srv'), reason: 'still that queue');
        await controller.playAlbum([song('c')]);
        expect(source(), isNull);

        await controller.shufflePlay([song('a')], from: album);
        expect(source(), album.on('srv'));
        await service.clear();
        await controller.addAllToQueue([song('b')]);
        expect(source(), isNull);
      },
    );
  });
}
