// Home's horizontal rows are one stop each in the Tab order: with a stop for
// every card, twenty albums would stand between one section and the next.
//
// - Tab enters a row on the card the keyboard left it on (the first card
//   the first time), Tab again leaves it, Shift+Tab comes back.
// - ← / → move between the cards and scroll the row to show them; Home /
//   End go to the first and the last, built or not.
// - The remembered card survives the row being scrolled away by the
//   pointer (a lazy list would dispose of it and the row would drop out of
//   the Tab order altogether).
// - Nothing moves: the cards keep their size and step whatever has focus.
// - A screen reader still reads every card as a node of its own.

import 'package:flumael/shared/widgets/flumael/carousel_focus.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/views/home/arrivals_section.dart';
import 'package:flumael/views/home/artists_section.dart';
import 'package:flumael/views/home/friends_section.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_harness.dart';

/// Home with every horizontal row full.
Future<void> _pumpRows(WidgetTester tester, double width) => pumpHome(
  tester,
  HomeData()
    ..friends = true
    ..favouriteArtists = [for (var i = 0; i < 4; i++) homeArtist(i)],
  sections: [if (width < 600) 'friends', 'recently_added', 'artists'],
  width: width,
);

/// Where the keyboard is: `<section>:<card index>` for a card,
/// `<section>:<index>:inner` for a control inside one, `<section>:header`
/// for the section's own buttons ("All").
String _where() {
  final ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return 'none';
  String? section;
  int? index;
  var inner = ctx.widget is FlumaelIconButton || ctx.widget is FlumaelButton;
  ctx.visitAncestorElements((e) {
    final w = e.widget;
    if (w is FlumaelIconButton || w is FlumaelButton) inner = true;
    if (index == null && w is CarouselFocusItem) index = w.index;
    section = switch (w) {
      FriendsSection() => 'friends',
      ArrivalsSection() => 'recent',
      ArtistsSection() => 'artists',
      _ => null,
    };
    return section == null;
  });
  if (section == null) return 'other';
  if (index == null) return '$section:header';
  return '$section:$index${inner ? ':inner' : ''}';
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _shiftTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pumpAndSettle();
}

/// Tabs from the top of Home until the keyboard reaches [target].
Future<int> _tabTo(WidgetTester tester, String target) async {
  for (var i = 1; i <= 60; i++) {
    await _key(tester, LogicalKeyboardKey.tab);
    if (_where() == target) return i;
  }
  fail('Tab never reached $target');
}

Rect _albumRect(WidgetTester tester, String name) => tester.getRect(
  find.ancestor(of: find.text(name), matching: find.byType(ArrivalCard)),
);

