import 'dart:math' as math;

import 'package:flumael/navigation/back_follow.dart';
import 'package:flumael/navigation/shell_keys.dart';
import 'package:flumael/navigation/widgets/page_colours.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// How a page arrives: it rises a little and settles onto the pile, fading in
/// over the first part of the rise; the page underneath stays where it is and
/// dims slightly. Closed, it goes down and fades in one movement. One opened
/// from a cover comes with it ([CoverJourney]).
///
/// Every number lives here so the tests read the shipped values instead of
/// restating them.
abstract final class FlumaelPageMotion {
  static const Duration pushDuration = Duration(milliseconds: 320);
  static const Duration popDuration = Duration(milliseconds: 200);

  /// Reduce motion: an incoming-only dissolve, nothing moves.
  static const Duration reducedDuration = Duration(milliseconds: 150);

  /// How far below its place the page starts, in logical pixels.
  static const double rise = 28;

  /// The page is fully opaque after this fraction of the animation.
  static const double fadeFraction = 0.3;

  /// Going, it starts to fade almost at once, and is gone as it stops.
  static const double fadeOutFraction = 0.8;

  static const Curve curve = Curves.easeOutCubic;

  /// Read backwards: down from the first frame, slower to the end.
  static final Curve reverseCurve = Curves.decelerate.flipped;

  /// The page underneath is covered by black at this opacity once the new
  /// page has landed: a flat fill, never an `Opacity`.
  static double scrimAlpha(Brightness brightness) =>
      brightness == Brightness.dark ? 0.24 : 0.06;

  /// The iOS-style edge swipe starts this close to the leading edge.
  static const double edgeWidth = 20;

  /// A release faster than this — in page widths per second — decides the
  /// swipe on its own: toward the edge it pops, back it stays.
  static const double flingVelocity = 1.0;

  /// A slow release pops once the page is at or below this value.
  static const double commitThreshold = 0.5;

  /// The remaining travel after a release runs this long at most / least.
  static const Duration minSettle = Duration(milliseconds: 120);
  static const Duration maxSettle = Duration(milliseconds: 320);

  /// Android's predictive back only previews: a full swipe takes the page
  /// this far towards gone, as it does the player.
  static const double peek = BackFollow.peek;

  /// Under a finger the page draws in over the first [peek] of its way: this
  /// much smaller, its corners this round. The rest of the way it only slides.
  static const double drawIn = 0.1;
  static const double drawnCorner = FlumaelShape.xl;

  /// How far in a page is drawn at [v] of its way under a finger, 0 to 1:
  /// quickly at first, as the player ([BackFollow.drawnIn]).
  static double drawnAt(double v) {
    final rest = 1 - ((1 - v) / peek).clamp(0.0, 1.0);
    return 1 - rest * rest;
  }

  static const Duration predictiveCommit = Duration(milliseconds: 220);
  static const Duration predictiveCancel = Duration(milliseconds: 200);

  /// How long the rest of a released swipe takes, so the page leaves at
  /// the speed of the finger: easeOutCubic starts at three times its
  /// average speed, hence the 3.
  static Duration settleDuration(double remainingPx, double velocityPx) {
    final v = velocityPx.abs();
    if (v < 1) return maxSettle;
    final ms = 3 * remainingPx / v * 1000;
    return Duration(
      milliseconds: ms
          .clamp(
            minSettle.inMilliseconds.toDouble(),
            maxSettle.inMilliseconds.toDouble(),
          )
          .round(),
    );
  }

  /// Whether a swipe released at animation value [value], moving at
  /// [velocity] page widths per second (positive = towards closing), pops.
  static bool shouldPop(double value, double velocity) {
    if (velocity >= flingVelocity) return true;
    if (velocity <= -flingVelocity) return false;
    return value <= commitThreshold;
  }
}

/// Draws a page at [animation] and the page it covers at
/// [secondaryAnimation].
///
/// Cheap by construction: a translate and, while it is below 1, one
/// opacity on the incoming page; a flat colour over the outgoing one. Only
/// under a finger is the page drawn smaller, and its corners cut. Built on
/// every tick of either animation, so it creates nothing per build: the
/// curves live in its state.
class FlumaelPageTransition extends StatefulWidget {
  final Animation<double> animation;
  final Animation<double> secondaryAnimation;

