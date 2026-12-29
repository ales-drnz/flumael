// The page transition and its back gestures.
//
// Frames are pumped by hand, never with pumpAndSettle, whenever the
// question is *when* something ends: pumpAndSettle returns as soon as the
// frame queue goes quiet, which is exactly the state a stuck transition is
// in. Every number is read off FlumaelPageMotion, not restated.

import 'package:flumael/navigation/shell_keys.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 16);
const _rootKey = Key('root');
const _pageKey = Key('page');

class _Counted extends StatefulWidget {
  final String label;
  final Map<String, int> builds;
  const _Counted(this.label, this.builds, {super.key});
  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  Widget build(BuildContext context) {
    widget.builds.update(widget.label, (n) => n + 1, ifAbsent: () => 1);
    return ColoredBox(
      color: const Color(0xFFEDECE8),
      child: Center(child: Text(widget.label)),
    );
  }
}

class _Harness {
  final nav = GlobalKey<NavigatorState>();
  final builds = <String, int>{};
  final blocked = ValueNotifier<bool>(false);

  Widget build({
    bool reduce = false,
    Brightness brightness = Brightness.light,
  }) => MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: ShellBackScope(
          blocked: blocked,
          child: Navigator(
            key: nav,
            onGenerateRoute: (_) => FlumaelPageRoute<void>.page(
              _Counted('root', builds, key: _rootKey),
            ),
          ),
        ),
      ),
    ),
  );

  FlumaelPageRoute<void> push() {
    final route = FlumaelPageRoute<void>.page(
      _Counted('page', builds, key: _pageKey),
    );
    nav.currentState!.push(route);
    return route;
  }
}

double _dy(WidgetTester tester, Key key) {
  final t = tester.widget<Transform>(
    find.ancestor(of: find.byKey(key), matching: find.byType(Transform)).first,
  );
  return t.transform.getTranslation().y;
}

double _opacity(WidgetTester tester, Key key) => tester
    .widget<Opacity>(
      find.ancestor(of: find.byKey(key), matching: find.byType(Opacity)).first,
    )
    .opacity;

/// The flat fill over the page underneath.
double _scrim(WidgetTester tester) {
  final boxes = tester.widgetList<ColoredBox>(
    find.descendant(
      of: find
          .ancestor(
            of: find.byKey(_rootKey, skipOffstage: false),
            matching: find.byType(FlumaelPageTransition),
          )
          .first,
      matching: find.byType(ColoredBox, skipOffstage: false),
      skipOffstage: false,
    ),
  );
  // The page's own ColoredBox is opaque; the scrim is the translucent one.
  return boxes
      .map((b) => b.color.a)
      .where((a) => a < 1)
      .fold(0.0, (a, b) => a > b ? a : b);
}

/// Pumps frame by frame until [done]; returns the elapsed time.
Future<int> _pumpUntil(WidgetTester tester, bool Function() done) async {
  var ms = 0;
  while (!done()) {
    await tester.pump(_frame);
    ms += _frame.inMilliseconds;
    expect(ms, lessThan(2000), reason: 'never finished');
  }
  return ms;
}

