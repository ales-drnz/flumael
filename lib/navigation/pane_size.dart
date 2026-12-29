import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How wide the user keeps one of a wide window's two columns, or that it is
/// folded to its [rail]. Kept across launches.
class PaneSize extends ChangeNotifier {
  final String id;
  final SharedPreferences prefs;
  final double least;
  final double most;
  late final AnimationController _fold;
  double? _chosen;

  /// Null until the user folds it, opens it or drags its edge.
  bool? _picked;
  bool _narrow = false;

  PaneSize({
    required TickerProvider vsync,
    required this.prefs,
    required this.id,
    required this.least,
    required this.most,
    this.rail = 80,
  }) : _chosen = prefs.getDouble('pane_${id}_width') {
    _picked =
        prefs.getBool('pane_${id}_folded') ?? (_chosen == null ? null : false);
    _fold = AnimationController(vsync: vsync, value: folded ? 1 : 0)
      ..addListener(notifyListeners);
  }

  /// Its width folded.
  final double rail;

  /// What a page keeps between the two columns, however wide they are.
  static const double page = 400;

  /// Under this the pointer has asked for the rail.
  double get _middle => (least + rail) / 2;

  /// The user's choice; before one, folded where the window is [narrow].
  bool get folded => _picked ?? _narrow;

  /// The window has no room for it beside a page in its wide form.
  void narrow(BuildContext context, {required bool narrow}) {
    if (narrow == _narrow) return;
    final was = folded;
    _narrow = narrow;
    if (folded != was) _turn(context);
  }

  /// 0 = open, 1 = the rail.
  double get fold => _fold.value.clamp(0.0, 1.0);

  /// Its width when open: the user's, else [rest], within [room].
  double open({required double rest, required double room}) =>
      (_chosen ?? rest).clamp(least, math.max(least, math.min(most, room)));

  /// Its width now, between [open] and the rail.
  double at(double open) => lerpDouble(open, rail, fold)!;

  void toggle(BuildContext context) => _set(context, !folded);

  /// The pointer holds the edge where the column would be [width] wide.
  void drag(BuildContext context, double width) {
    if (width < _middle) {
      _set(context, true);
      return;
    }
    _chosen = width.clamp(least, most);
    _set(context, false);
    notifyListeners();
  }

  void save() {
    final chosen = _chosen;
    if (chosen != null) prefs.setDouble('pane_${id}_width', chosen);
  }

  void _set(BuildContext context, bool folded) {
    final was = this.folded;
    if (_picked != folded) {
      _picked = folded;
      prefs.setBool('pane_${id}_folded', folded);
    }
    if (folded != was) _turn(context);
  }

  void _turn(BuildContext context) {
    final to = folded ? 1.0 : 0.0;
    if (FlumaelMotion.reduced(context)) {
      _fold.value = to;
    } else {
      _fold.animateWith(
        ArrivingSpring(
          _landing,
          from: _fold.value,
          to: to,
          velocity: _fold.velocity,
        ),
      );
    }
    notifyListeners();
  }

  /// It comes to rest without a bounce.
  static final SpringDescription _landing = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 500,
  );

  @override
  void dispose() {
    _fold.dispose();
    super.dispose();
  }
}

/// One column's two contents, each laid out at its own width and cut by the
/// column's edge while it folds: the open one fades out, then the rail in.
class FoldingPane extends StatelessWidget {
  final PaneSize size;

  /// Its width when open.
  final double open;

  /// The side it stands at, which does not move.
  final Alignment side;
  final Widget child;
  final Widget rail;

  const FoldingPane({
    super.key,
    required this.size,
    required this.open,
    required this.side,
    required this.child,
    required this.rail,
  });

  @override
  Widget build(BuildContext context) {
    final fold = size.fold;
    Widget at(double width, double shown, Widget child) => Opacity(
      opacity: shown,
      child: IgnorePointer(
        ignoring: shown < 1,
        child: OverflowBox(
          alignment: side,
          minWidth: width,
          maxWidth: width,
          child: child,
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (fold < 0.5) at(open, 1 - fold * 2, child),
        if (fold > 0.5) at(size.rail, fold * 2 - 1, rail),
      ],
    );
  }
}

/// The edge of a column, to drag: past a point it folds the column, or opens
/// it again. Nothing is drawn: the pointer alone says it. For who cannot drag,
/// a screen reader finds a button in it.
class PaneEdge extends StatefulWidget {
  final PaneSize size;

  /// The column's width with the pointer at [x] in the window.
  final double Function(double x) widthAt;
  final double Function() width;

  /// What the button does, with the column as it is.
  final String Function(AppLocalizations l10n, {required bool folded}) label;

  const PaneEdge({
    super.key,
    required this.size,
    required this.label,
    required this.widthAt,
    required this.width,
  });

  /// How much of the window it takes, over the gap between two panes.
  static const double room = FlumaelTokens.paneGap + 4;

  @override
  State<PaneEdge> createState() => _PaneEdgeState();
}

class _PaneEdgeState extends State<PaneEdge> {
  /// How far from the edge it was taken.
  double _off = 0;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.resizeLeftRight,
    child: ListenableBuilder(
      listenable: widget.size,
      builder: (context, child) => Semantics(
        button: true,
        label: widget.label(
          AppLocalizations.of(context),
          folded: widget.size.folded,
        ),
        onTap: () => widget.size.toggle(context),
        child: child,
      ),
      child: _edge(context),
    ),
  );

  Widget _edge(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onHorizontalDragStart: (d) =>
        _off = widget.width() - widget.widthAt(d.globalPosition.dx),
    onHorizontalDragUpdate: (d) =>
        widget.size.drag(context, widget.widthAt(d.globalPosition.dx) + _off),
    onHorizontalDragEnd: (_) => widget.size.save(),
    onHorizontalDragCancel: widget.size.save,
  );
}