  /// A back gesture drives the value: the page draws in and goes with the
  /// finger to the side, whole, and the one before is seen round it.
  final bool tracking;

  /// Reduce motion: dissolve only.
  final bool reduce;

  /// The page's own parts move, by the cover it was opened from.
  final bool carried;

  /// The page over this one comes and goes over something else, which is seen
  /// through here.
  final bool unseen;
  final Widget child;

  const FlumaelPageTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
    this.tracking = false,
    this.reduce = false,
    this.carried = false,
    this.unseen = false,
  });

  @override
  State<FlumaelPageTransition> createState() => _FlumaelPageTransitionState();
}

class _FlumaelPageTransitionState extends State<FlumaelPageTransition> {
  late CurvedAnimation _in;
  late CurvedAnimation _under;
  late CurvedAnimation _fade;

  @override
  void initState() {
    super.initState();
    _in = _curve(widget.animation);
    _fade = _opacity(widget.animation);
    _under = _curve(widget.secondaryAnimation);
  }

  // CurvedAnimation keeps the curve it started with until the animation
  // completes or dismisses, so a pop in the middle of a push retraces the
  // push's curve instead of jumping to the pop's.
  static CurvedAnimation _curve(Animation<double> parent) => CurvedAnimation(
    parent: parent,
    curve: FlumaelPageMotion.curve,
    reverseCurve: FlumaelPageMotion.reverseCurve,
  );

  static CurvedAnimation _opacity(Animation<double> parent) => CurvedAnimation(
    parent: parent,
    curve: const Interval(0, FlumaelPageMotion.fadeFraction),
    reverseCurve: const Interval(0, FlumaelPageMotion.fadeOutFraction),
  );

