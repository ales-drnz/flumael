import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/widgets/player/track_deck.dart';
import 'package:flumael/player/widgets/player/track_fade.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The words of the playing track. On a change the old ones leave by the side
/// the queue goes from and the new ones come from the other, and never are both
/// to be read.
///
/// With a [slide] they are where its covers are, under a finger too, a part of
/// their way; else they go by themselves. [builder] draws those of one of the
/// two; `here` is the playing one.
class TrackWords extends ConsumerStatefulWidget {
  final Widget Function(BuildContext context, PlayableTrack? track, bool here)
  builder;
  final DeckSlide? slide;
  final AlignmentGeometry alignment;

  const TrackWords({
    super.key,
    required this.builder,
    this.slide,
    this.alignment = AlignmentDirectional.topStart,
  });

  @override
  ConsumerState<TrackWords> createState() => _TrackWordsState();
}

class _TrackWordsState extends ConsumerState<TrackWords> {
  /// Of the covers' way.
  static const double _part = 1 / 4;

  PlayableTrack? _last;
  int _way = 0;

  Object? _told;

  @override
  void initState() {
    super.initState();
    widget.slide?.addListener(_onSlide);
  }

  @override
  void didUpdateWidget(TrackWords old) {
    super.didUpdateWidget(old);
    if (old.slide == widget.slide) return;
    old.slide?.removeListener(_onSlide);
    widget.slide?.addListener(_onSlide);
  }

  @override
  void dispose() {
    widget.slide?.removeListener(_onSlide);
    super.dispose();
  }

  /// Built again only with other words: where they are is painted.
  void _onSlide() {
    if (widget.slide!.tracks != _told) setState(() {});
  }

  /// [child] beside its place by [side] of the deck: half way neither of the
  /// two shows.
  Widget _beside(DeckSlide slide, int side, Widget child) => AnimatedBuilder(
    key: ValueKey(side == 0),
    animation: slide,
    builder: (context, child) {
      final off = slide.x + side;
      return Transform.translate(
        offset: Offset(off * slide.width * _part, 0),
        child: Opacity(
          opacity: ((0.5 - off.abs()) / 0.4).clamp(0.0, 1.0),
          alwaysIncludeSemantics: true,
          child: child,
        ),
      );
    },
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(currentTrackProvider.select((s) => s.value));
    final slide = widget.slide;
    if (slide == null) {
      if (track?.id != _last?.id) {
        _way = FlumaelMotion.reduced(context) ? 0 : wayOf(ref, _last, track);
      }
      _last = track;
      return ClipRect(
        clipper: const _WordsClip(),
        child: TrackFade.words(
          track: track?.id,
          way: _way,
          alignment: widget.alignment,
          child: widget.builder(context, track, true),
        ),
      );
    }
    final tracks = slide.tracks;
    _told = tracks;
    final (:here, :there, :side, :fade) =
        tracks ?? (here: track, there: null, side: 1, fade: 0);
    return ClipRect(
      clipper: const _WordsClip(),
      child: Stack(
        alignment: widget.alignment,
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          if (there != null)
            _beside(
              slide,
              side,
              ExcludeSemantics(
                child: ExcludeFocus(
                  child: IgnorePointer(
                    child: widget.builder(context, there, false),
                  ),
                ),
              ),
            ),
          _beside(
            slide,
            0,
            TrackFade.words(
              track: fade,
              alignment: widget.alignment,
              child: widget.builder(context, here, true),
            ),
          ),
        ],
      ),
    );
  }
}

/// Words on their way go under nothing beside them: they end at the gap after
/// them, and at the edge of what they stand in before.
class _WordsClip extends CustomClipper<Rect> {
  const _WordsClip();

  static const double _before = 24;
  static const double _after = FlumaelTokens.inlineGap;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -_before,
    -size.height,
    size.width + _after,
    size.height * 2,
  );

  @override
  bool shouldReclip(_WordsClip old) => false;
}
