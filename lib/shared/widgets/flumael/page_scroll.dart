import 'dart:math' as math;

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/head_bar.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_pull.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// What every page starts with, from the shell: its bar on a phone, beside a
/// sidebar a little air. It is the first thing of the page's own scroll view
/// ([PageScroll]), so it goes away with the page.
class PageBar extends InheritedWidget {
  /// Null: nothing, for a part of a page that has it above.
  final WidgetBuilder? builder;

  /// The bar is only room above the page, [air] of it: a page that starts
  /// in a colour of its own does without it ([PageScroll.head]).
  final bool bare;

  const PageBar({
    super.key,
    required this.builder,
    this.bare = false,
    required super.child,
  });

  static const double air = 24;

  /// Whether the page is a pane with nothing over it.
  static bool bareOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageBar>()?.bare ?? false;

  static WidgetBuilder? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageBar>()?.builder;

  /// The bar over [child], for a page whose parts scroll by themselves.
  static Widget over(BuildContext context, {required Widget child}) {
    final builder = of(context);
    if (builder == null) return child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Builder(builder: builder),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: PageBar(builder: null, child: child),
          ),
        ),
      ],
    );
  }

  @override
  bool updateShouldNotify(PageBar old) =>
      old.builder != builder || old.bare != bare;
}

/// What a page of sections puts after the bar of each of them: its tabs. The
/// bar and the tabs keep their state from one section to the next, and only what
/// is under them moves ([SectionSlivers]).
class PageLead extends InheritedWidget {
  final GlobalKey headKey;
  final Widget lead;

  const PageLead({
    super.key,
    required this.headKey,
    required this.lead,
    required super.child,
  });

  static PageLead? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageLead>();

  @override
  bool updateShouldNotify(PageLead old) => true;
}

/// The top of a page about one thing, in the colour of [cover]
/// ([CoverScope.header]): it fills the pane from edge to edge, the bar
/// included, and what follows is a sheet that rises into it.
@immutable
class PageHead {
  final ArtworkRef? cover;
  final Widget child;

  /// What the way back to the top holds once the header is gone; null for the
  /// arrow alone. The header then ends with its main button.
  final HeadBrief? brief;

  const PageHead({required this.cover, required this.child, this.brief});

  /// The sheet's corners go round those of a list, which stands on the page's
  /// line and as far from the sheet's top: concentric.
  static double cornerOf(BuildContext context) =>
      FlumaelShape.l + PageInset.of(context);
}

/// Asks the page on screen to go back to its top, as its arrow does.
abstract final class PageTop {
  static final ValueNotifier<int> _asked = ValueNotifier(0);

  static void ask() => _asked.value++;
}

/// The scroll view of a page: the bar, the page's [slivers], the room at its
/// end, and once the page is read down a way back to its top.
class PageScroll extends StatefulWidget {
  final List<Widget> slivers;

  /// Pulled down from its top, the page is read again ([PagePull]).
  final RefreshCallback? onRefresh;

  /// What the page starts with, when it has a colour of its own. The slivers
  /// then start [PageInset] under the top of their sheet.
  final PageHead? head;

  /// Where the page is a pane with nothing over it, how far from its top the
  /// slivers start; null for [PageBar.air].
  final double? air;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  const PageScroll({
    super.key,
    required this.slivers,
    this.onRefresh,
    this.head,
    this.air,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  });

  @override
  State<PageScroll> createState() => _PageScrollState();
}

class _PageScrollState extends State<PageScroll> {
  /// How much of the page has to be gone, in heights of what is seen of it,
  /// for the way back to show, and in a tall window how much at most.
  static const double _far = 0.75;
  static const double _farthest = 600;

  /// Shown, it stays until the page's top is this near: who turns back half
  /// way still has it.
  static const double _near = 100;

  final ValueNotifier<bool> _away = ValueNotifier(false);
  ScrollPosition? _position;
  final GlobalKey _headKey = GlobalKey();
  final GlobalKey _groundKey = GlobalKey();

  /// Whether the head is what lies under the system's clock.
  final ValueNotifier<bool> _onHead = ValueNotifier(true);

  @override
  void initState() {
    super.initState();
    PageTop._asked.addListener(_onAsked);
  }

  /// Every page there is hears of it; the one in sight answers.
  void _onAsked() {
    if (TickerMode.valuesOf(context).enabled &&
        ModalRoute.of(context)?.isCurrent != false) {
      _toTop();
    }
  }

