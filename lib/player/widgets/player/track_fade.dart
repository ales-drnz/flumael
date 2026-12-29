import 'package:flumael/theme/flumael_motion.dart';
import 'package:material_ui/material_ui.dart';

/// What belongs to the playing track — its cover, its names, what comes
/// after it — fading from the old track to the new one in place.
///
/// The two are stacked in the space the zone already has, so nothing around
/// them moves. The new one is read and reachable from its first frame, the
/// leaving one neither. Keyed on the track: anything else changing about the
/// same track updates in place.
class TrackFade extends StatelessWidget {
  final Object? track;
  final Widget child;
  final AlignmentGeometry alignment;

  const TrackFade({
    super.key,
    required this.track,
    required this.child,
    this.alignment = AlignmentDirectional.topStart,
  });

  @override
  Widget build(BuildContext context) {
    final key = ValueKey(track);
    return AnimatedSwitcher(
      duration: FlumaelMotion.swap(context, FlumaelMotion.state),
      switchInCurve: FlumaelMotion.curve,
      switchOutCurve: FlumaelMotion.curve.flipped,
      layoutBuilder: (current, previous) => Stack(
        alignment: alignment,
        fit: StackFit.passthrough,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) {
        final arriving = child.key == key;
        return FadeTransition(
          opacity: animation,
          alwaysIncludeSemantics: true,
          child: ExcludeSemantics(
            excluding: !arriving,
            child: ExcludeFocus(excluding: !arriving, child: child),
          ),
        );
      },
      child: KeyedSubtree(key: key, child: child),
    );
  }
}
