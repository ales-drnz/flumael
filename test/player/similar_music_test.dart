// Similar music after the queue: asked for as the last song starts, where it
// is wanted and can be had, and shown under a heading of its own.
import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/services/similar_music.dart';
import 'package:flumael/player/providers/sleep_timer_provider.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/player_queue.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/library/remove_swipe.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'player_harness.dart';

class _Engine implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  @override
  Stream<Duration> get positionStream => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUpAll(loadRealFonts);

  late _Engine engine;
  late PlayerLibrary library;
  late List<List<String>> added;

  Future<ProviderContainer> start(
    WidgetTester tester, {
    bool on = true,
    bool radio = true,
    bool guest = false,
  }) async {
    engine = _Engine();
    added = [];
    library = PlayerLibrary()
      ..supportsRadio = radio
      ..radio = (seed) => [
        track('1').track,
        for (var i = 10; i < 40; i++) track('$i').track,
      ];
    final h = await playerContainer(
      tester,
      playback: engine,
      library: library,
      overrides: [
        roomControlsProvider.overrideWithValue(RoomControls(guest: guest)),
      ],
    );
    final init = Provider<void>(
      (ref) => initSimilarMusic(ref, (
        List<MediaEntity> tracks, {
        required bool Function() stillWanted,
      }) async {
        if (!stillWanted()) return false;
        added.add([for (final t in tracks) t.id]);
        return true;
      }),
    );
    await h.container.read(similarMusicProvider.notifier).set(on: on);
    h.container.listen(init, (_, _) {});
    return h.container;
  }

  Future<void> plays(
    WidgetTester tester,
    String id, {
    PlaybackSnapshot snapshot = playing,
  }) async {
    engine.queue.add([track('1'), track('2')]);
    engine.snapshot.add(snapshot);
    engine.current.add(track(id));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('it is asked for once, as the last song starts, and leaves out '
      'what is in the queue', (tester) async {
    final c = await start(tester);
    await plays(tester, '1', snapshot: playing.copyWith(hasNext: true));
    expect(library.radioCalls, isEmpty);
    await plays(tester, '2');
    expect(library.radioCalls.map((e) => e.id), ['2']);
    expect(added, [
      [for (var i = 10; i < 30; i++) '$i'],
    ]);
    engine.current.add(track('2', lyrics: 'late'));
    await tester.pump();
    expect(library.radioCalls, hasLength(1));
    c.dispose();
  });

  testWidgets('not off, paused, repeating, as a guest, without a radio, nor '
      'when the music stops with the song', (tester) async {
    for (final (set, snapshot) in [
      ((WidgetTester t) => start(t, on: false), playing),
      (start, paused),
      (start, playing.copyWith(repeatMode: TrackRepeatMode.one)),
      ((WidgetTester t) => start(t, guest: true), playing),
      ((WidgetTester t) => start(t, radio: false), playing),
    ]) {
      final c = await set(tester);
      await plays(tester, '2', snapshot: snapshot);
      expect(library.radioCalls, isEmpty);
      c.dispose();
    }
    final c = await start(tester);
    c.read(sleepTimerProvider.notifier).atEndOfTrack();
    await plays(tester, '2');
    expect(library.radioCalls, isEmpty);
    // Taken back while the song still plays.
    c.read(sleepTimerProvider.notifier).cancel();
    await tester.pump();
    expect(library.radioCalls, hasLength(1));
    c.dispose();
  });

  testWidgets('an answer that comes when it is no longer wanted adds nothing', (
    tester,
  ) async {
    final c = await start(tester);
    final answer = Completer<List<MediaEntity>>();
    library.radio = (_) => answer.future;
    await plays(tester, '2');
    engine.snapshot.add(playing.copyWith(hasNext: true));
    answer.complete([track('10').track]);
    await tester.pump();
    expect(added, isEmpty);
    c.dispose();
  });

  testWidgets('paused while the server answers, it comes once played again', (
    tester,
  ) async {
    final c = await start(tester);
    final answer = Completer<List<MediaEntity>>();
    library.radio = (_) => answer.future;
    await plays(tester, '2');
    engine.snapshot.add(paused);
    answer.complete([track('10').track]);
    await tester.pump();
    expect(added, isEmpty);
    engine.snapshot.add(playing);
    await tester.pump();
    await tester.pump();
    expect(added, [
      ['10'],
    ]);
    c.dispose();
  });

  testWidgets('with no network it is tried again, saying nothing', (
    tester,
  ) async {
    final c = await start(tester);
    final answer = library.radio;
    library.radio = (_) => throw const SocketException('away');
    await plays(tester, '2');
    expect(added, isEmpty);
    library.radio = answer;
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(added, hasLength(1));
    c.dispose();
  });

  group('in the queue', () {
    Future<PlayerHarness> show(
      WidgetTester tester, {
      PlaybackSnapshot snapshot = playing,
      bool radio = true,
      double textScale = 1,
    }) => pumpPlayer(
      tester,
      const PlayerQueue(),
      current: track('0'),
      queue: [
        track('0'),
        track('1'),
        track('2'),
        track('3').copyWith(similar: true),
        track('4').copyWith(similar: true),
      ],
      snapshot: snapshot,
      library: PlayerLibrary()..supportsRadio = radio,
      textScale: textScale,
    );

    testWidgets('it stands under its own heading, a list of its own', (
      tester,
    ) async {
      await show(tester);
      final heading = tester.getRect(find.text('Similar music'));
      expect(
        heading.top,
        greaterThan(tester.getRect(find.text('Song 2')).bottom),
      );
      expect(heading.bottom, lessThan(tester.getRect(find.text('Song 3')).top));
      final corners = [
        for (final r in tester.widgetList<RemoveSwipe>(
          find.byType(RemoveSwipe),
        ))
          (r.corners.topLeft.x > 8, r.corners.bottomLeft.x > 8),
      ];
      expect(corners, [
        (true, false),
        (false, true),
        (true, false),
        (false, true),
      ]);
    });

    testWidgets('the switch turns it on, and is off while the queue repeats', (
      tester,
    ) async {
      final h = await show(tester);
      expect(find.text('When the queue ends'), findsOneWidget);
      await tester.tap(find.byType(FlumaelSwitch));
      await tester.pump();
      expect(h.container.read(similarMusicProvider), isTrue);
      h.player.publish(playing.copyWith(repeatMode: TrackRepeatMode.all));
      await tester.pump();
      expect(find.text('The queue repeats'), findsOneWidget);
      expect(
        tester.widget<FlumaelSwitch>(find.byType(FlumaelSwitch)).onChanged,
        isNull,
      );
      await unmount(tester);
    });

    testWidgets('no switch where the server has no such music', (tester) async {
      await show(tester, radio: false);
      expect(find.byType(FlumaelSwitch), findsNothing);
    });

    testWidgets('it stands in large text too', (tester) async {
      await show(tester, textScale: 2);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(find.byType(FlumaelSwitch), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