  @override
  void dispose() {
    PageTop._asked.removeListener(_onAsked);
    _away.dispose();
    _onHead.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    // A page that ends sooner says so while it is laid out, when nothing can be
    // measured; its scroll view then goes back, and says that too.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      return false;
    }
    _position = switch (n.context) {
      final context? => Scrollable.maybeOf(context)?.position,
      null => null,
    };
    final head = _headKey.currentContext?.size;
    // How far the sheet is from the system's clock.
    final sheet = head == null
        ? null
        : head.height -
              PageInset.of(context) -
              n.metrics.pixels -
              MediaQuery.paddingOf(context).top;
    if (sheet != null) _onHead.value = sheet > 0;
    _away.value = sheet != null && widget.head?.brief != null
        // The header's last line is gone.
        ? sheet < PageInset.of(context)
        : n.metrics.pixels >
              (_away.value
                  ? _near
                  : math.min(n.metrics.viewportDimension * _far, _farthest));
    return false;
  }

  void _toTop() {
    final position = _position;
    if (position == null || position.pixels <= 0) return;
    final duration = FlumaelMotion.move(context, FlumaelMotion.surfaceIn);
    if (duration == Duration.zero) {
      position.jumpTo(0);
      return;
    }
    // From far down only the last of the way is travelled: a long list would
    // build all of its rows on the way.
    final near = position.viewportDimension * 2;
    if (position.pixels > near) position.jumpTo(near);
    position.animateTo(0, duration: duration, curve: FlumaelMotion.curve);
  }

  @override
  Widget build(BuildContext context) {
    final bar = PageBar.of(context);
    final lead = PageLead.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final refresh = widget.onRefresh;
    final outer = MediaQuery.of(context);

    final head = widget.head;
    final bare = head != null && PageBar.bareOf(context);

    // Opened from a cover: the header and the sheet arrive apart.
    final journey = head == null ? null : CoverJourneyScope.maybeOf(context);
    final rise = journey == null
        ? null
        : SheetRise(
            journey: journey,
            header: _headKey,
            page: _groundKey,
            inset: PageInset.of(context),
          );

    final air = PageBar.bareOf(context) ? widget.air : null;
    Widget start = Column(
      key: lead?.headKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (air != null)
          SizedBox(height: air)
        else if (bar != null && !bare)
          MediaQuery(
            data: outer,
            child: Builder(builder: bar),
          ),
        ?lead?.lead,
        if (head != null)
          Padding(
            padding: EdgeInsets.fromLTRB(
              PageInset.of(context),
              bare ? PageInset.of(context) : 0,
              PageInset.of(context),
              // Its own, and the sheet's.
              2 * PageInset.of(context),
            ),
            child: head.child,
          ),
      ],
    );
    if (head != null) {
      start = CoverScope.header(
        key: _headKey,
        artwork: head.cover,
        child: _HeadGround(
          rise: rise,
          child: journey == null
              ? start
              : FadeTransition(opacity: journey.words, child: start),
        ),
      );
    }

    Widget view(ScrollPhysics? physics) => CustomScrollView(
      physics: physics,
      keyboardDismissBehavior: widget.keyboardDismissBehavior,
      slivers: [
        SliverToBoxAdapter(child: start),
        if (lead != null)
          SectionSlivers(slivers: widget.slivers)
        else
          for (final sliver in widget.slivers)
            if (rise != null)
              SliverRise(rise: rise, sliver: sliver)
            else
              sliver,
        const PageEnd(),
      ],
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (rise != null)
          KeyedSubtree(
            key: _groundKey,
            child: _JourneyGround(rise: rise, cover: head!.cover),
          ),
        NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: refresh == null
                ? view(null)
                : PagePull(
                    onRefresh: refresh,
                    top: top,
                    ground: head == null
                        ? null
                        : (child) => CoverScope.header(
                            artwork: head.cover,
                            child: child,
                          ),
                    builder: (_, physics) => view(physics),
                  ),
          ),
        ),
        // The system's clock and signs stay readable over what scrolls.
        if (top > 0)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top,
            child: IgnorePointer(
              child: head == null
                  ? ColoredBox(
                      color: FlumaelTokens.of(
                        context,
                      ).ground.withValues(alpha: clockOpacity),
                    )
                  : FadeTransition(
                      opacity: journey?.head ?? kAlwaysCompleteAnimation,
                      child: CoverScope.header(
                        artwork: head.cover,
                        child: ValueListenableBuilder(
                          valueListenable: _onHead,
                          builder: (context, onHead, _) =>
                              _HeadClock(onHead: onHead),
                        ),
                      ),
                    ),
            ),
          ),
        Positioned(
          top: top,
          left: 0,
          right: 0,
          child: ValueListenableBuilder(
            valueListenable: _away,
            builder: (context, away, _) => switch (head?.brief) {
              null => Padding(
                padding: const EdgeInsets.only(top: FlumaelTokens.inlineGap),
                child: Center(
                  child: _ToTop(shown: away, onTap: _toTop),
                ),
              ),
              final brief => HeadBar(brief: brief, shown: away, onTap: _toTop),
            },
          ),
        ),
      ],
    );
  }
}

