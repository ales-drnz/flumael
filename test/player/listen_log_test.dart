// The listening log, written by the real reporter: one row for one listen, also
// when the phone closes a paused app and the rest is heard at the next launch.
import 'dart:async';

import 'package:drift/native.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/services/playback_reporter.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'player_harness.dart';

class _Friends extends FriendsController {
  @override
  FriendsState build() => const FriendsState(loaded: true);
}

class _Library extends PlayerLibrary {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      '${invocation.memberName}'.contains('reportPlayback')
      ? Future<void>.value()
      : super.noSuchMethod(invocation);

  @override
  Future<void> reportPlaybackStart(
    String itemId, {
    String? playSessionId,
    Duration? duration,
  }) async {}
}

/// The queue put back, which was left at [left].
class _Saved implements QueuePersistence {
  _Saved(this.left);
  ({String id, Duration position})? left;

  @override
  ({String id, Duration position})? takeLeft() {
    final was = left;
    left = null;
    return was;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Engine implements PlaybackService {
  final ticks = StreamController<Duration>.broadcast(sync: true);
  final intent = StreamController<bool>.broadcast(sync: true);
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  @override
  Stream<Duration> get positionStream => ticks.stream;
  @override
  bool playWhenReady = false;
  @override
  Stream<bool> get playWhenReadyStream => intent.stream;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  void say({required bool on, bool ended = false}) {
    playWhenReady = on;
    intent.add(on);
    snapshot.add(
      PlaybackSnapshot(
        playing: on,
        playWhenReady: on,
        processing: ended
            ? PlaybackProcessing.completed
            : PlaybackProcessing.ready,
      ),
    );
  }

  /// Plays from [from] to [to], in steps no longer than the player's.
  void hear(int from, int to) {
    for (var ms = from * 1000; ms <= to * 1000; ms += 400) {
      ticks.add(Duration(milliseconds: ms));
    }
  }
}

PlayableTrack _song(String id) => PlayableTrack(
  track: MediaEntity(
    id: id,
    name: 'Song $id',
    type: MediaItemType.song,
    durationTicks: const Duration(seconds: 240).inMicroseconds * 10,
  ),
  mediaId: 'http://host/$id',
  playSessionId: 's',
  playbackSource: 'Streaming',
  serverId: 'own',
);

void main() {
  /// Runs [body] on a log of its own; `launch` opens the app, with the queue
  /// left at a second of song 1.
  void logTest(
    String name,
    Future<void> Function(
      Future<_Engine> Function({int? left}) launch,
      Future<List<(String, int, bool, bool)>> Function() log,
    )
    body,
  ) => testWidgets(name, (tester) async {
    final db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    await tester.runAsync(() async {
      await body(
        ({left}) async {
          final engine = _Engine();
          final h = await playerContainer(
            tester,
            playback: engine,
            server: 'own',
            library: _Library(),
            overrides: [
              localMusicDatabaseProvider.overrideWithValue(db),
              friendsControllerProvider.overrideWith(_Friends.new),
              queuePersistenceProvider.overrideWithValue(
                _Saved(
                  left == null
                      ? null
                      : (id: _song('1').id, position: Duration(seconds: left)),
                ),
              ),
            ],
          );
          h.container.read(playbackReporterProvider);
          return engine;
        },
        () async {
          await _settle();
          return [
            for (final r in await db.select(db.playEvents).get())
              (r.trackId, r.playedMs ~/ 1000, r.completed, r.skipped),
          ];
        },
      );
      await db.close();
    });
  });

  logTest('left half way and finished at the next launch, it is one listen', (
    launch,
    log,
  ) async {
    final evening = await launch();
    evening
      ..current.add(_song('1'))
      ..say(on: true);
    await _settle();
    evening
      ..hear(0, 220)
      ..say(on: false);
    // Nothing is called when the phone closes the app.
    expect(await log(), [('1', 220, true, false)]);

    final morning = await launch(left: 220);
    morning
      ..current.add(_song('1'))
      ..say(on: true);
    await _settle();
    morning
      ..hear(220, 240)
      ..say(on: false, ended: true);
    expect(await log(), [('1', 240, true, false)]);

    // Heard again, it is another.
    morning.say(on: true);
    await _settle();
    morning
      ..hear(0, 60)
      ..say(on: false);
    expect(await log(), [('1', 240, true, false), ('1', 60, false, false)]);
  });

  logTest('a queue left at its end begins another listen', (launch, log) async {
    final evening = await launch();
    evening
      ..current.add(_song('1'))
      ..say(on: true);
    await _settle();
    evening
      ..hear(0, 240)
      ..say(on: false, ended: true);
    await _settle();
    final morning = await launch(left: 240);
    morning
      ..current.add(_song('1'))
      ..say(on: true);
    await _settle();
    morning
      ..hear(0, 100)
      ..say(on: false);
    expect(await log(), [('1', 240, true, false), ('1', 100, false, false)]);
  });

  logTest('paused twice and left, it is still one, and the next another', (
    launch,
    log,
  ) async {
    final engine = await launch(left: 100);
    engine
      ..current.add(_song('2'))
      ..say(on: true);
    await _settle();
    engine
      ..hear(0, 3)
      ..say(on: false);
    expect(await log(), isEmpty, reason: 'too short to be one');
    engine
      ..say(on: true)
      ..hear(3, 40)
      ..say(on: false)
      ..say(on: true)
      ..hear(40, 50)
      ..current.add(_song('1'));
    await _settle();
    engine
      ..hear(0, 60)
      ..say(on: false);
    expect(await log(), [('2', 50, false, false), ('1', 60, false, false)]);
  });
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 60));