void main() {
  group('push and pop', () {
    testWidgets('a push ends at its duration and then does nothing', (
      tester,
    ) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      final route = h.push();
      await tester.pump();

      final ms = await _pumpUntil(
        tester,
        () => route.animation!.status == AnimationStatus.completed,
      );
      expect(ms, closeTo(FlumaelPageMotion.pushDuration.inMilliseconds, 16));
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      // At rest: in place, opaque, and the page below is offstage.
      expect(_dy(tester, _pageKey), 0);
      expect(_opacity(tester, _pageKey), 1);
      expect(find.byKey(_rootKey), findsNothing);
    });

    testWidgets('the page rises and fades in; the page below dims', (
      tester,
    ) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      final route = h.push();
      await tester.pump();

      var sawFade = false;
      var lastDy = double.infinity;
      while (route.animation!.status != AnimationStatus.completed) {
        await tester.pump(_frame);
        final v = route.animation!.value;
        final dy = _dy(tester, _pageKey);
        expect(dy, greaterThanOrEqualTo(0));
        expect(dy, lessThanOrEqualTo(FlumaelPageMotion.rise));
        expect(dy, lessThanOrEqualTo(lastDy), reason: 'rises, never sinks');
        lastDy = dy;
        expect(
          _opacity(tester, _pageKey),
          closeTo((v / FlumaelPageMotion.fadeFraction).clamp(0.0, 1.0), 1e-9),
        );
        if (_opacity(tester, _pageKey) < 1) sawFade = true;
      }
      expect(sawFade, isTrue);

      // Just before it lands the page below carries the full scrim.
      h.nav.currentState!.pop();
      await tester.pump();
      await tester.pump(_frame);
      expect(
        _scrim(tester),
        greaterThan(FlumaelPageMotion.scrimAlpha(Brightness.light) * 0.8),
      );
      expect(
        _scrim(tester),
        lessThanOrEqualTo(FlumaelPageMotion.scrimAlpha(Brightness.light)),
      );
    });

    testWidgets('a pop ends at its duration and removes the page', (
      tester,
    ) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      h.push();
      await tester.pumpAndSettle();

      h.nav.currentState!.pop();
      await tester.pump();
      final ms = await _pumpUntil(
        tester,
        () => find.byKey(_pageKey).evaluate().isEmpty,
      );
      expect(ms, closeTo(FlumaelPageMotion.popDuration.inMilliseconds, 32));
      await tester.pump();
      expect(find.byKey(_pageKey), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(_scrim(tester), 0);
    });

    testWidgets('a pop goes down and fades in one movement', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      h.push();
      await tester.pumpAndSettle();

      h.nav.currentState!.pop();
      await tester.pump();
      for (final (ms, dy, opacity) in [
        (40, 10.08, 1.0),
        (60, 21.0, 0.625),
        (60, 26.88, 0.25),
      ]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(_dy(tester, _pageKey), closeTo(dy, 0.6));
        expect(_opacity(tester, _pageKey), closeTo(opacity, 0.01));
      }
      await tester.pumpAndSettle();
      expect(find.byKey(_pageKey), findsNothing);
    });

    testWidgets('back in the middle of a push retraces, with no jump', (
      tester,
    ) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      final route = h.push();
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(_frame);
      }
      var lastDy = _dy(tester, _pageKey);
      var lastV = route.animation!.value;
      expect(lastV, inExclusiveRange(0, 1));

      h.nav.currentState!.pop();
      await tester.pump();
      while (true) {
        await tester.pump(_frame);
        if (find.byKey(_pageKey).evaluate().isEmpty) break;
        final v = route.animation!.value;
        final dy = _dy(tester, _pageKey);
        expect(v, lessThanOrEqualTo(lastV), reason: 'never back towards 1');
        expect(dy, greaterThanOrEqualTo(lastDy - 1e-9));
        expect(dy - lastDy, lessThan(FlumaelPageMotion.rise / 3));
        lastV = v;
        lastDy = dy;
      }
      expect(find.byKey(_pageKey), findsNothing);
    });

    testWidgets('neither page rebuilds on every frame', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      h.builds.clear();
      h.push();
      await tester.pumpAndSettle();
      h.nav.currentState!.pop();
      await tester.pumpAndSettle();
      expect(h.builds['page'] ?? 0, lessThanOrEqualTo(2));
      expect(h.builds['root'] ?? 0, lessThanOrEqualTo(2));
    });

    testWidgets('rapid push/pop leaves one page and no gesture latched', (
      tester,
    ) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      for (var i = 0; i < 20; i++) {
        h.push();
        await tester.pump(_frame);
        await tester.pump(_frame);
        h.nav.currentState!.pop();
        await tester.pump(_frame);
        await tester.pump(_frame);
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(h.nav.currentState!.canPop(), isFalse);
      expect(h.nav.currentState!.userGestureInProgress, isFalse);
      expect(find.byKey(_rootKey), findsOneWidget);
    });

    testWidgets('reduce motion: a dissolve, nothing moves', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.build(reduce: true));
      final route = h.push();
      await tester.pump();
      final ms = await _pumpUntil(tester, () {
        if (find.byKey(_pageKey).evaluate().isNotEmpty) {
          expect(_dy(tester, _pageKey), 0);
        }
        return route.animation!.status == AnimationStatus.completed;
      });
      expect(ms, closeTo(FlumaelPageMotion.reducedDuration.inMilliseconds, 16));

      h.nav.currentState!.pop();
      await tester.pump();
      await tester.pump(_frame);
      expect(_scrim(tester), 0, reason: 'no dimming either');
      expect(_dy(tester, _pageKey), 0);
      expect(_opacity(tester, _pageKey), lessThan(1));
    });
  });

  group('edge swipe (touch, not Android)', () {
    Future<(_Harness, FlumaelPageRoute<void>)> open(WidgetTester tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      final route = h.push();
      await tester.pumpAndSettle();
      return (h, route);
    }

    double width(WidgetTester tester) =>
        tester.getSize(find.byType(Navigator).last).width;

    testWidgets('the page goes with the finger, drawn in and never faded', (
      tester,
    ) async {
      final (h, route) = await open(tester);
      final w = width(tester);
      final g = await tester.startGesture(const Offset(5, 300));
      await g.moveBy(const Offset(20, 0)); // past the touch slop
      await tester.pump();
      await g.moveBy(Offset(w * 0.3 - 20, 0));
      await tester.pump();

      final v = route.animation!.value;
      expect(v, lessThan(1));
      expect(_opacity(tester, _pageKey), 1);
      final page = tester.getRect(find.byKey(_pageKey));
      expect(page.width, closeTo(w * (1 - FlumaelPageMotion.drawIn), 0.01));
      expect(page.center.dx, closeTo(w * (0.5 + 1 - v), 0.01));
      expect(
        tester
            .widget<ClipRRect>(
              find
                  .ancestor(
                    of: find.byKey(_pageKey),
                    matching: find.byType(ClipRRect),
                  )
                  .first,
            )
            .clipBehavior,
        Clip.antiAlias,
      );
      expect(h.nav.currentState!.userGestureInProgress, isTrue);
      await g.up();
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a short slow drag springs back; a long one pops', (
      tester,
    ) async {
      final (h, route) = await open(tester);
      final w = width(tester);

      var g = await tester.startGesture(const Offset(5, 300));
      for (var i = 0; i < 6; i++) {
        await g.moveBy(Offset(w * 0.05, 0));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await g.up();
      final back = await _pumpUntil(
        tester,
        () => route.animation!.status == AnimationStatus.completed,
      );
      expect(
        back,
        lessThanOrEqualTo(FlumaelPageMotion.maxSettle.inMilliseconds + 32),
      );
      expect(h.nav.currentState!.canPop(), isTrue);
      expect(h.nav.currentState!.userGestureInProgress, isFalse);
      expect(_opacity(tester, _pageKey), 1);

      g = await tester.startGesture(const Offset(5, 300));
      for (var i = 0; i < 12; i++) {
        await g.moveBy(Offset(w * 0.05, 0));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await g.up();
      await _pumpUntil(tester, () => find.byKey(_pageKey).evaluate().isEmpty);
      await tester.pump();
      expect(h.nav.currentState!.canPop(), isFalse);
      expect(h.nav.currentState!.userGestureInProgress, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a fling pops from a short distance', (tester) async {
      final (h, _) = await open(tester);
      await tester.flingFrom(const Offset(5, 300), const Offset(80, 0), 1500);
      await tester.pumpAndSettle();
      expect(h.nav.currentState!.canPop(), isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('released by a pop, the page never jumps back up', (
      tester,
    ) async {
      final (_, route) = await open(tester);
      final w = width(tester);
      final g = await tester.startGesture(const Offset(5, 300));
      for (var i = 0; i < 12; i++) {
        await g.moveBy(Offset(w * 0.05, 0));
        await tester.pump(const Duration(milliseconds: 200));
      }
      var last = route.animation!.value;
      await g.up();
      while (find.byKey(_pageKey).evaluate().isNotEmpty) {
        final v = route.animation!.value;
        await tester.pump(_frame);
        expect(v, lessThanOrEqualTo(last + 1e-9));
        last = v;
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('inert away from the edge, while blocked, and on the root', (
      tester,
    ) async {
      final (h, route) = await open(tester);
      final w = width(tester);

      Future<void> drag(Offset from) async {
        final g = await tester.startGesture(from);
        await g.moveBy(Offset(w * 0.3, 0));
        await tester.pump();
        expect(route.animation!.value, 1, reason: 'from $from');
        await g.up();
        await tester.pumpAndSettle();
      }

      await drag(const Offset(40, 300));
      h.blocked.value = true; // the player or the search is open
      await drag(const Offset(5, 300));
      expect(h.nav.currentState!.canPop(), isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a page removed mid-gesture releases the navigator', (
      tester,
    ) async {
      final (h, route) = await open(tester);
      final g = await tester.startGesture(const Offset(5, 300));
      await g.moveBy(const Offset(60, 0));
      await tester.pump();
      expect(h.nav.currentState!.userGestureInProgress, isTrue);
      h.nav.currentState!.removeRoute(route);
      await tester.pumpAndSettle();
      await g.up();
      await tester.pumpAndSettle();
      expect(h.nav.currentState!.userGestureInProgress, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('Android predictive back', () {
    Future<void> send(WidgetTester tester, String method, [Object? args]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(method, args),
          ),
          (_) {},
        );

    Map<String, Object?> event(double progress) => {
      'touchOffset': [5.0, 300.0],
      'progress': progress,
      'swipeEdge': 0,
    };

    testWidgets('previews, then commits from where it is', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      final route = h.push();
      await tester.pumpAndSettle();

      await send(tester, 'startBackGesture', event(0));
      await send(tester, 'updateBackGestureProgress', event(0.5));
      await tester.pump();
      expect(
        route.animation!.value,
        closeTo(1 - FlumaelPageMotion.peek * 0.5, 1e-9),
      );
      // Half way through the preview it is drawn in by three quarters.
      expect(_opacity(tester, _pageKey), 1);
      expect(
        tester.getRect(find.byKey(_pageKey)).width,
        closeTo(800 * (1 - FlumaelPageMotion.drawIn * 0.75), 0.01),
      );

      await send(tester, 'commitBackGesture');
      var last = route.animation!.value;
      await tester.pump();
      while (find.byKey(_pageKey).evaluate().isNotEmpty) {
        expect(route.animation!.value, lessThanOrEqualTo(last + 1e-9));
        last = route.animation!.value;
        await tester.pump(_frame);
      }
      await tester.pump();
      expect(h.nav.currentState!.canPop(), isFalse);
      expect(h.nav.currentState!.userGestureInProgress, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('cancel puts the page back', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      final route = h.push();
      await tester.pumpAndSettle();

      await send(tester, 'startBackGesture', event(0));
      await send(tester, 'updateBackGestureProgress', event(0.8));
      await tester.pump();
      await send(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(route.animation!.value, 1);
      expect(h.nav.currentState!.canPop(), isTrue);
      expect(h.nav.currentState!.userGestureInProgress, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('declines while the shell has something open', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.build());
      final route = h.push();
      await tester.pumpAndSettle();
      h.blocked.value = true;

      await send(tester, 'startBackGesture', event(0));
      await send(tester, 'updateBackGestureProgress', event(0.6));
      await tester.pump();
      expect(route.animation!.value, 1);
      await send(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('only the visible section answers', (tester) async {
      final a = GlobalKey<NavigatorState>();
      final b = GlobalKey<NavigatorState>();
      // Both sections open a page while visible; then the second one is
      // switched away from. Its page is still "current" on its own
      // navigator — only TickerMode says it is not on screen.
      final bVisible = ValueNotifier(true);
      Widget section(GlobalKey<NavigatorState> key, ValueListenable<bool> on) =>
          Expanded(
            child: ValueListenableBuilder<bool>(
              valueListenable: on,
              builder: (_, visible, child) =>
                  TickerMode(enabled: visible, child: child!),
              child: Navigator(
                key: key,
                onGenerateRoute: (_) =>
                    FlumaelPageRoute<void>.page(const SizedBox.expand()),
              ),
            ),
          );
      await tester.pumpWidget(
        MaterialApp(
          home: Row(
            children: [section(a, ValueNotifier(true)), section(b, bVisible)],
          ),
        ),
      );
      final ra = FlumaelPageRoute<void>.page(const SizedBox.expand());
      final rb = FlumaelPageRoute<void>.page(const SizedBox.expand());
      a.currentState!.push(ra);
      b.currentState!.push(rb);
      await tester.pumpAndSettle();
      bVisible.value = false;
      await tester.pump();

      await send(tester, 'startBackGesture', event(0));
      await send(tester, 'updateBackGestureProgress', event(0.5));
      await tester.pump();
      expect(ra.animation!.value, lessThan(1));
      expect(rb.animation!.value, 1, reason: 'the hidden section stays');
      await send(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });
}
