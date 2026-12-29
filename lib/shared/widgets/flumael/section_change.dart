import 'package:flumael/shared/widgets/flumael/still_picture.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Where the two sections of a change are at each moment: the old one steps
/// aside, and the new one comes from the side it is on, only once the old one
/// is all but gone.
class SectionRun {
  SectionRun(TickerProvider vsync)
    : _run = AnimationController(vsync: vsync, value: 1);

  final AnimationController _run;

  /// 1: the new one comes from the right. 0: nothing travels.
  double _side = 0;
  bool _reduced = false;

  /// The old one as it stood: it may have been on its way.
  ({double opacity, double dx}) _from = (opacity: 1, dx: 0);

  /// How far the old one goes, and the new one comes from.
  static const double gives = 12;
  static const double comes = 24;

  Animation<double> get progress => _run;

  bool get resting => _run.value >= 1;

  void start({required double side, required bool reduced}) {
    _from = arriving;
    _side = reduced ? 0 : side;
    _reduced = reduced;
    _run
      ..duration = reduced ? FlumaelMotion.micro : FlumaelMotion.section
      ..forward(from: 0);
  }

  /// Nobody sees it: it is over.
  void skip() => _run.value = 1;

  /// How much of the part between two moments, in milliseconds, is over.
  double _part(int from, int to) =>
      ((_run.value *
                      (_reduced ? FlumaelMotion.micro : FlumaelMotion.section)
                          .inMilliseconds -
                  from) /
              (to - from))
          .clamp(0.0, 1.0);

  ({double opacity, double dx}) get leaving {
    final way = _part(0, _reduced ? 75 : 80);
    final gone = _reduced ? way : way * way;
    return (
      opacity: _from.opacity * (1 - gone),
      dx: _from.dx - gives * _side * gone,
    );
  }

  ({double opacity, double dx}) get arriving {
    if (resting) return (opacity: 1, dx: 0);
    final here = _reduced
        ? _part(75, 150)
        : FlumaelMotion.curve.transform(_part(60, 260));
    return (opacity: here, dx: comes * _side * (1 - here));
  }

  void dispose() => _run.dispose();
}

/// Has a [SectionRun], and starts it only where it is seen.
mixin SectionRunning<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final SectionRun run = SectionRun(this);
  bool _seen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seen = TickerMode.valuesOf(context).enabled;
  }

  /// From one place to another among those of the same level, in the order they
  /// are read; null for one that does not stand beside the others. A page that
  /// was out of sight until now arrives by itself, with its section in place.
  bool change(int? from, int? to) {
    if (!_seen) {
      run.skip();
      return false;
    }
    final side = from == null || to == null ? 0 : (to - from).sign;
    run.start(
      side: Directionality.of(context) == TextDirection.rtl
          ? -side.toDouble()
          : side.toDouble(),
      reduced: FlumaelMotion.reduced(context),
    );
    return true;
  }

  @override
  void dispose() {
    run.dispose();
    super.dispose();
  }
}

/// The one way in which a section takes the place of another of its level:
/// tabs, periods, the pages of the player. The branches of the shell move the
/// same way (`AnimatedBranchContainer`), but stay in the tree.
///
/// The old section goes at once and only its picture is left for a moment
/// ([StillPicture]), so two of them are never built or read together. The
/// place is the new one's from the first frame, and what stands round it, tabs
/// and header, keeps still.
class SectionChange extends StatefulWidget {
  /// Which section is shown: with another, the one before gives way.
  final Object of;

  /// Where it stands among the others; null: it only fades.
  final int? place;
  final Widget? child;
  final List<Widget>? slivers;
  final bool _around;

  const SectionChange({
    super.key,
    required this.of,
    this.place,
    required Widget this.child,
  }) : slivers = null,
       _around = false;

  /// The slivers of a section, in a page whose others stay.
  const SectionChange.slivers({
    super.key,
    required this.of,
    this.place,
    required List<Widget> this.slivers,
  }) : child = null,
       _around = false;

  /// Pages that are sections, each with a scroll view of its own: only their
  /// [SectionSlivers] move.
  const SectionChange.pages({
    super.key,
    required this.of,
    this.place,
    required Widget this.child,
  }) : slivers = null,
       _around = true;

  @override
  State<SectionChange> createState() => _SectionChangeState();
}

class _SectionChangeState extends State<SectionChange>
    with SingleTickerProviderStateMixin, SectionRunning {
  final LayerHandle<OffsetLayer> _old = LayerHandle();

  /// Where the old one stood, for what scrolls.
  Offset _stood = Offset.zero;

  /// What draws the section shown.
  StillPicture? _shown;

  @override
  void initState() {
    super.initState();
    run.progress.addStatusListener((status) {
      if (status.isCompleted) _old.layer = null;
    });
  }

  @override
  void didUpdateWidget(SectionChange old) {
    super.didUpdateWidget(old);
    if (old.of == widget.of) return;
    final picture = _shown?.picture;
    final dx = run.arriving.dx;
    _old.layer = null;
    if (!change(old.place, widget.place) || picture == null) return;
    _stood = picture.offset - Offset(dx, 0);
    _old.layer = picture;
  }

  @override
  void dispose() {
    _old.layer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final key = ValueKey(widget.of);
    if (widget._around) {
      return _Pages(
        change: this,
        child: KeyedSubtree(key: key, child: widget.child!),
      );
    }
    return switch (widget.slivers) {
      final slivers? => _SliverSection(
        change: this,
        section: key,
        slivers: slivers,
      ),
      null => _Moves(
        change: this,
        child: _Section(key: key, change: this, child: widget.child),
      ),
    };
  }
}

class _Pages extends InheritedWidget {
  final _SectionChangeState change;