void main() {
  for (final width in [390.0, 900.0]) {
    group('at $width', () {
      testWidgets('each row is one Tab stop, in section order', (tester) async {
        await _pumpRows(tester, width);
        final seen = <String>[];
        for (var i = 0; i < 30; i++) {
          await _key(tester, LogicalKeyboardKey.tab);
          final w = _where();
          if (w == 'other' || w == 'none') {
            if (seen.isNotEmpty) break; // left Home's sections
            continue;
          }
          if (seen.isNotEmpty && w == seen.first) break; // wrapped round
          seen.add(w);
        }
        // One card per row and the sections' "All", never the rest of the
        // row.
        // Where there is room friends are a grid, not a row.
        expect(seen, [
          if (width < 600) ...['friends:header', 'friends:0'],
          'recent:header',
          'recent:0',
          'artists:header',
          'artists:0',
        ]);
      });

      testWidgets('arrows move along the row; Home and End reach both ends', (
        tester,
      ) async {
        await _pumpRows(tester, width);
        await _tabTo(tester, 'recent:0');
        await _key(tester, LogicalKeyboardKey.arrowRight);
        expect(_where(), 'recent:1');
        await _key(tester, LogicalKeyboardKey.arrowRight);
        await _key(tester, LogicalKeyboardKey.arrowRight);
        expect(_where(), 'recent:3');
        await _key(tester, LogicalKeyboardKey.arrowLeft);
        expect(_where(), 'recent:2');

        // End: the last of 21 albums, which the lazy row had not built.
        expect(find.text('Album 20'), findsNothing);
        await _key(tester, LogicalKeyboardKey.end);
        expect(_where(), 'recent:20');
        final screen = Offset.zero & tester.view.physicalSize;
        final last = _albumRect(tester, 'Album 20');
        expect(screen.left <= last.left && last.right <= screen.right, isTrue);
        // At the end, → is spent and stays put.
        await _key(tester, LogicalKeyboardKey.arrowRight);
        expect(_where(), 'recent:20');

        await _key(tester, LogicalKeyboardKey.home);
        expect(_where(), 'recent:0');
        final first = _albumRect(tester, 'Album 0');
        expect(first.left, greaterThanOrEqualTo(0));
        await _key(tester, LogicalKeyboardKey.arrowLeft);
        expect(_where(), 'recent:0');
      });

      testWidgets('Page Down and Page Up move by the cards in sight', (
        tester,
      ) async {
        await _pumpRows(tester, width);
        await _tabTo(tester, 'recent:0');
        await _key(tester, LogicalKeyboardKey.pageDown);
        final to = int.parse(_where().split(':').last);
        expect(to, greaterThan(0));
        final screen = Offset.zero & tester.view.physicalSize;
        final card = _albumRect(tester, 'Album $to');
        expect(screen.left <= card.left && card.right <= screen.right, isTrue);
        await _key(tester, LogicalKeyboardKey.pageUp);
        expect(_where(), 'recent:0');
        await _key(tester, LogicalKeyboardKey.pageUp);
        expect(_where(), 'recent:0');
      });

      testWidgets('Tab comes back to the card it left', (tester) async {
        await _pumpRows(tester, width);
        await _tabTo(tester, 'recent:0');
        for (var i = 0; i < 4; i++) {
          await _key(tester, LogicalKeyboardKey.arrowRight);
        }
        expect(_where(), 'recent:4');
        await _key(tester, LogicalKeyboardKey.tab);
        expect(_where(), 'artists:header');
        await _shiftTab(tester);
        expect(_where(), 'recent:4');
        // Shift+Tab leaves it backwards, to the section's "All".
        await _shiftTab(tester);
        expect(_where(), 'recent:header');
        await _key(tester, LogicalKeyboardKey.tab);
        expect(_where(), 'recent:4');
      });

      testWidgets('the remembered card survives the row scrolled away', (
        tester,
      ) async {
        await _pumpRows(tester, width);
        await _tabTo(tester, 'recent:0');
        await _key(tester, LogicalKeyboardKey.arrowRight);
        expect(_where(), 'recent:1');
        await _key(tester, LogicalKeyboardKey.tab);
        expect(_where(), 'artists:header');

        // The pointer drags the row to its far end: album 1 is far out of
        // the lazy list's built range.
        final row = find.descendant(
          of: find.byType(ArrivalsSection),
          matching: find.byType(ListView),
        );
        for (var i = 0; i < 6; i++) {
          await tester.drag(row, const Offset(-1200, 0));
          await tester.pumpAndSettle();
        }
        expect(find.text('Album 20').hitTestable(), findsOneWidget);

        await _shiftTab(tester);
        expect(_where(), 'recent:1');
        final screen = Offset.zero & tester.view.physicalSize;
        final card = _albumRect(tester, 'Album 1');
        expect(screen.left <= card.left && card.right <= screen.right, isTrue);
      });

      testWidgets('the other rows rove the same way', (tester) async {
        await _pumpRows(tester, width);
        if (width < 600) {
          await _tabTo(tester, 'friends:0');
          await _key(tester, LogicalKeyboardKey.end);
          expect(_where(), 'friends:2');
        }
        await _tabTo(tester, 'artists:0');
        await _key(tester, LogicalKeyboardKey.arrowRight);
        expect(_where(), 'artists:1');
      });

      testWidgets('nothing moves while the keyboard walks a row', (
        tester,
      ) async {
        await _pumpRows(tester, width);
        List<Rect> cards() => [
          for (final i in [0, 1]) _albumRect(tester, 'Album $i'),
        ];
        final before = cards();
        await _tabTo(tester, 'recent:0');
        await _key(tester, LogicalKeyboardKey.arrowRight);
        final after = cards();
        // The row may scroll; its cards keep their size, step and line.
        final by = after.first.left - before.first.left;
        expect(after, [for (final r in before) r.translate(by, 0)]);
      });

      testWidgets('a screen reader still finds every card', (tester) async {
        final handle = tester.ensureSemantics();
        await _pumpRows(tester, width);
        await _tabTo(tester, 'recent:0');
        await _key(tester, LogicalKeyboardKey.arrowRight);
        // Every album the row has built is a node with a tap action, the
        // current one and the others alike.
        final built = find.byType(ArrivalCard).evaluate().length;
        final nodes = find.semantics.byPredicate(
          (n) =>
              n.label.startsWith('Album ') &&
              n.getSemanticsData().hasAction(SemanticsAction.tap),
        );
        expect(built, greaterThan(2));
        expect(nodes.evaluate().length, greaterThan(2));
        handle.dispose();
      });
    });
  }
}
