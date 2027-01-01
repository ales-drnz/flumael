import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:material_ui/material_ui.dart';

/// What belongs to the playing track fading from the old track to the new one
/// in place: a cover over the other, words ([TrackFade.words]) one after the
/// other, never both to be read.
///
/// The two are stacked in the space the zone already has, so nothing around
/// them moves. The new one is read and reachable from its first frame, the
/// leaving one neither. Keyed on the track: anything else changing about the
/// same track updates in place.
class TrackFade extends StatelessWidget {
  final Object? track;
  final Widget child;
  final AlignmentGeometry alignment;

  /// Which way the queue went, for words that go with it: 1 on, -1 back.
  final int way;
  final bool _words;

  const TrackFade({
    super.key,
    required this.track,
    required this.child,
    this.alignment = AlignmentDirectional.topStart,
  }) : way = 0,
       _words = false;

  const TrackFade.words({
    super.key,
    required this.track,
    required this.child,
    this.alignment = AlignmentDirectional.topStart,
    this.way = 0,
  }) : _words = true;

  /// How much of the time the old words take to go: the new ones wait.
  static const double _goes = 0.35;
  static const Curve wordsIn = Interval(_goes, 1, curve: FlumaelMotion.curve);
  static const Curve wordsOut = Interval(1 - _goes, 1);

  @override
  Widget build(BuildContext context) {
    final key = ValueKey(track);
    return AnimatedSwitcher(
      duration: FlumaelMotion.swap(
        context,
        _words ? FlumaelMotion.section : FlumaelMotion.state,
      ),
      switchInCurve: _words ? wordsIn : FlumaelMotion.curve,
      switchOutCurve: _words ? wordsOut : FlumaelMotion.curve.flipped,
      layoutBuilder: (current, previous) => Stack(
        alignment: alignment,
        fit: StackFit.passthrough,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) {
        final arriving = child.key == key;
        final faded = FadeTransition(
          opacity: animation,
          alwaysIncludeSemantics: true,
          child: ExcludeSemantics(
            excluding: !arriving,
            child: ExcludeFocus(excluding: !arriving, child: child),
          ),
        );
        if (!_words) return faded;
        final from = way * (arriving ? SectionRun.comes : -SectionRun.gives);
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) => Transform.translate(
            offset: Offset(from * (1 - animation.value), 0),
            child: child,
          ),
          child: faded,
        );
      },
      child: KeyedSubtree(key: key, child: child),
    );
  }
}