/// The clock's ground on a page with a header: it goes from the header's colour
/// to the page's as the one scrolls away. Only that is animated: the colours
/// themselves turn in steps with the album's, and a fade of its own at each
/// step would leave it behind the header it stands on.
class _HeadClock extends StatelessWidget {
  final bool onHead;

  const _HeadClock({required this.onHead});

  @override
  Widget build(BuildContext context) {
    final head = FlumaelTokens.of(context).ground;
    final page = FlumaelTokens.page(context).ground;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: onHead ? 1 : 0),
      duration: FlumaelMotion.swap(context, FlumaelMotion.state),
      builder: (context, share, _) => ColoredBox(
        color: Color.lerp(page, head, share)!.withValues(alpha: clockOpacity),
      ),
    );
  }
}

/// The ground of a [PageHead], down to the round corners of the sheet under
/// it. The sheet is the page itself, so its corners are what is painted round
/// them, a little past this box.
class _HeadGround extends StatelessWidget {
  final SheetRise? rise;
  final Widget child;

  const _HeadGround({required this.rise, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HeadPainter(
      color: FlumaelTokens.of(context).ground,
      sheet: PageInset.of(context),
      corner: PageHead.cornerOf(context),
      rise: rise,
    ),
    child: child,
  );
}

/// What a page opened from a cover stands on: [RisingGround].
class _JourneyGround extends StatelessWidget {
  final SheetRise rise;
  final ArtworkRef? cover;

  const _JourneyGround({required this.rise, required this.cover});

  @override
  Widget build(BuildContext context) {
    final sheet = Theme.of(context).scaffoldBackgroundColor;
    return CoverScope.header(
      artwork: cover,
      child: Builder(
        builder: (context) => CustomPaint(
          painter: RisingGround(
            rise: rise,
            head: FlumaelTokens.of(context).ground,
            sheet: sheet,
            corner: PageHead.cornerOf(context),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _HeadPainter extends CustomPainter {
  final Color color;

  /// How much of the box is the sheet's.
  final double sheet;
  final double corner;

  /// On the way of a cover the page paints both the colour and the sheet.
  final SheetRise? rise;

  _HeadPainter({
    required this.color,
    required this.sheet,
    required this.corner,
    required this.rise,
  }) : super(repaint: rise?.journey.progress);

  /// Over the box too, for a page pulled past its start.
  static const double _over = 1000;

  @override
  void paint(Canvas canvas, Size size) {
    if (rise?.now != null) return;
    final top = size.height - sheet;
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Rect.fromLTRB(0, -_over, size.width, top + corner))
        ..addRRect(
          RRect.fromLTRBAndCorners(
            0,
            top,
            size.width,
            top + corner,
            topLeft: Radius.circular(corner),
            topRight: Radius.circular(corner),
          ),
        ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_HeadPainter old) =>
      old.color != color || old.sheet != sheet || old.corner != corner;
}

/// The way back to the top of a page.
class _ToTop extends StatelessWidget {
  final bool shown;
  final VoidCallback onTap;

  const _ToTop({required this.shown, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final label = AppLocalizations.of(context).commonBackToTop;
    return IgnorePointer(
      ignoring: !shown,
      // Over the page, so out of the order in which Tab goes through it.
      child: ExcludeFocus(
        child: SpringTo.number(
          value: shown ? 1 : 0,
          builder: (context, value, child) => Visibility(
            visible: value > 0.01,
            child: Opacity(
              opacity: value.clamp(0, 1),
              child: Transform.scale(scale: 0.8 + 0.2 * value, child: child),
            ),
          ),
          child: Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: Pressable(
              onTap: onTap,
              semanticLabel: label,
              fill: t.surfaceContainerHighest,
              overlayColor: t.ink,
              shape: const ControlShape.pill(),
              pressedShape: const ControlShape.rounded(FlumaelShape.m),
              child: SizedBox.square(
                dimension: FlumaelTokens.controlL,
                child: Icon(AppIcons.arrow_upward, size: 24, color: t.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
