import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/flumael/page_pull.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/haptics.dart';

void main() {
  late Completer<void> read;
  late int reads;

  Future<void> pump(WidgetTester tester, {bool still = false}) async {
    read = Completer();
    reads = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: PageScroll(
            onRefresh: () {
              reads++;
              return read.future;
            },
            slivers: [
              SliverList.builder(
                itemCount: 60,
                itemBuilder: (_, i) =>
                    SizedBox(height: 50, child: Text('row $i')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double top(WidgetTester tester) => tester.getTopLeft(find.text('row 0')).dy;

  double scrolled(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  // The page goes down under a finger on every platform alike.
  const everywhere = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.linux,
  });

  testWidgets('the page makes room, and goes back once it is read', (
    tester,
  ) async {
    await pump(tester);
    final finger = await tester.startGesture(const Offset(400, 100));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 25));
      await tester.pump();
    }
    expect(top(tester), greaterThan(PagePull.room));
    expect(scrolled(tester), 0);
    expect(reads, 0);
    await finger.up();
    await settle(tester);
    expect(reads, 1);
    expect(top(tester), PagePull.room);
    final shape = tester.getRect(find.byType(FlumaelLoading));
    expect(shape.center.dy, moreOrLessEquals(PagePull.room / 2));
    read.complete();
    await settle(tester);
    expect(top(tester), 0);
    expect(find.byType(FlumaelLoading), findsNothing);
  }, variant: everywhere);

  for (final still in [false, true]) {
    testWidgets('asked from the keyboard, the page in sight makes the same '
        'room (reduced motion $still)', (tester) async {
      await pump(tester, still: still);
      PageRefresh.ask();
      await tester.pump();
      if (!still) expect(top(tester), lessThan(PagePull.room / 2));
      await settle(tester);
      expect(reads, 1);
      expect(top(tester), PagePull.room);
      // Being read already, it is not read twice.
      PageRefresh.ask();
      expect(reads, 1);
      read.complete();
      await settle(tester);
      expect(top(tester), 0);
    });
  }

  testWidgets('a page out of sight is not read again', (tester) async {
    await pump(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const Text('over')),
      ),
    );
    await tester.pumpAndSettle();
    PageRefresh.ask();
    await tester.pump();
    expect(reads, 0);
  });

  for (final still in [false, true]) {
    testWidgets('one tick each time letting go would read it '
        '(reduced motion $still)', (tester) async {
      final ticks = haptics(tester);
      await pump(tester, still: still);
      final finger = await tester.startGesture(const Offset(400, 100));
      Future<void> to(double by) async {
        await finger.moveBy(Offset(0, by));
        await tester.pump();
      }

      await to(60);
      expect(ticks, isEmpty);
      await to(140);
      expect(top(tester), greaterThan(PagePull.room));
      expect(ticks, ['HapticFeedbackType.lightImpact']);
      await to(20);
      expect(ticks, hasLength(1));
      await to(-140);
      expect(top(tester), lessThan(PagePull.room));
      expect(ticks, hasLength(1));
      await to(140);
      expect(ticks, hasLength(2));
      await finger.up();
      await settle(tester);
      expect(reads, 1);
      // Being read, it has nothing more to say.
      await tester.drag(find.byType(PageScroll), const Offset(0, 200));
      read.complete();
      await settle(tester);
      expect(ticks, hasLength(2));
    });
  }

  testWidgets('pulled a little, it reads nothing', (tester) async {
    await pump(tester);
    await tester.drag(find.byType(PageScroll), const Offset(0, 60));
    await tester.pump();
    expect(top(tester), greaterThan(0));
    await settle(tester);
    expect(reads, 0);
    expect(top(tester), 0);
  }, variant: everywhere);

  testWidgets('a finger going back closes the room before it scrolls', (
    tester,
  ) async {
    await pump(tester);
    final finger = await tester.startGesture(const Offset(400, 100));
    await finger.moveBy(const Offset(0, 30));
    await finger.moveBy(const Offset(0, 100));
    await tester.pump();
    final at = top(tester);
    await finger.moveBy(const Offset(0, -50));
    await tester.pump();
    expect(top(tester), inExclusiveRange(0, at));
    expect(scrolled(tester), 0);
    await finger.moveBy(const Offset(0, -150));
    await tester.pump();
    expect(scrolled(tester), greaterThan(0));
    await finger.up();
    await settle(tester);
    expect(reads, 0);
    expect(find.byType(FlumaelLoading), findsNothing);
  }, variant: everywhere);

  testWidgets('scrolled while it is read, the room goes', (tester) async {
    await pump(tester);
    await tester.drag(find.byType(PageScroll), const Offset(0, 300));
    await settle(tester);
    expect(reads, 1);
    await tester.drag(find.byType(PageScroll), const Offset(0, -400));
    await settle(tester);
    expect(scrolled(tester), greaterThan(0));
    expect(find.byType(FlumaelLoading), findsNothing);
    read.complete();
    await settle(tester);
    expect(reads, 1);
    expect(find.byType(FlumaelLoading), findsNothing);
  });

  testWidgets('with less motion it is in its place at once', (tester) async {
    await pump(tester, still: true);
    await tester.drag(find.byType(PageScroll), const Offset(0, 300));
    await tester.pump();
    expect(top(tester), PagePull.room);
    read.complete();
    await tester.pump();
    await tester.pump();
    expect(top(tester), 0);
  });

  testWidgets('the page is not built again on the way', (tester) async {
    await pump(tester);
    final finger = await tester.startGesture(const Offset(400, 100));
    await finger.moveBy(const Offset(0, 40));
    await tester.pump();
    var builds = 0;
    debugOnRebuildDirtyWidget = (e, _) {
      if (e.widget is CustomScrollView || e.widget is Text) builds++;
    };
    await finger.moveBy(const Offset(0, 40));
    await tester.pump();
    debugOnRebuildDirtyWidget = null;
    expect(builds, 0);
    await finger.up();
    await settle(tester);
    debugDefaultTargetPlatformOverride = null;
  });
}