  @override
  void didUpdateWidget(FlumaelPageTransition old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      _in.dispose();
      _in = _curve(widget.animation);
      _fade.dispose();
      _fade = _opacity(widget.animation);
    }
    if (old.secondaryAnimation != widget.secondaryAnimation) {
      _under.dispose();
      _under = _curve(widget.secondaryAnimation);
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _under.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.animation.value;
    final held = widget.tracking && !widget.reduce;
    final double opacity;
    var dy = 0.0;
    // Of the page's width.
    var dx = 0.0;
    if (widget.unseen) {
      opacity = 0;
    } else if (widget.carried) {
      opacity = 1;
    } else if (widget.reduce) {
      opacity = v;
    } else if (held) {
      opacity = 1;
      dx = 1 - v;
    } else {
      opacity = _fade.value;
      dy = FlumaelPageMotion.rise * (1 - _in.value);
    }
    final drawn = held ? FlumaelPageMotion.drawnAt(v) : 0.0;

    // The page underneath: dimmed by a flat fill while something covers it.
    final s = widget.reduce ? 0.0 : _under.value;
    final Widget scrim = s > 0
        ? ColoredBox(
            color: Color.fromRGBO(
              0,
              0,
              0,
              FlumaelPageMotion.scrimAlpha(Theme.of(context).brightness) * s,
            ),
          )
        : const SizedBox.shrink();

    // The structure never changes between frames — only values do — so
    // the page below is never re-parented. An Opacity at 1 paints its
    // child directly, with no layer.
    return Opacity(
      opacity: opacity,
      child: FractionalTranslation(
        translation: Offset(
          Directionality.of(context) == TextDirection.rtl ? -dx : dx,
          0,
        ),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.translationValues(0, dy, 0)
            ..scaleByDouble(
              1 - FlumaelPageMotion.drawIn * drawn,
              1 - FlumaelPageMotion.drawIn * drawn,
              1,
              1,
            ),
          child: ClipRRect(
            clipBehavior: drawn > 0 ? Clip.antiAlias : Clip.none,
            borderRadius: BorderRadius.circular(
              FlumaelPageMotion.drawnCorner * drawn,
            ),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                widget.child,
                Positioned.fill(child: IgnorePointer(child: scrim)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts [FlumaelPageTransition] on routes that aren't [FlumaelPageRoute]
/// (a stray `MaterialPageRoute`), so every page looks the same. It has no
/// back gestures of its own — push [FlumaelPageRoute] / [FlumaelPage].
class FlumaelPageTransitionsBuilder extends PageTransitionsBuilder {
  const FlumaelPageTransitionsBuilder();

  @override
  Duration get transitionDuration => FlumaelPageMotion.pushDuration;

  @override
  Duration get reverseTransitionDuration => FlumaelPageMotion.popDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FlumaelPageTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      tracking: route.popGestureInProgress,
      reduce: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      child: PageColours(child: child),
    );
  }
}

/// The search under a page opened from it: it takes the place of the page
/// before while [seen].
class UnderSearch {
  final bool Function() seen;

  /// The page's cover starts from its results.
  final bool holdsCover;

  const UnderSearch({required this.seen, this.holdsCover = false});
}

/// The transition, the durations and the back gestures, shared by
/// [FlumaelPageRoute] (imperative pushes) and [FlumaelPage] (go_router).
mixin FlumaelRouteTransitionMixin<T> on PageRoute<T> {
  Widget buildContent(BuildContext context);

  bool _reduce = false;

  /// The page is in its place from its first frame: what was open over the
  /// pages goes, and shows it.
  bool get settled => false;

  /// The cover the page is opened from; null for a page that comes by itself.
  CoverStart? get from => null;

  /// The search the page is opened from; null for any other page.
  UnderSearch? get search => null;

  FlumaelRouteTransitionMixin<dynamic>? _next;

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    _next = nextRoute is FlumaelRouteTransitionMixin ? nextRoute : null;
    super.didChangeNext(nextRoute);
  }

  CoverJourney? _journey;

  /// Its cover, over the window, where it starts from out of the pages.
  OverlayEntry? _over;

  /// True from the first touch of a back gesture until the page has
  /// settled (popped or back in place): the page goes with the finger
  /// meanwhile.
  bool _tracking = false;

  @override
  void install() {
    // Read before the controller is created with the durations below. A
    // route keeps the choice it was pushed with.
    _reduce = MediaQuery.maybeDisableAnimationsOf(navigator!.context) ?? false;
    super.install();
    if (settled) controller!.value = 1;
    if (from case final from? when !settled && !_reduce) {
      controller!
        ..duration = CoverJourney.openDuration
        ..reverseDuration = CoverJourney.closeDuration;
      final journey = _journey = CoverJourney(
        from,
        controller!,
        navigator: navigator!,
        tracking: () => _tracking,
        alone: _leavesAlone,
        under: search?.holdsCover ?? false,
      );
      if (journey.outside) {
        _over = OverlayEntry(builder: (_) => TravellingCover(journey: journey));
        from.navigator?.overlay?.insert(_over!);
      }
    }
  }

  /// The page is about to go: with its cover, if it still can.
  void _leaving() {
    if (_journey case final journey?) {
      controller!.reverseDuration = journey.leave()
          ? CoverJourney.closeDuration
          : FlumaelPageMotion.popDuration;
    }
  }

  /// The list under the page no longer has its cover in sight: it goes as any
  /// other page, from the start.
  void _leavesAlone() {
    final c = controller!..reverseDuration = FlumaelPageMotion.popDuration;
    if (!_tracking && c.status == AnimationStatus.reverse) c.reverse();
  }

  @override
  bool didPop(T? result) {
    _leaving();
    return super.didPop(result);
  }

  @override
  Duration get transitionDuration => _reduce
      ? FlumaelPageMotion.reducedDuration
      : FlumaelPageMotion.pushDuration;

  @override
  Duration get reverseTransitionDuration => _reduce
      ? FlumaelPageMotion.reducedDuration
      : FlumaelPageMotion.popDuration;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  // A sheet or a dialog over the page must not dim it a second time.
  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is PageRoute && !nextRoute.fullscreenDialog;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    Widget page = PageColours(child: buildContent(context));
    if (_journey case final journey?) {
      page = CoverJourneyScope(journey: journey, child: page);
    }
    return Semantics(scopesRoute: true, explicitChildNodes: true, child: page);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final journey = _journey;
    final page = FlumaelPageTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      tracking: _tracking,
      reduce: _reduce,
      carried: journey?.carries ?? false,
      unseen: _next?.search?.seen() ?? false,
      child: _FlumaelBackGestures(route: this, child: child),
    );
    if (journey == null || _over != null) return page;
    return Stack(
      fit: StackFit.expand,
      children: [
        page,
        TravellingCover(journey: journey),
      ],
    );
  }

  // ── back gestures ──

  /// Whether a back gesture may start now: this is the page on top of its
  /// navigator, it can pop and isn't mid-animation, its section is the
  /// visible one (the others keep a "current" route too), and nothing is
  /// open over the pages.
  bool _gestureAllowed(BuildContext context) =>
      isCurrent &&
      popGestureEnabled &&
      TickerMode.valuesOf(context).enabled &&
      !ShellBackScope.isBlocked(context);

  void _startGesture() {
    _leaving();
    _tracking = true;
    navigator!.didStartUserGesture();
  }

  void _gestureTo(double value) {
    if (!isCurrent) return;
    controller!.value = value.clamp(0.0, 1.0);
  }

  /// Ends a gesture from where it is. Never through the framework's
  /// `handleCommitBackGesture`, which restarts the reverse from 1 — a jump
  /// back to the fully open page before it leaves.
  void _endGesture({required bool pop, required Duration duration}) {
    final c = controller!;
    if (pop && isCurrent) {
      navigator!.pop();
      if (c.isAnimating || c.value > 0) {
        c.animateBack(0, duration: duration, curve: Curves.easeOutCubic);
      }
    } else if (!pop) {
      c.animateTo(1, duration: duration, curve: Curves.easeOutCubic);
    }
    if (c.isAnimating) {
      late final AnimationStatusListener listener;
      listener = (status) {
        if (status.isAnimating) return;
        c.removeStatusListener(listener);
        _stopGesture();
      };
      c.addStatusListener(listener);
    } else {
      _stopGesture();
    }
  }

  void _stopGesture() {
    if (!_tracking) return;
    _tracking = false;
    // No rebuild needed: at rest (value 1) both mappings draw the same
    // page, and a popped page is gone.
    navigator?.didStopUserGesture();
  }

  @override
  void dispose() {
    // Never leave the navigator believing a gesture is still running.
    _stopGesture();
    _journey?.dispose();
    _over
      ?..remove()
      ..dispose();
    super.dispose();
  }
}

/// A page pushed imperatively.
class FlumaelPageRoute<T> extends PageRoute<T>
    with FlumaelRouteTransitionMixin<T> {
  final WidgetBuilder builder;

  @override
  bool get maintainState => true;

  @override
  final bool settled;

  @override
  final CoverStart? from;

  @override
  final UnderSearch? search;

  FlumaelPageRoute({
    required this.builder,
    super.settings,
    super.fullscreenDialog,
    this.settled = false,
    this.from,
    this.search,
  });

  /// Shorthand for a page that needs no context.
  FlumaelPageRoute.page(
    Widget child, {
    RouteSettings? settings,
    bool settled = false,
    CoverStart? from,
    UnderSearch? search,
  }) : this(
         builder: (_) => child,
         settings: settings,
         settled: settled,
         from: from,
         search: search,
       );

  @override
  Widget buildContent(BuildContext context) => builder(context);

  @override
  String get debugLabel => '${super.debugLabel}(${settings.name})';
}

/// A go_router page (`pageBuilder:`), so declarative pushes get the same
/// route as imperative ones.
class FlumaelPage<T> extends Page<T> {
  final Widget child;

