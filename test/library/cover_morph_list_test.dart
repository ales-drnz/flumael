// A list that changes again while its covers are on their way to new places:
// each goes on to its own, and one that is gone fades.
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_morph.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'library_harness.dart';

final _ids = ValueNotifier<List<String>>(const []);
final _morph = GlobalKey<CoverMorphState>();

Widget _list({required bool keyed}) => CoverMorph(
  key: _morph,
  builder: (context, fade, list) => ValueListenableBuilder(
    valueListenable: _ids,
    builder: (context, ids, _) => CustomScrollView(
      slivers: [
        SliverFadeTransition(
          opacity: fade,
          sliver: SliverFixedExtentList.builder(
            key: list,
            itemExtent: 100,
            itemCount: ids.length,
            itemBuilder: (context, i) => Align(
              key: keyed ? ValueKey(ids[i]) : null,
              alignment: Alignment.centerLeft,
              child: MorphCover(
                id: ids[i],
                artwork: null,
                circle: false,
                child: const CommonImage(
                  placeholderIcon: Icons.album,
                  width: 80,
                  height: 80,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  ),
);

/// The covers on their way, as they are painted: their tops and how much
/// of each is seen.
List<(double, double)> _flying(WidgetTester tester) {
  final flow = find.descendant(
    of: find.byType(CoverMorph),
    matching: find.byType(Flow),
  );
  if (flow.evaluate().isEmpty) return const [];
  final found = <(double, double)>[];
  void visit(Layer? layer, double opacity) {
    for (var l = layer; l != null; l = l.nextSibling) {
      final o = l is OpacityLayer ? opacity * l.alpha! / 255 : opacity;
      if (l is TransformLayer) {
        found.add((l.transform!.getTranslation().y, o));
      } else if (l is ContainerLayer) {
        visit(l.firstChild, o);
      }
    }
  }

  RenderObject? box = tester.renderObject(flow);
  while (box != null && !box.isRepaintBoundary) {
    box = box.parent;
  }
  visit(box!.debugLayer!.firstChild, 1);
  return found;
}

double _top(WidgetTester tester, String id) => tester
    .getTopLeft(find.byWidgetPredicate((w) => w is MorphCover && w.id == id))
    .dy;

void main() {
  for (final keyed in [true, false]) {
    testWidgets(
      'changed on the way, ${keyed ? 'rows that move' : 'rows that '
                'change what they hold'}',
      (tester) async {
        _ids.value = ['a', 'b', 'c', 'd', 'e'];
        await pumpLibrary(tester, _list(keyed: keyed));
        await tester.pumpAndSettle();
        _morph.currentState!.take(toGrid: false, ids: _ids.value);
        _ids.value = ['e', 'd', 'c', 'b', 'a'];
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(find.byType(Flow), findsOneWidget);
        // The first goes back to where it was, and one is gone.
        _ids.value = ['a', 'b', 'd', 'e'];
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
        var painted = _flying(tester);
        while (find.byType(Flow).evaluate().isNotEmpty) {
          final now = _flying(tester);
          if (now.isNotEmpty) painted = now;
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(tester.takeException(), isNull);
        if (painted.isNotEmpty) {
          final seen = [
            for (final (y, o) in painted)
              if (o > 0.15) y,
          ]..sort();
          final places = [for (final id in _ids.value) _top(tester, id)];
          expect(seen.length, places.length, reason: 'the one gone has faded');
          for (final (i, y) in seen.indexed) {
            expect(y, closeTo(places[i], 6));
          }
        } else {
          fail('nothing was seen on its way');
        }
        await tester.pumpAndSettle();
        for (final o in tester.widgetList<Opacity>(
          find.descendant(
            of: find.byType(MorphCover),
            matching: find.byType(Opacity),
          ),
        )) {
          expect(o.opacity, 1);
        }
      },
    );
  }
}
