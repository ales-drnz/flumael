// "Preparing next" between the two times: said only for a load that lasts,
// for long enough to be read, and without moving anything.
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/player/widgets/player/player_column.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_strip.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'player_harness.dart';

final _words = find.text('Preparing next…');

void main() {
  setUpAll(loadRealFonts);

  final queue = [track('1'), track('2')];
  Widget open() => OpenPlayer(
    view: PlayerView.cover,
    onView: (_) {},
    onClose: () {},
    wide: false,
  );

  testWidgets('it shows while the next track loads, then goes', (tester) async {
    final h = await pumpPlayer(tester, open(), current: queue[0], queue: queue);
    final bar = tester.getRect(find.byType(PlayerProgress));
    expect(_words, findsNothing);
    h.preparing.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(_words, findsOneWidget);
    expect(tester.getCenter(_words).dx, closeTo(bar.center.dx, 12));
    expect(tester.getRect(find.byType(PlayerProgress)), bar);
    // Loaded at once: it stays its while.
    h.preparing.value = false;
    await tester.pump(const Duration(milliseconds: 300));
    expect(_words, findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(_words, findsNothing);
    await unmount(tester);
  });

  testWidgets('a load over in a moment is not said', (tester) async {
    final h = await pumpPlayer(tester, open(), current: queue[0], queue: queue);
    h.preparing.value = true;
    await tester.pump(const Duration(milliseconds: 100));
    h.preparing.value = false;
    await tester.pump(const Duration(seconds: 1));
    expect(_words, findsNothing);
    await unmount(tester);
  });

  for (final reduce in [false, true]) {
    testWidgets('a light passes over it (reduce motion $reduce)', (
      tester,
    ) async {
      WavySeekBar.animate = true;
      addTearDown(() => WavySeekBar.animate = false);
      final h = await pumpPlayer(
        tester,
        open(),
        current: queue[0],
        queue: queue,
        reduceMotion: reduce,
      );
      h.preparing.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.ancestor(of: _words, matching: find.byType(ShaderMask)),
        reduce ? findsNothing : findsOneWidget,
      );
      h.preparing.value = false;
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(_words, findsNothing);
      await unmount(tester);
    });
  }

  testWidgets('the column has room for it, at larger text too', (tester) async {
    for (final scale in [1.0, 1.3]) {
      final h = await pumpPlayer(
        tester,
        Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: PlayerColumn.widthFor(1040),
            child: PlayerColumn(onOpen: (_) {}),
          ),
        ),
        current: queue[0],
        queue: queue,
        size: const Size(1040, 800),
        textScale: scale,
      );
      h.preparing.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(_words, findsOneWidget);
      expect(tester.takeException(), isNull);
      h.preparing.value = false;
      await tester.pump(const Duration(seconds: 2));
      await unmount(tester);
    }
  });

  group('while the player waits for the network', () {
    final waiting = find.text('Waiting for the network…');

    testWidgets('it says so in the same place, not for a hiccup', (
      tester,
    ) async {
      final h = await pumpPlayer(
        tester,
        open(),
        current: queue[0],
        queue: queue,
        snapshot: buffering,
      );
      h.preparing.value = true;
      h.network.value = true;
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));
      expect(waiting, findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));
      expect(waiting, findsOneWidget);
      expect(_words, findsNothing);
      h.network.value = false;
      h.preparing.value = false;
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(waiting, findsNothing);
      await unmount(tester);
    });

    testWidgets('paused, there is nothing to wait for', (tester) async {
      final h = await pumpPlayer(
        tester,
        open(),
        current: queue[0],
        queue: queue,
      );
      h.network.value = true;
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(waiting, findsNothing);
      await unmount(tester);
    });

    testWidgets('the strip says it in the place of the artist', (tester) async {
      final h = await pumpPlayer(
        tester,
        Align(
          alignment: Alignment.bottomCenter,
          child: PlayerStrip(onOpen: () {}),
        ),
        current: queue[0],
        queue: queue,
        snapshot: buffering,
      );
      expect(find.text('Artist'), findsOneWidget);
      h.network.value = true;
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(waiting, findsOneWidget);
      expect(find.text('Artist'), findsNothing);
      await unmount(tester);
    });
  });

  for (final locale in const [Locale('en'), Locale('it')]) {
    testWidgets('a wide window has room for the words ($locale)', (
      tester,
    ) async {
      const size = Size(1280, 800);
      final h = await pumpPlayer(
        tester,
        OpenPlayer(
          view: PlayerView.cover,
          onView: (_) {},
          onClose: () {},
          wide: true,
        ),
        current: queue[0],
        queue: queue,
        size: size,
        locale: locale,
      );
      h.preparing.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      final words = locale.languageCode == 'en'
          ? _words
          : find.text('Prossimo in arrivo…');
      final box = tester.renderObject<RenderBox>(words);
      final shown = tester.getRect(words);
      expect(shown.width, closeTo(box.size.width, 0.1), reason: 'not smaller');
      h.preparing.value = false;
      await tester.pump(const Duration(seconds: 2));
      await unmount(tester);
    });
  }
}
