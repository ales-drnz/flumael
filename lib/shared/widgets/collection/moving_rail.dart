import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:material_ui/material_ui.dart';

/// A [CoverRail] that shows one cover coming in or going away: the others
/// make room, or close up. Any other change is simply there, and so is every
/// one under reduce motion.
class MovingRail extends StatefulWidget {
  final List<MediaEntity> items;

  final Widget Function(BuildContext context, MediaEntity entity) itemBuilder;

  const MovingRail({super.key, required this.items, required this.itemBuilder});

  @override
  State<MovingRail> createState() => _MovingRailState();
}

class _MovingRailState extends State<MovingRail>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  /// Where it changed, and what left; null: something came.
  int _at = 0;
  MediaEntity? _left;

  @override
  void didUpdateWidget(MovingRail old) {
    super.didUpdateWidget(old);
    final a = [for (final e in old.items) e.id];
    final b = [for (final e in widget.items) e.id];
    if ((a.length - b.length).abs() != 1 || b.isEmpty) return;
    var i = 0;
    while (i < a.length && i < b.length && a[i] == b[i]) {
      i++;
    }
    final came = b.length > a.length;
    final (longer, shorter) = came ? (b, a) : (a, b);
    if (longer.skip(i + 1).join('|') != shorter.skip(i).join('|')) return;
    if (FlumaelMotion.reduced(context)) return;
    _at = i;
    _left = came ? null : old.items[i];
    _run.animateWith(ArrivingSpring(FlumaelSprings.calm));
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  /// Whether nothing after [i] is in sight.
  bool _isLast(BuildContext context, int i, double step) {
    final position = Scrollable.of(context).position;
    final start = PageInset.of(context) + i * step - position.pixels;
    final end = position.viewportDimension;
    return start < end && start + step >= end;
  }

  Widget _fading(double shown, Widget child) => Opacity(
    opacity: shown.clamp(0, 1),
    child: Transform.scale(
      scale: 0.9 + 0.1 * shown.clamp(0, 1),
      alignment: Alignment.topCenter,
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) => CoverRail(
    itemCount: widget.items.length,
    itemBuilder: (context, i) {
      final child = widget.itemBuilder(context, widget.items[i]);
      return LayoutBuilder(
        builder: (context, c) => AnimatedBuilder(
          animation: _run,
          child: child,
          builder: (context, child) {
            final moving = _run.isAnimating && i >= _at;
            final v = moving ? _run.value : 1.0;
            final left = moving ? _left : null;
            final way = _left == null ? -1 : 1;
            final came = moving && _left == null && i == _at;
            final step = c.maxWidth + CoverMetrics.gap;
            final next = moving && _left == null && i + 1 < widget.items.length;
            // One structure, whatever moves: the cover keeps its state.
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (left != null && i == _at)
                  IgnorePointer(
                    child: _fading(
                      1 - v * 2.5,
                      widget.itemBuilder(context, left),
                    ),
                  ),
                Transform.translate(
                  key: const ValueKey('cover'),
                  offset: came ? Offset.zero : Offset(way * (1 - v) * step, 0),
                  child: _fading(came ? v * 1.6 - 0.6 : 1, child!),
                ),
                // The one pushed out: a list does not paint what already
                // stands past its edge.
                if (next && _isLast(context, i, step))
                  ExcludeSemantics(
                    child: IgnorePointer(
                      child: Transform.translate(
                        offset: Offset(v * step, 0),
                        child: widget.itemBuilder(context, widget.items[i + 1]),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
    },
  );
}
