// The cover between the docked player and the open one: it leaves from one and
// lands on the other to the pixel, and there is never more than one.

import 'package:flumael/player/widgets/player/cover_flight.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('both covers are hidden only while it flies', (tester) async {
    final e = AnimationController(vsync: tester);
    addTearDown(e.dispose);
    final flight = CoverFlight(e);
    Widget end(CoverEnd end, double size) => Align(
      alignment: Alignment.topLeft,
      child: CoverFlightEnd(
        flight: flight,
        end: end,
        child: CoverSpot(radius: 0, child: SizedBox.square(dimension: size)),
      ),
    );
    await tester.pumpWidget(
      Stack(
        textDirection: TextDirection.ltr,
        children: [end(CoverEnd.docked, 48)],
      ),
    );
    e.value = 0.5;
    expect(flight.flying, isFalse, reason: 'there is nowhere to land yet');
    await tester.pumpWidget(
      Stack(
        textDirection: TextDirection.ltr,
        children: [end(CoverEnd.docked, 48), end(CoverEnd.open, 300)],
      ),
    );
    expect(flight.flying, isTrue);
    e.value = 1;
    expect(flight.flying, isFalse);
    e.value = 0.2;
    flight.off = true;
    expect(flight.flying, isFalse, reason: 'under reduce motion');
  });

  testWidgets('what stands beside it is gone before it grows', (tester) async {
    final e = AnimationController(vsync: tester);
    addTearDown(e.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CoverFlightEnd(
          flight: CoverFlight(e),
          end: CoverEnd.docked,
          child: const CoverGivesWay(child: Text('Song')),
        ),
      ),
    );
    double opacity() => tester
        .widget<FadeTransition>(find.byType(FadeTransition))
        .opacity
        .value;
    expect(opacity(), 1);
    e.value = CoverGivesWay.part;
    expect(opacity(), 0);
  });
}
