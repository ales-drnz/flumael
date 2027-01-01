// The player's lyrics page: what it says while they load, when they failed
// and when there are none, and a synced file followed and sought in.

import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/lyrics/lyric_line.dart';
import 'package:flumael/player/widgets/lyrics/lyric_tools.dart';
import 'package:flumael/player/widgets/lyrics/lyrics_view.dart';
import 'package:flumael/player/widgets/lyrics/synced_lyrics_view.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/memory_database.dart';
import '../helpers/rebuilds.dart';
import '../player/player_harness.dart';

final _synced = [
  for (var i = 0; i < 40; i++)
    '[00:${(i).toString().padLeft(2, '0')}.00]line $i',
].join('\n');

Future<PlayerHarness> _pump(
  WidgetTester tester,
  PlayableTrack current, {
  Duration position = Duration.zero,
  PlaybackSnapshot snapshot = paused,
  bool reduceMotion = false,
  RoomControls controls = const RoomControls(),
  List<Override> more = const [],
}) async {
  final h = await pumpPlayer(
    tester,
    const LyricsView(),
    current: current,
    position: position,
    snapshot: snapshot,
    reduceMotion: reduceMotion,
    overrides: [roomControlsProvider.overrideWithValue(controls), ...more],
  );
  await tester.pump(const Duration(milliseconds: 700));
  return h;
}

Color _colorOf(WidgetTester tester, String line) =>
    DefaultTextStyle.of(tester.element(find.text(line))).style.color!;