  const FlumaelPage({
    required this.child,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
  });

  @override
  Route<T> createRoute(BuildContext context) => _PageBasedFlumaelRoute<T>(this);
}

class _PageBasedFlumaelRoute<T> extends PageRoute<T>
    with FlumaelRouteTransitionMixin<T> {
  _PageBasedFlumaelRoute(FlumaelPage<T> page) : super(settings: page);

  FlumaelPage<T> get _page => settings as FlumaelPage<T>;

  @override
  Widget buildContent(BuildContext context) => _page.child;

  @override
  bool get maintainState => true;

  @override
  String get debugLabel => '${super.debugLabel}(${_page.name})';
}

/// The page's back gestures: an edge swipe on touch screens (not on
/// Android, whose system gesture owns the edges) and Android's predictive
/// back. Both move the same controller, and both end through
/// [FlumaelRouteTransitionMixin._endGesture].
class _FlumaelBackGestures extends StatefulWidget {
  final FlumaelRouteTransitionMixin<dynamic> route;
  final Widget child;

  const _FlumaelBackGestures({required this.route, required this.child});

  @override
  State<_FlumaelBackGestures> createState() => _FlumaelBackGesturesState();
}

class _FlumaelBackGesturesState extends State<_FlumaelBackGestures>
    with WidgetsBindingObserver {
  HorizontalDragGestureRecognizer? _drag;
  double _dragged = 0;
  bool _predictive = false;

  FlumaelRouteTransitionMixin<dynamic> get _route => widget.route;

  bool get _edgeSwipe => defaultTargetPlatform != TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_edgeSwipe) {
      _drag =
          HorizontalDragGestureRecognizer(
              debugOwner: this,
              supportedDevices: const {
                PointerDeviceKind.touch,
                PointerDeviceKind.stylus,
                PointerDeviceKind.invertedStylus,
              },
            )
            ..onStart = _onStart
            ..onUpdate = _onUpdate
            ..onEnd = _onEnd
            ..onCancel = _onCancel;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _drag?.dispose();
    super.dispose();
  }

