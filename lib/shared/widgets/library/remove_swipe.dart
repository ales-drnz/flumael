import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/leaving_rows.dart';
import 'package:flumael/shared/widgets/library/row_swipe.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A row that a finger takes out of its list, to the left: let go past the
/// threshold it leaves on that side, its place folds away, and only then
/// [onRemoved] is told. Before the threshold the row only comes back.
///
/// Once let go, or once the answer is yes, nothing takes it back: a row whose
/// list goes meanwhile tells [onCut], after the frame.
class RemoveSwipe extends StatefulWidget {
  /// The slice's own.
  final BorderRadius corners;

  /// The gap to the next slice, which folds with the row.
  final EdgeInsets gap;

  /// Asked first, while the row waits at the threshold; null: nothing is.
  final Future<bool> Function()? confirm;

  final VoidCallback onRemoved;

  /// In place of [onRemoved] where the row went before its fold was over: its
  /// page may be closed, and its list another. Null: as [onRemoved].
  final VoidCallback? onCut;
  final Widget child;

  const RemoveSwipe({
    super.key,
    required this.corners,
    this.gap = EdgeInsets.zero,
    this.confirm,
    required this.onRemoved,
    this.onCut,
    required this.child,
  });

  @override
  State<RemoveSwipe> createState() => _RemoveSwipeState();
}

class _RemoveSwipeState extends State<RemoveSwipe>
    with
        SingleTickerProviderStateMixin,
        AutomaticKeepAliveClientMixin,
        RowPull {
  /// Let go past the threshold: asked about, or on its way out.
  bool _going = false;

  /// On its way out, and nobody has been told yet.
  bool _untold = false;

  /// How far past its place the row goes to be out of sight.
  double _beyond = 0;

  /// The height its place folds from, once the row is out.
  double? _folding;

  /// Scrolled away meanwhile, it still goes.
  @override
  bool get wantKeepAlive => _going;

  @override
  void dispose() {
    if (_untold) {
      final cut = widget.onCut ?? widget.onRemoved;
      WidgetsBinding.instance.addPostFrameCallback((_) => cut());
    }
    super.dispose();
  }

  @override
  bool canPull(double dragged) => dragged < 0;

  @override
  void pullEnded(DragEndDetails details) => unawaited(_letGo(details));

  Future<void> _letGo(DragEndDetails details) async {
    if (!armed) return goBack(details);
    setState(() => _going = true);
    updateKeepAlive();
    var velocity = math.min(details.primaryVelocity ?? 0, 0.0);
    if (widget.confirm case final confirm?) {
      final remove = widget.onCut ?? widget.onRemoved;
      unawaited(springTo(-RowPull.threshold));
      final yes = await confirm();
      if (!mounted) {
        // The list was read again under the question.
        if (yes) remove();
        return;
      }
      if (!yes) {
        _reset();
        return goBack();
      }
      velocity = 0;
    }
    _untold = true;
    if (FlumaelMotion.reduced(context)) return _removed();
    final size = context.size!;
    groundMost = size.width;
    _beyond = PageInset.of(context);
    springTo(
      -(size.width + _beyond + FlumaelTokens.segmentGap),
      velocity: velocity,
    )!.whenCompleteOrCancel(() {
      if (!mounted) return;
      setState(() => _folding = size.height - widget.gap.vertical);
    });
  }

  void _removed() {
    if (!mounted) return;
    _untold = false;
    widget.onRemoved();
    if (!mounted) return;
    // Still there: another copy of the same song has taken its name.
    _reset();
    offset.value = 0;
  }

  void _reset() {
    setState(() {
      _going = false;
      _folding = null;
      armed = false;
      groundMost = double.infinity;
    });
    updateKeepAlive();
  }

  /// The list's corners at its side; at the other a slice's, until the row is
  /// past it and the place is whole.
  Widget _ground(double dx) {
    final t = FlumaelTokens.of(context);
    final past = dx.abs() - FlumaelTokens.segmentGap - groundMost;
    final colors = (t.error, t.onError);
    return PulledGround(
      icon: AppIcons.delete,
      armed: armed,
      corners: BorderRadius.lerp(
        RowPull.cornersFor(widget.corners, left: false),
        widget.corners,
        past <= 0 ? 0 : (past / math.max(_beyond, 1)).clamp(0, 1),
      )!,
      rest: colors,
      on: colors,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_folding case final height?) {
      return LeavingRow(
        onDone: _removed,
        child: Padding(
          padding: widget.gap,
          child: SizedBox(
            height: height,
            child: _ground(double.negativeInfinity),
          ),
        ),
      );
    }
    return Padding(
      padding: widget.gap,
      child: IgnorePointer(
        ignoring: _going,
        child: pulled(ground: _ground, child: widget.child),
      ),
    );
  }
}
