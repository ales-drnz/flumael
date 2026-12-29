import 'package:flumael/theme/flumael_motion.dart';
import 'package:material_ui/material_ui.dart';

/// A control's glyph. When it becomes another (play and pause, a heart
/// filled) the two cross over in place, the arriving one growing to its
/// size; under reduce motion they only fade. Another [color] or [size]
/// applies at once.
class GlyphSwap extends StatefulWidget {
  final IconData icon;
  final double size;
  final Color color;

  const GlyphSwap(
    this.icon, {
    super.key,
    required this.size,
    required this.color,
  });

  /// How large the arriving glyph starts.
  static const double from = 0.85;

  @override
  State<GlyphSwap> createState() => _GlyphSwapState();
}

class _GlyphSwapState extends State<GlyphSwap>
    with SingleTickerProviderStateMixin {
  /// Made by the first change: most glyphs never have one.
  AnimationController? _swap;
  IconData? _leaving;

  @override
  void didUpdateWidget(GlyphSwap old) {
    super.didUpdateWidget(old);
    if (old.icon == widget.icon) return;
    _leaving = old.icon;
    (_swap ??= AnimationController(
      vsync: this,
      duration: FlumaelMotion.micro,
    )).forward(from: 0);
  }

  @override
  void dispose() {
    _swap?.dispose();
    super.dispose();
  }

  Widget _glyph(IconData icon, double shown) => Icon(
    icon,
    size: widget.size,
    color: widget.color.withValues(alpha: widget.color.a * shown),
  );

  @override
  Widget build(BuildContext context) {
    final swap = _swap;
    if (swap == null) return _glyph(widget.icon, 1);
    final reduced = FlumaelMotion.reduced(context);
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: swap,
        builder: (context, _) {
          final v = FlumaelMotion.curve.transform(swap.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              if (swap.isAnimating) _glyph(_leaving!, 1 - v),
              Transform.scale(
                key: const ValueKey('glyph'),
                scale: reduced ? 1 : GlyphSwap.from + (1 - GlyphSwap.from) * v,
                child: _glyph(widget.icon, v),
              ),
            ],
          );
        },
      ),
    );
  }
}