void main() {
  group('states', () {
    testWidgets('loading: the shape of lines, not "none"', (tester) async {
      await _pump(tester, track('1', detailsLoaded: false));
      expect(find.byKey(const ValueKey('lyrics_loading')), findsOneWidget);
      expect(find.text('Lyrics not available'), findsNothing);
    });

    testWidgets('failed: says so, and asks again', (tester) async {
      final h = await _pump(
        tester,
        track('1', detailsLoaded: false, detailsFailed: true),
      );
      expect(find.text("Couldn't load the lyrics."), findsOneWidget);
      expect(find.text('Lyrics not available'), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(h.player.calls, ['reload']);
    });

    testWidgets('none: "not available"', (tester) async {
      await _pump(tester, track('1'));
      expect(find.text('Lyrics not available'), findsOneWidget);
    });
  });

  testWidgets('an unsynced file opens with its first line clear of the '
      'fading edge', (tester) async {
    await _pump(tester, track('1', lyrics: 'first\nsecond'));
    expect(tester.getRect(find.text('first')).top, greaterThanOrEqualTo(24));
    expect(find.text('first').hitTestable(), findsOneWidget);
  });

  group('moved', () {
    late LocalMusicDatabase db;
    Future<PlayerHarness> open(
      WidgetTester tester, {
      String id = '1',
      bool room = false,
      String? lyrics,
    }) => _pump(
      tester,
      track(
        id,
        lyrics: lyrics ?? _synced,
      ).copyWith(serverId: room ? null : 's'),
      position: const Duration(seconds: 20),
      more: [localMusicDatabaseProvider.overrideWithValue(db)],
    );
    setUp(() => db = memoryDatabase());

    Future<void> card(WidgetTester tester) async {
      await tester.tap(find.byType(SyncedLyricsView));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Move the lyrics'));
      await tester.pumpAndSettle();
    }

    testWidgets('the button comes with a touch and leaves after it', (
      tester,
    ) async {
      await open(tester);
      final button = find.byTooltip('Move the lyrics');
      expect(button.hitTestable(), findsNothing);
      await tester.tap(find.byType(SyncedLyricsView));
      await tester.pumpAndSettle();
      expect(button.hitTestable(), findsOneWidget);
      await tester.pump(LyricTools.stay);
      await tester.pumpAndSettle();
      expect(button.hitTestable(), findsNothing);
    });

    testWidgets('later by a second, another line is sung, a press on one goes '
        'where it is heard, and it is kept for that song', (tester) async {
      final h = await open(tester);
      await tester.tap(find.text('line 20'));
      await tester.pumpAndSettle();
      h.player.calls.clear();
      await card(tester);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byTooltip('Later'));
        await tester.pumpAndSettle();
      }
      expect(find.text('+1.0 s'), findsOneWidget);
      final t = FlumaelTokens.of(tester.element(find.text('line 19')));
      expect(_colorOf(tester, 'line 19'), t.ink);
      expect(_colorOf(tester, 'line 20'), t.inkQuiet);
      final row = await db.select(db.lyricShifts).getSingle();
      expect((row.serverId, row.trackId, row.shiftMs), ('s', '1', 1000));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      h.player.calls.clear();
      await tester.tap(find.text('line 22'));
      await tester.pumpAndSettle();
      expect(h.player.calls.first, 'seek 23');

      await tester.pumpWidget(const SizedBox());
      await open(tester);
      await tester.pumpAndSettle();
      expect(_colorOf(tester, 'line 19'), t.ink);
      await card(tester);
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text('0 s'), findsOneWidget);
      expect(await db.select(db.lyricShifts).get(), isEmpty);
    });

    testWidgets('not where it could not be kept', (tester) async {
      await open(tester, room: true);
      expect(find.byType(LyricTools), findsNothing);
      await open(tester, lyrics: 'one\ntwo');
      expect(find.byType(LyricTools), findsNothing);
    });

    testWidgets('a text with a translation has its choice there', (
      tester,
    ) async {
      await open(tester);
      await card(tester);
      expect(find.text('Translation'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await open(
        tester,
        id: '2',
        lyrics: [
          for (var i = 0; i < 30; i++)
            for (final words in ['riga $i', 'line $i'])
              '[00:${'$i'.padLeft(2, '0')}.00]$words',
        ].join('\n'),
      );
      await card(tester);
      expect(find.text('riga 20'), findsOneWidget);
      await tester.tap(find.text('Hidden'));
      await tester.pumpAndSettle();
    });
  });

  group('a synced file', () {
    testWidgets('the line being sung is in ink and in sight', (tester) async {
      final h = await _pump(
        tester,
        track('1', lyrics: _synced),
        position: const Duration(seconds: 20),
      );
      final t = FlumaelTokens.of(tester.element(find.text('line 20')));
      expect(_colorOf(tester, 'line 20'), t.ink);
      expect(_colorOf(tester, 'line 21'), t.inkQuiet);
      expect(find.text('line 20').hitTestable(), findsOneWidget);

      h.position.value = const Duration(seconds: 33);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(_colorOf(tester, 'line 33'), t.ink);
      expect(_colorOf(tester, 'line 20'), t.inkQuiet);
      expect(find.text('line 33').hitTestable(), findsOneWidget);
    });

    testWidgets('it opens at the top, with no empty room over the first '
        'line', (tester) async {
      await _pump(tester, track('1', lyrics: _synced));
      final top = tester.getRect(find.byType(LyricsView)).top;
      expect(tester.getRect(find.text('line 0')).top - top, lessThan(48));
    });

    testWidgets('from one line to the next only the two are built', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        track('1', lyrics: _synced),
        position: const Duration(seconds: 20),
      );
      final builds = await rebuildsDuring(() async {
        h.position.value = const Duration(seconds: 21);
        await tester.pump();
        await tester.pumpAndSettle();
      });
      expect(builds[LyricLine], 2);
      expect(builds[SyncedLyricsView], isNull);
    });

    testWidgets('a tap on a line seeks there, and plays when paused', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        track('1', lyrics: _synced),
        position: const Duration(seconds: 20),
      );
      await tester.tap(find.text('line 22'));
      await tester.pumpAndSettle();
      expect(h.player.calls, ['seek 22', 'play']);
      final t = FlumaelTokens.of(tester.element(find.text('line 22')));
      expect(_colorOf(tester, 'line 22'), t.ink);
    });

    testWidgets('a guest without the controls seeks nowhere', (tester) async {
      final h = await _pump(
        tester,
        track('1', lyrics: _synced),
        position: const Duration(seconds: 20),
        controls: const RoomControls(
          guest: true,
          permissions: RoomPermissions(),
        ),
      );
      await tester.tap(find.text('line 22'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(h.player.calls, isEmpty);
    });

    testWidgets('while it plays a tap only seeks', (tester) async {
      final h = await _pump(
        tester,
        track('1', lyrics: _synced),
        position: const Duration(seconds: 20),
        snapshot: playing,
      );
      await tester.tap(find.text('line 22'));
      await tester.pump();
      expect(h.player.calls, ['seek 22']);
      h.player.publish(paused);
      await tester.pumpAndSettle();
    });

    testWidgets('scrolled by hand, it is left where it is for a while', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        track('1', lyrics: _synced),
        position: const Duration(seconds: 20),
      );
      await tester.drag(find.byType(LyricsView), const Offset(0, 300));
      await tester.pump(const Duration(seconds: 1));
      final y = tester.getTopLeft(find.text('line 20')).dy;
      h.position.value = const Duration(seconds: 21);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getTopLeft(find.text('line 20')).dy, y);

      await tester.pump(const Duration(seconds: 3));
      h.position.value = const Duration(seconds: 22);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('line 20')).dy, isNot(y));
    });
  });

  group('while it plays', () {
    Future<PlayerHarness> gap(WidgetTester tester) => _pump(
      tester,
      track(
        '1',
        lyrics: [
          for (var i = 0; i < 40; i++)
            '[${i < 21 ? '00' : '05'}:${'$i'.padLeft(2, '0')}.00]line $i',
        ].join('\n'),
      ),
      position: const Duration(seconds: 20),
      snapshot: playing,
    );

    testWidgets('after a scroll by hand it goes back to the line being sung, '
        'with no other to come for long', (tester) async {
      await gap(tester);
      await tester.pump(const Duration(seconds: 1));
      final y = tester.getCenter(find.text('line 20')).dy;
      await tester.drag(find.byType(LyricsView), const Offset(0, 200));
      await tester.pump();
      expect(tester.getCenter(find.text('line 20')).dy, greaterThan(y + 50));
      await tester.pump(const Duration(milliseconds: 3100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      expect(
        tester.getCenter(find.text('line 20')).dy,
        moreOrLessEquals(y, epsilon: 1),
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sent to the next line on its way it keeps its speed', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        track('1', lyrics: _synced),
        position: const Duration(seconds: 15),
      );
      double y() => tester.getTopLeft(find.text('line 18')).dy;
      Future<double> step() async {
        final before = y();
        await tester.pump(const Duration(milliseconds: 16));
        return before - y();
      }

      h.position.value = const Duration(seconds: 16);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final speed = await step();
      expect(speed, greaterThan(0));
      h.position.value = const Duration(seconds: 17);
      await tester.pump();
      await tester.pump();
      expect(await step(), greaterThan(speed * 0.8));
      await tester.pumpAndSettle();
    });

    testWidgets('lines timed as a whole ask for no frames between them', (
      tester,
    ) async {
      await _pump(
        tester,
        track('1', lyrics: _synced),
        position: const Duration(seconds: 20),
        snapshot: playing,
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse);
      // The next line comes by itself, without the engine saying so.
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pump(const Duration(milliseconds: 300));
      final t = FlumaelTokens.of(tester.element(find.text('line 21')));
      expect(_colorOf(tester, 'line 21'), t.ink);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a line timed word by word fills frame by frame, and stops '
        'with the music', (tester) async {
      final h = await _pump(
        tester,
        track(
          '1',
          lyrics:
              '[00:01.00]<00:01.00>one <00:05.00>two<00:30.00>\n'
              '[00:40.00]after',
        ),
        position: const Duration(seconds: 2),
        snapshot: playing,
      );
      expect(tester.binding.hasScheduledFrame, isTrue);
      h.player.publish(paused);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  testWidgets('an unsynced file is all in ink, and a tap does nothing', (
    tester,
  ) async {
    final h = await _pump(
      tester,
      track('1', lyrics: 'first\nsecond'),
      position: const Duration(seconds: 20),
    );
    final t = FlumaelTokens.of(tester.element(find.text('first')));
    expect(_colorOf(tester, 'first'), t.ink);
    expect(_colorOf(tester, 'second'), t.ink);
    await tester.tap(find.text('second'));
    await tester.pumpAndSettle();
    expect(h.player.calls, isEmpty);
  });
}