  const _Pages({required this.change, required super.child});

  @override
  bool updateShouldNotify(_Pages old) => old.change != change;
}

/// What moves of a page under [SectionChange.pages].
class SectionSlivers extends StatelessWidget {
  final List<Widget> slivers;

  const SectionSlivers({super.key, required this.slivers});

  @override
  Widget build(BuildContext context) {
    final change = context.dependOnInheritedWidgetOfExactType<_Pages>()?.change;
    return change == null
        ? SliverMainAxisGroup(slivers: slivers)
        : _SliverSection(change: change, slivers: slivers);
  }
}

class _SliverSection extends StatelessWidget {
  final _SectionChangeState change;
  final Key? section;
  final List<Widget> slivers;

  const _SliverSection({
    required this.change,
    this.section,
    required this.slivers,
  });

  @override
  Widget build(BuildContext context) => _SliverMoves(
    change: change,
    child: _SliverSectionPicture(
      key: section,
      change: change,
      child: SliverMainAxisGroup(slivers: slivers),
    ),
  );
}

/// The section shown, on a layer of its own.
class _Section extends SingleChildRenderObjectWidget {
  final _SectionChangeState change;

  const _Section({super.key, required this.change, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSection(change);
}

class _SliverSectionPicture extends SingleChildRenderObjectWidget {
  final _SectionChangeState change;

  const _SliverSectionPicture({super.key, required this.change, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverSection(change);
}

mixin _Shown on StillPicture {
  _SectionChangeState get change;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    change._shown = this;
  }

  @override
  void detach() {
    if (change._shown == this) change._shown = null;
    super.detach();
  }
}

class _RenderSection extends RenderProxyBox with StillPicture, _Shown {
  _RenderSection(this.change);

  @override
  final _SectionChangeState change;
}

class _RenderSliverSection extends RenderProxySliver with StillPicture, _Shown {
  _RenderSliverSection(this.change);

  @override
  final _SectionChangeState change;
}

/// Paints the new section where it is on its way, over what is left of the old
/// one. They are only painted there: who asks where something is hears where
/// it comes to rest.
class _Moves extends SingleChildRenderObjectWidget {
  final _SectionChangeState change;

  const _Moves({required this.change, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMoves(change);
}

class _SliverMoves extends SingleChildRenderObjectWidget {
  final _SectionChangeState change;

  const _SliverMoves({required this.change, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverMoves(change);
}

mixin _Moving on RenderObject {
  _SectionChangeState get change;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    change.run.progress.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    change.run.progress.removeListener(markNeedsPaint);
    super.detach();
  }

  void paintBoth(
    PaintingContext context,
    RenderObject child, {
    required Offset at,
    required Offset old,
    required Rect room,
  }) => context.pushClipRect(needsCompositing, Offset.zero, room, (context, _) {
    final leaving = change.run.leaving;
    final picture = change._old.layer;
    if (picture != null && leaving.opacity > 0) {
      context.pushOpacity(Offset.zero, _alpha(leaving.opacity), (context, _) {
        picture.offset = old + Offset(leaving.dx, 0);
        context.addLayer(picture);
      });
    }
    final arriving = change.run.arriving;
    if (arriving.opacity > 0) {
      context.pushOpacity(
        Offset.zero,
        _alpha(arriving.opacity),
        (context, _) => context.paintChild(child, at + Offset(arriving.dx, 0)),
      );
    }
  });
}

int _alpha(double opacity) => (opacity * 255).round();

class _RenderMoves extends RenderProxyBox with _Moving {
  _RenderMoves(this.change);

  @override
  final _SectionChangeState change;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || change.run.resting) {
      super.paint(context, offset);
      return;
    }
    paintBoth(
      context,
      child,
      at: offset,
      old: offset,
      // A page is as wide as its pane, and may be longer than the new one.
      room: Rect.fromLTRB(
        offset.dx,
        offset.dy - _anyHeight,
        offset.dx + size.width,
        offset.dy + _anyHeight,
      ),
    );
  }

  static const double _anyHeight = 1e5;
}

class _RenderSliverMoves extends RenderProxySliver with _Moving {
  _RenderSliverMoves(this.change);

  @override
  final _SectionChangeState change;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || change.run.resting) {
      super.paint(context, offset);
      return;
    }
    paintBoth(
      context,
      child,
      at: offset,
      // The page may have scrolled meanwhile, since the new one is shorter or
      // starts at its top.
      old: change._stood,
      // From under what stands over them to the end of the page.
      room:
          offset &
          Size(constraints.crossAxisExtent, constraints.remainingPaintExtent),
    );
  }
}

/// A section that stays in the tree when it is not shown: [leaves] says which
/// of the two it is.
class SectionMoves extends SingleChildRenderObjectWidget {
  final SectionRun run;
  final bool leaves;

  const SectionMoves({
    super.key,
    required this.run,
    required this.leaves,
    super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSectionMoves(run, leaves);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderSectionMoves).leaves = leaves;
}

class _RenderSectionMoves extends RenderProxyBox {
  _RenderSectionMoves(this.run, this._leaves);

  /// Of one container for good.
  final SectionRun run;

  bool _leaves;
  set leaves(bool value) {
    if (value == _leaves) return;
    _leaves = value;
    markNeedsPaint();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    run.progress.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    run.progress.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final now = _leaves ? run.leaving : run.arriving;
    if (now.opacity <= 0) return;
    if (now.opacity >= 1 && now.dx == 0) {
      super.paint(context, offset);
      return;
    }
    context.pushOpacity(
      offset,
      _alpha(now.opacity),
      (context, offset) => super.paint(context, offset + Offset(now.dx, 0)),
    );
  }
}
