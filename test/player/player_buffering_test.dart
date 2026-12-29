// The play button's loading ring: while the track loads or buffers, every
// play button of the player draws a thin turning ring inside itself.
// Nothing moves when it comes or goes, nothing ticks without it, it stands
// still under reduce motion, and the button says "loading".

import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/player/widgets/player/player_column.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_strip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'player_harness.dart';

final _ring = find.byType(CircularProgressIndicator);
final _button = find.byType(PlayButton);

final _strip = Align(
  alignment: Alignment.bottomCenter,
  child: SizedBox(
    height: PlayerStrip.height,
    child: PlayerStrip(onOpen: () {}),
  ),
);

Widget _open({required bool wide}) => OpenPlayer(
  view: PlayerView.queue,
  onView: (_) {},
  onClose: () {},
  wide: wide,
);

final _track = track('1', title: 'Undertow');

Future<PlayerHarness> _pump(
  WidgetTester tester,
  Widget child, {
  PlaybackSnapshot snapshot = playing,
  Size size = const Size(390, 844),
  bool reduceMotion = false,
  Locale locale = const Locale('en'),
}) async {
  final h = await pumpPlayer(
    tester,
    child,
    current: _track,
    snapshot: snapshot,
    size: size,
    reduceMotion: reduceMotion,
    locale: locale,
  );
  await tester.pump(PlayButton.loadingDelay);
  await tester.pump(const Duration(milliseconds: 400));
  return h;
}

/// Publishes [s] and lets the ring's delay run out.
Future<void> _set(
  WidgetTester tester,
  PlayerHarness h,
  PlaybackSnapshot s,
) async {
  h.player.publish(s);
  await tester.pump();
  await tester.pump(PlayButton.loadingDelay);
  await tester.pump(const Duration(milliseconds: 400));
}

/// Everything a change of state could move.
Map<String, Rect> _rects(WidgetTester tester) => {
  'button': tester.getRect(_button),
  'glyph': tester.getRect(
    find.descendant(of: _button, matching: find.byType(Icon)),
  ),
  'next': tester.getRect(find.byTooltip('Next song')),
  'title': tester.getRect(find.text('Undertow').first),
};

/// What the button's one semantics node says.
String _announced(WidgetTester tester) {
  final d = tester
      .getSemantics(find.descendant(of: _button, matching: find.byType(Icon)))
      .getSemanticsData();
  return [d.label, d.tooltip].where((s) => s.isNotEmpty).join(' | ');
}

void main() {
  group('nothing moves: playing, buffering, paused', () {
    for (final (name, child, size) in <(String, Widget, Size)>[
      ('the strip', _strip, const Size(390, 844)),
      (
        'the column',
        Align(
          alignment: Alignment.topRight,
          child: SizedBox(width: 340, child: PlayerColumn(onOpen: (_) {})),
        ),
        const Size(1280, 800),
      ),
      ('the open player', _open(wide: false), const Size(390, 844)),
      ('the open player, wide', _open(wide: true), const Size(1280, 800)),
    ]) {
      testWidgets(name, (tester) async {
        final h = await _pump(tester, child, size: size);
        expect(_ring, findsNothing);
        final before = _rects(tester);

        await _set(tester, h, buffering);
        expect(_ring, findsOneWidget);
        final button = tester.getRect(_button);
        final ring = tester.getRect(_ring);
        expect(button.expandToInclude(ring), button, reason: 'inside it');
        expect(_rects(tester), before);

        await _set(tester, h, paused);
        expect(_ring, findsNothing);
        expect(_rects(tester), before);
        await unmount(tester);
      });
    }
  });

  group('the ring ticks only while it is there', () {
    testWidgets('no ring, no frames; a ring turns', (tester) async {
      final h = await _pump(tester, _strip);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await _set(tester, h, buffering);
      expect(tester.binding.hasScheduledFrame, isTrue);
      await _set(tester, h, playing);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await unmount(tester);
    });

    testWidgets('out of sight (TickerMode) it stands still', (tester) async {
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      await _pump(
        tester,
        ValueListenableBuilder<bool>(
          valueListenable: visible,
          builder: (_, v, child) => TickerMode(enabled: v, child: child!),
          child: _strip,
        ),
        snapshot: buffering,
      );
      expect(tester.binding.hasScheduledFrame, isTrue);
      visible.value = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(_ring, findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
      visible.value = true;
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);
      await unmount(tester);
    });

    testWidgets('a short load never shows it', (tester) async {
      final h = await _pump(tester, _strip);
      h.player.publish(buffering);
      await tester.pump();
      await tester.pump(
        PlayButton.loadingDelay - const Duration(milliseconds: 50),
      );
      expect(_ring, findsNothing);
      await _set(tester, h, playing);
      await tester.pump(const Duration(seconds: 1));
      expect(_ring, findsNothing);
      await unmount(tester);
    });

    testWidgets('under reduce motion it stands still', (tester) async {
      await _pump(tester, _strip, snapshot: buffering, reduceMotion: true);
      expect(_ring, findsOneWidget, reason: 'it still says "loading"');
      expect(tester.binding.hasScheduledFrame, isFalse);
      await unmount(tester);
    });
  });

  group('the button says it is loading', () {
    testWidgets('English: "Pause, loading", back to "Pause"', (tester) async {
      final handle = tester.ensureSemantics();
      final h = await _pump(tester, _strip);
      expect(_announced(tester), 'Pause');
      await _set(tester, h, buffering);
      expect(_announced(tester), 'Pause, loading');
      await _set(tester, h, playing);
      expect(_announced(tester), 'Pause');
      handle.dispose();
      await unmount(tester);
    });

    testWidgets('Italian, paused while loading', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        _strip,
        snapshot: const PlaybackSnapshot(
          processing: PlaybackProcessing.buffering,
        ),
        locale: const Locale('it'),
      );
      expect(_announced(tester), 'Riproduci, caricamento');
      handle.dispose();
      await unmount(tester);
    });
  });
}