  // ── edge swipe ──

  bool get _rtl => Directionality.of(context) == TextDirection.rtl;
  double get _width => math.max(1, context.size?.width ?? 1);

  void _onPointerDown(PointerDownEvent event) {
    if (_route._gestureAllowed(context)) _drag!.addPointer(event);
  }

  void _onStart(DragStartDetails _) {
    // The gate is checked again: the page may have stopped being current
    // between the touch and the start of the drag.
    if (!_route._gestureAllowed(context)) return;
    _dragged = 0;
    _route._startGesture();
  }

  void _onUpdate(DragUpdateDetails d) {
    if (!_route._tracking) return;
    _dragged += _rtl ? -d.primaryDelta! : d.primaryDelta!;
    _route._gestureTo(1 - math.max(0, _dragged) / _width);
  }

  void _onEnd(DragEndDetails d) {
    if (!_route._tracking) return;
    final velocityPx = (_rtl ? -1.0 : 1.0) * (d.primaryVelocity ?? 0);
    final value = _route.animation!.value;
    final pop = FlumaelPageMotion.shouldPop(value, velocityPx / _width);
    final remaining = (pop ? value : 1 - value) * _width;
    _route._endGesture(
      pop: pop,
      duration: FlumaelPageMotion.settleDuration(remaining, velocityPx),
    );
  }

  void _onCancel() {
    if (!_route._tracking) return;
    _route._endGesture(pop: false, duration: FlumaelPageMotion.minSettle);
  }

  // ── Android predictive back ──

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (!mounted || !_route._gestureAllowed(context)) return false;
    _predictive = true;
    _route._startGesture();
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (!_predictive) return;
    _route._gestureTo(1 - FlumaelPageMotion.peek * backEvent.progress);
  }

  @override
  void handleCommitBackGesture() {
    if (!_predictive) return;
    _predictive = false;
    _route._endGesture(pop: true, duration: FlumaelPageMotion.predictiveCommit);
  }

  @override
  void handleCancelBackGesture() {
    if (!_predictive) return;
    _predictive = false;
    _route._endGesture(
      pop: false,
      duration: FlumaelPageMotion.predictiveCancel,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_edgeSwipe) return widget.child;
    final pad = MediaQuery.paddingOf(context);
    final edge = math.max(
      FlumaelPageMotion.edgeWidth,
      _rtl ? pad.right : pad.left,
    );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          width: edge,
          top: 0,
          bottom: 0,
          child: Listener(
            onPointerDown: _onPointerDown,
            behavior: HitTestBehavior.translucent,
          ),
        ),
      ],
    );
  }
}
