import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// How much of the page's ground stands between the system's clock and the
/// page, and behind the bar.
const double clockOpacity = 0.92;

/// What is left in sight of a page's header once it has scrolled away.
@immutable
class HeadBrief {
  /// Fills the square it is given.
  final Widget artwork;
  final String name;

  /// The header's main button, as a circle of [DockPill.place].
  final Widget play;

  const HeadBrief({
    required this.artwork,
    required this.name,
    required this.play,
  });
}

/// The way back to the top of a page about one thing: the circle with the
/// arrow opens into a pill with [brief], and pressing its cover or its name
/// goes to the top.
class HeadBar extends StatelessWidget {
  final HeadBrief brief;
  final bool shown;
  final VoidCallback onTap;

  const HeadBar({
    super.key,
    required this.brief,
    required this.shown,
    required this.onTap,
  });

  /// As wide as the page's line, up to this.
  static const double _most = 480;
  static const double _art = FlumaelTokens.controlM;

  /// The page fades out behind it, from its middle up.
  static const double _fades = DockPill.height + 3 * FlumaelTokens.inlineGap;

  static double _part(double v, double from, double to) =>
      ((v - from) / (to - from)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !shown,
    // Over the page, so out of the order in which Tab goes through it.
    child: ExcludeFocus(
      child: SpringTo.number(
        value: shown ? 1 : 0,
        spring: FlumaelSprings.surface,
        builder: (context, v, bar) => Visibility(
          visible: v > 0.01,
          child: Opacity(
            opacity: _part(v, 0, 0.15),
            child: _opening(context, v, bar!),
          ),
        ),
        child: _bar(context),
      ),
    ),
  );

  Widget _opening(BuildContext context, double v, Widget bar) {
    final t = FlumaelTokens.of(context);
    final ground = t.ground.withValues(alpha: clockOpacity * v);
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [ground, ground, t.ground.withValues(alpha: 0)],
                stops: const [0, 0.5, 1],
              ),
            ),
            child: const SizedBox(width: double.infinity, height: _fades),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            PageInset.of(context),
            FlumaelTokens.inlineGap,
            PageInset.of(context),
            0,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _most),
            child: ClipRRect(
              clipper: _Opening(FlumaelMotion.reduced(context) ? 1 : v),
              child: ColoredBox(
                color: t.surfaceContainerHighest,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(opacity: _part(v, 0.4, 0.9), child: bar),
                    IgnorePointer(
                      child: Opacity(
                        opacity: 1 - _part(v, 0.15, 0.5),
                        child: Icon(
                          AppIcons.arrow_upward,
                          size: 24,
                          color: t.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bar(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final label = AppLocalizations.of(context).commonBackToTop;
    return SizedBox(
      height: DockPill.height,
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: label,
              excludeFromSemantics: true,
              child: Pressable(
                onTap: onTap,
                semanticLabel: '${brief.name}, $label',
                overlayColor: t.ink,
                shape: const ControlShape.pill(),
                child: Padding(
                  padding: const EdgeInsets.all((DockPill.height - _art) / 2),
                  child: Row(
                    spacing: FlumaelTokens.controlGap,
                    children: [
                      SizedBox.square(dimension: _art, child: brief.artwork),
                      Expanded(
                        child: Text(
                          brief.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FlumaelTokens.titleM(color: t.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(DockPill.ring),
            child: brief.play,
          ),
        ],
      ),
    );
  }
}

/// From the arrow's circle, in the middle, to the whole pill.
class _Opening extends CustomClipper<RRect> {
  final double open;

  const _Opening(this.open);

  @override
  RRect getClip(Size size) {
    double side(double end) =>
        math.min(end, lerpDouble(FlumaelTokens.controlL, end, open)!);
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side(size.width),
      height: side(size.height),
    );
    return RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2));
  }

  @override
  bool shouldReclip(_Opening old) => old.open != open;
}
