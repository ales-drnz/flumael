import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/for_you/stage_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// What is round stands as far from its box at the side as above and below.
void main() {
  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 500,
            child: Column(mainAxisSize: MainAxisSize.min, children: [child]),
          ),
        ),
      ),
    ),
  );

  void expectEven(Rect box, Rect inner, {required bool start}) {
    final side = start ? inner.left - box.left : box.right - inner.right;
    expect(inner.top - box.top, closeTo(side, 0.6));
    expect(box.bottom - inner.bottom, closeTo(side, 0.6));
  }

  for (final (height, side) in [(60.0, 44.0), (56.0, 40.0), (64.0, 40.0)]) {
    testWidgets('a picture of $side in a row of $height', (tester) async {
      await pump(
        tester,
        HoverRow(
          place: RowPlace.only,
          minHeight: height,
          picture: side,
          onTap: () {},
          child: Row(
            children: [
              SizedBox.square(key: const ValueKey('picture'), dimension: side),
              const Expanded(child: Text('Name')),
            ],
          ),
        ),
      );
      expectEven(
        tester.getRect(find.byType(HoverRow)),
        tester.getRect(find.byKey(const ValueKey('picture'))),
        start: true,
      );
    });
  }

  test('the stage of Home goes round with its pane, its cover and Play', () {
    expect(FlumaelShape.pane - StageMetrics.edge, StageMetrics.corner);
    expect(StageMetrics.corner - StageMetrics.pad, FlumaelShape.cover);
    expect(StageMetrics.corner - StageMetrics.pad, FlumaelTokens.controlM / 2);
    expect(StageMetrics.strip / 2, StageMetrics.corner);
  });

  test('a row and its cover are concentric', () {
    expect(artworkBorderRadius(44) + (60 - 44) / 2, FlumaelShape.l);
    expect(artworkBorderRadius(28) + (44 - 28) / 2, FlumaelShape.l);
  });

  test('one shape in another is concentric: inner corner and gap', () {
    // The player's tools in their pill, 8 from the pane's edges.
    expect(DockPill.place / 2 + DockPill.ring + 8, FlumaelShape.pane);
    // A button, a mark and a switch in a group; a button in a sheet.
    expect(
      FlumaelTokens.controlM / 2 + FlumaelTokens.rowInset,
      FlumaelShape.pane,
    );
    expect(
      FlumaelTokens.controlM / 2 + FlumaelTokens.sheetPad,
      FlumaelShape.sheet,
    );
    // A button at the end of a field.
    expect(FlumaelTokens.controlM / 2 + 8, FlumaelTokens.controlXL / 2);
  });

  testWidgets('a list in the sheet under a page\'s header', (tester) async {
    late double sheet, line;
    await pump(
      tester,
      Builder(
        builder: (context) {
          sheet = PageHead.cornerOf(context);
          line = PageInset.of(context);
          return const SizedBox();
        },
      ),
    );
    expect(FlumaelShape.l + line, sheet);
  });

  testWidgets('a person is half a circle inside the end of the row', (
    tester,
  ) async {
    await pump(
      tester,
      const HoverRow(
        place: RowPlace.only,
        minHeight: 64,
        picture: 40,
        circle: true,
        child: SizedBox(height: 40),
      ),
    );
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(HoverRow),
        matching: find.byType(DecoratedBox),
      ),
    );
    final shape =
        (box.decoration as ShapeDecoration).shape as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(32));
  });

  test('the places of a dock are of one size, with one room between them', () {
    for (final width in [284.0, 304.0, 336.0, 364.0, 504.0]) {
      for (final selected in [null, 0, 1, 2]) {
        final at = DockPill.measure(width, 5, selected);
        final rooms = [
          for (var i = 1; i < 5; i++)
            at[i].start - at[i - 1].start - at[i - 1].width,
        ];
        final why = '$width, $selected';
        // At the ends as over and under them, or their corners would part.
        expect(at.first.start, closeTo(DockPill.ring, 0.01), reason: why);
        expect(
          width - at.last.start - at.last.width,
          closeTo(DockPill.ring, 0.01),
          reason: why,
        );
        for (final room in rooms) {
          expect(room, closeTo(rooms.first, 0.01), reason: why);
        }
        for (final (i, place) in at.indexed) {
          // A circle, and the chosen one long: never an oval, nor longer
          // where there is more room.
          expect(
            place.width,
            closeTo(DockPill.place + (i == selected ? 28 : 0), 0.01),
            reason: why,
          );
        }
      }
    }
  });

  testWidgets('a switch at the end of its row', (tester) async {
    await pump(
      tester,
      RowGroup(
        children: [SwitchRow(title: 'Name', value: true, onChanged: (_) {})],
      ),
    );
    expectEven(
      tester.getRect(find.byType(HoverRow)),
      // Its track: the switch itself is as tall as a touch needs.
      Rect.fromCenter(
        center: tester.getCenter(find.byType(Switch)),
        width: FlumaelSwitch.width,
        height: FlumaelSwitch.height,
      ),
      start: false,
    );
    // Material's box is no wider than its track.
    expect(tester.getSize(find.byType(Switch)).width, FlumaelSwitch.width);
  });
}
