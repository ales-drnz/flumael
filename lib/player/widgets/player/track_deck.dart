import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/player_surface.dart';
import 'package:flumael/player/widgets/player/track_fade.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Which way the queue went from [old] to [now]: 1 on, -1 back, 0 where
/// neither says it (another queue, nothing playing). The two are looked for
/// in the queue itself, near [index]: the index and the track are published
/// one after the other.
///
/// Of two that repeat, each is on both sides of the other: [back] says that
/// the previous one was asked for.
int queueDirection(
  List<PlayableTrack> queue,
  int index,
  PlayableTrack? old,
  PlayableTrack? now, {
  bool back = false,
}) {
  if (old == null || now == null) return 0;
  int near(String id) {
    var best = -1;
    for (final (i, t) in queue.indexed) {
      if (t.id != id) continue;
      if (best < 0 || (i - index).abs() < (best - index).abs()) best = i;
    }
    return best;
  }

  final (from, to) = (near(old.id), near(now.id));
  if (from < 0 || to < 0 || from == to) return 0;
  // Round the end of a queue that repeats.
  if (queue.length == 2) return to > from || !back ? 1 : -1;
  if ((from - to).abs() == queue.length - 1) {
    return from > to ? 1 : -1;
  }
  return to > from ? 1 : -1;
}

bool _wentBack(WidgetRef ref, PlayableTrack? old) =>
    old != null && ref.read(leftBackwardsProvider) == old.id;

/// Which way the queue goes from [old] to [now], as it is.
int wayOf(WidgetRef ref, PlayableTrack? old, PlayableTrack? now) =>
    queueDirection(
      ref.read(playerQueueProvider).value ?? const [],
      ref.read(playerControllerProvider).value?.queueIndex ?? 0,
      old,
      now,
      back: _wentBack(ref, old),
    );

/// Where a [TrackDeck] is, for another that takes its place, and for the words
/// that go with it ([TrackWords]).
class DeckSlide extends ChangeNotifier {
  _TrackDeckState? _deck;

  /// The playing one, the one beside it and its side, and how many times
  /// another queue began. Null while there is no deck.
  ({PlayableTrack? here, PlayableTrack? there, int side, int fade})?
  get tracks => switch (_deck) {
    null => null,
    final d => (here: d._here, there: d._there, side: d._side, fade: d._fade),
  };

  /// How far the playing one is from its place, in widths, and one of these.
  double get x => _deck?._x.value ?? 0;
  double get width => _deck?._width ?? 1;

  void _moved() => notifyListeners();
}

/// The playing track, and the one it gives way to: the new one comes from the
/// side the queue goes to, a [gap] behind the old. A finger moves them, and
/// past a third of the way, or with a flick, plays the one it uncovered.
/// Under reduce motion the finger does the same and nothing goes with it.
///
/// A room's guest who may not choose what plays cannot move them. [builder]
/// draws one of them in the whole room the deck has; `here` is the playing
/// one, not its neighbour.
class TrackDeck extends ConsumerStatefulWidget {
  final Widget Function(BuildContext context, PlayableTrack? track, bool here)
  builder;

  /// Whether a finger moves it.
  final bool swipes;
  final double gap;

  /// While it says so a new track is in its place at once: its cover is drawn
  /// somewhere else.
  final bool Function()? still;

  /// It starts where the deck of [takes] is, if that one is moving; and it is
  /// the deck of [gives].
  final DeckSlide? takes;
  final DeckSlide? gives;

  const TrackDeck({
    super.key,
    required this.builder,
    this.swipes = true,
    this.gap = 16,
    this.still,
    this.takes,
    this.gives,
  });

  /// How far lets go of a track, and how fast (widths a second).
  static const double commit = 0.3;
  static const double flick = 1.2;

  /// A finger that comes down while it still moves, and goes the other way,
  /// has it under itself again within this (widths).
  static const double catchUp = 0.12;

  /// How long a track asked for may take to come.
  static const Duration patience = Duration(milliseconds: 1200);

  /// From the window's sides, where a finger is the system's: its way back.
  static const double edge = 24;

  @override
  ConsumerState<TrackDeck> createState() => _TrackDeckState();
}

class _TrackDeckState extends ConsumerState<TrackDeck>
    with SingleTickerProviderStateMixin {
  /// Where the playing one is, in widths: 0 in its place.
  late final AnimationController _x =
      AnimationController.unbounded(vsync: this, value: 0)
        ..addStatusListener(_onStatus)
        ..addListener(_tell);

  /// The player's colour, which goes with the covers.
  ValueNotifier<FieldLean?>? _lean;

  /// Whether its last word there is this one's.
  bool _told = false;

  late PlayableTrack? _here = ref.read(currentTrackProvider).value;

  /// The one beside it, and its side: 1 after, -1 before.
  PlayableTrack? _there;
  int _side = 1;

  /// Another queue began: the new track fades in, from no side.
  int _fade = 0;

  /// The neighbours when the finger came down, and the next one's place.
  PlayableTrack? _before;
  PlayableTrack? _after;
  int _afterAt = 0;

  /// How far the finger went, and where the deck was when it came down.
  double _pull = 0;
  double _lead = 0;

  /// Let go now, the track would change: felt once as it becomes so.
  bool _armed = false;
  double _width = 1;

  /// A track was asked for, the one at [_askedAt], and is not there yet.
  bool _asked = false;
  int _askedAt = 0;

  /// A second finger came before it did: [_here] is already the one asked
  /// for, at this place in the queue, and the player is still on one of
  /// [_passed].
  int? _ahead;
  final _passed = <String>{};

  /// Until the player is given up on.
  Timer? _late;

  /// Whether it is on screen: the pill waits behind the open player, and is
  /// told what changed only after.
  bool _seen = true;

  @override
  void initState() {
    super.initState();
    widget.gives?._deck = this;
    final from = widget.takes?._deck;
    if (from == null || (from._x.value == 0 && !from._waits)) return;
    _here = from._here;
    _there = from._there;
    _side = from._side;
    _x.value = from._x.value;
    final asked = _asked = from._asked;
    _askedAt = from._askedAt;
    _ahead = from._ahead;
    _passed.addAll(from._passed);
    if (_waits) _wait();
    final velocity = from._x.isAnimating ? from._x.velocity : 0.0;
    _spring(asked ? -_side.toDouble() : 0, velocity);
  }

  @override
  void dispose() {
    if (widget.gives?._deck == this) widget.gives?._deck = null;
    if (_lean case final lean? when _told) {
      WidgetsBinding.instance.addPostFrameCallback((_) => lean.value = null);
    }
    _late?.cancel();
    _x.dispose();
    super.dispose();
  }

  List<PlayableTrack> get _queue =>
      ref.read(playerQueueProvider).value ?? const [];
  int get _index => ref.read(playerControllerProvider).value?.queueIndex ?? 0;
  bool get _waits => _asked || _ahead != null;
  bool get _reduced => FlumaelMotion.reduced(context);
  bool get _can => widget.swipes && ref.read(roomControlsProvider).canControl;

  void _onStatus(AnimationStatus status) {
    if (_x.isAnimating || _asked || _x.value != 0) return;
    if (_there != null) setState(() => _there = null);
    _tell();
  }

  /// The colour the player has while [track] plays; null while it is read.
  Provider<Color?> _colourOf(PlayableTrack track) => fieldColorOfProvider(
    track.track.toArtworkRef(
      track.sourceServerId(ref.read(currentServerIdProvider)),
    ),
  );

  /// Says how far the covers are, and their colours once both are known.
  void _tell() {
    if (_seen) widget.gives?._moved();
    final lean = _lean;
    if (lean == null) return;
    final (here, there) = (_here, _there);
    final colours = !_seen || here == null || there == null
        ? null
        : (ref.read(_colourOf(here)), ref.read(_colourOf(there)));
    if (colours case (final here?, final there?)) {
      _told = true;
      lean.value = (here: here, there: there, part: _x.value.abs());
    } else if (_told) {
      _told = false;
      lean.value = null;
    }
  }

  /// The colours of the two in sight, and of those a finger could bring: they
  /// are read before it comes.
  void _readColours() {
    final (queue, index) = (_queue, _ahead ?? _index);
    for (final track in {
      _here,
      _there,
      if (widget.swipes) ...[
        if (index > 0) queue.elementAtOrNull(index - 1),
        queue.elementAtOrNull(index + 1),
      ],
    }) {
      if (track != null) ref.listen(_colourOf(track), (_, _) {});
    }
  }

  void _go(double to, [double velocity = 0]) {
    if (_reduced) {
      setState(() => _there = null);
      _x.value = 0;
      _tell();
      return;
    }
    _spring(to, velocity);
  }

  void _spring(double to, double velocity) {
    _x.animateWith(
      ArrivingSpring(
        FlumaelSprings.calm,
        from: _x.value,
        to: to,
        velocity: velocity,
      ),
    );
  }

  void _onTrack(PlayableTrack? now) {
    final old = _here;
    if (old?.id == now?.id) {
      _caughtUp();
      // Only its details came.
      setState(() => _here = now);
      _tell();
      return;
    }
    // The player is on its way through those a finger already left.
    if (_ahead != null && _passed.contains(now?.id)) return;
    // The one a finger uncovered is where it was: in a queue of two that
    // repeats, the same track is on both sides.
    final uncovered = _asked && _there?.id == now?.id;
    _land(old, now, uncovered ? _side : wayOf(ref, old, now));
  }

  /// The same track twice in a row is another play of it.
  void _onIndex(int index) {
    if (!_asked || index != _askedAt || _there?.id != _here?.id) return;
    _land(_here, _there, _side);
  }

  /// [now] plays, [way] of [old] in the queue; 0: it only fades in.
  void _land(PlayableTrack? old, PlayableTrack? now, int way) {
    _asked = false;
    _caughtUp();
    // Nor does it move out of sight, where it would stay half way.
    final still = !_seen || (widget.still?.call() ?? false);
    if (way == 0 || _reduced || still) {
      _x.stop();
      setState(() {
        _here = now;
        _there = null;
        _x.value = 0;
        if (!still) _fade++;
      });
      _tell();
      return;
    }
    final velocity = _x.isAnimating ? _x.velocity : 0.0;
    setState(() {
      _here = now;
      _there = old;
      _side = -way;
    });
    // The same picture, now counted from the new track.
    _x.value = (_x.value + way).clamp(-1.0, 1.0);
    _go(0, velocity);
  }

  bool _mayStart(Offset at) {
    if (!_can) return false;
    final view = View.of(context);
    final system = MediaQueryData.fromView(view).systemGestureInsets;
    final width = view.physicalSize.width / view.devicePixelRatio;
    return at.dx >= math.max(TrackDeck.edge, system.left) &&
        at.dx <= width - math.max(TrackDeck.edge, system.right);
  }

  /// The player is on [_here], or was never behind it.
  void _caughtUp() {
    _ahead = null;
    _passed.clear();
    if (!_asked) _late?.cancel();
  }

  /// The one asked for takes the place of the playing one before the player
  /// says so: the next finger starts from it.
  void _goAhead() {
    final old = _here;
    setState(() {
      if (old != null) _passed.add(old.id);
      _here = _there;
      _there = old;
      _side = -_side;
      _ahead = _askedAt;
      _asked = false;
    });
    _x.value = (_x.value - _side).clamp(-1.0, 1.0);
    _wait();
  }

  void _down(DragStartDetails _) {
    _x.stop();
    if (_asked) _goAhead();
    final (queue, index) = (_queue, _ahead ?? _index);
    // As the buttons go: on, round the end of a queue that repeats, but never
    // back round its start.
    final player = ref.read(playerControllerProvider).value;
    final goesOn = _ahead == null
        ? player?.hasNext ?? false
        : player?.repeatMode == TrackRepeatMode.all;
    _afterAt = index + 1 == queue.length && goesOn ? 0 : index + 1;
    _before = index > 0 ? queue.elementAtOrNull(index - 1) : null;
    _after = queue.length > 1 ? queue.elementAtOrNull(_afterAt) : null;
    _pull = 0;
    _lead = _reduced ? 0 : _x.value;
    _armed = false;
  }

  void _move(DragUpdateDetails d) {
    _pull += d.primaryDelta ?? 0;
    final pull = _pull / _width;
    final to = pull < 0 ? _after : _before;
    // Where it was as the finger came down stays under a finger that goes the
    // same way, and is soon made up for by one that goes the other.
    final lead = pull * _lead < 0
        ? _lead * math.max(0, 1 - pull.abs() / TrackDeck.catchUp)
        : _lead;
    // Nothing that way: it gives a little, and no more.
    final x = pull * (to == null ? 0.2 : 1) + lead;
    _show(x == 0 ? pull : x);
    if (!_reduced) _x.value = x.clamp(-1.0, 1.0);
    _arm(to != null && pull.abs() > TrackDeck.commit && _can);
  }

  /// The one beside the playing one while the deck is at [x].
  void _show(double x) {
    final (to, side) = x < 0 ? (_after, 1) : (_before, -1);
    if (identical(to, _there) && _side == side) return;
    setState(() {
      _there = to;
      _side = side;
    });
  }

  void _arm(bool now) {
    if (now && !_armed) unawaited(HapticFeedback.lightImpact());
    _armed = now;
  }

  void _up(double speed) {
    final v = speed / _width;
    final x = _pull / _width;
    final way = v.abs() > TrackDeck.flick
        ? (v * x > 0 ? -v.sign.toInt() : 0)
        : x.abs() > TrackDeck.commit
        ? -x.sign.toInt()
        : 0;
    // A room's host may have taken the permission back meanwhile.
    if (way == 0 || (way > 0 ? _after : _before) == null || !_can) {
      _go(0, v);
      return;
    }
    // A flick changes it only now.
    _arm(true);
    _show(-way.toDouble());
    // The last of where it was, for a flick shorter than that.
    if (_x.value * way > 0) _x.value = 0;
    _asked = true;
    _wait();
    if (!_reduced) _go(-way.toDouble(), v);
    // The one it uncovered, wherever the playing one is: the previous button
    // would start this one again.
    _askedAt = way > 0 ? _afterAt : (_ahead ?? _index) - 1;
    ref.read(playerControllerProvider.notifier).skipToQueueItem(_askedAt);
  }

  /// One that never comes gives its place back.
  void _wait() {
    _late?.cancel();
    _late = Timer(TrackDeck.patience, () {
      if (!mounted) return;
      final behind = _ahead != null;
      _asked = false;
      _caughtUp();
      final now = ref.read(currentTrackProvider).value;
      if (behind && now?.id != _here?.id) {
        _land(_here, now, queueDirection(_queue, _index, _here, now));
      } else {
        _go(0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(
        currentTrackProvider.select((s) => s.value),
        (_, now) => _onTrack(now),
      )
      ..listen(
        playerControllerProvider.select((s) => s.value?.queueIndex ?? 0),
        (_, index) => _onIndex(index),
      )
      // Kept heard: a finger reads them.
      ..listen(playerQueueProvider, (_, _) {})
      ..listen(roomControlsProvider, (_, _) {});
    final seen = TickerMode.valuesOf(context).enabled;
    // The one that takes another's place leaves the word to it.
    _lean = widget.takes == null ? PlayerLean.maybeOf(context) : null;
    if (seen && !_seen) {
      _asked = false;
      _caughtUp();
      _here = ref.read(currentTrackProvider).value;
      _there = null;
      _x.value = 0;
    }
    if (seen != _seen || _there != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tell();
      });
    }
    _seen = seen;
    if (_lean != null && seen) _readColours();
    final here = TrackFade(
      track: _fade,
      alignment: Alignment.centerLeft,
      child: widget.builder(context, _here, true),
    );
    final there = _there;
    return LayoutBuilder(
      builder: (context, c) {
        _width = c.maxWidth + widget.gap;
        Widget at(int side, Widget child) => AnimatedBuilder(
          key: ValueKey(side == 0),
          animation: _x,
          builder: (context, child) => Transform.translate(
            offset: Offset((_x.value + side) * _width, 0),
            child: child,
          ),
          child: child,
        );
        return RawGestureDetector(
          behavior: HitTestBehavior.translucent,
          gestures: {
            _DeckDrag: GestureRecognizerFactoryWithHandlers<_DeckDrag>(
              () => _DeckDrag(_mayStart),
              (drag) => drag
                ..onStart = _down
                ..onUpdate = _move
                ..onEnd = (d) => _up(d.primaryVelocity ?? 0),
            ),
          },
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              if (there != null)
                at(
                  _side,
                  ExcludeSemantics(
                    child: IgnorePointer(
                      child: widget.builder(context, there, false),
                    ),
                  ),
                ),
              at(0, here),
            ],
          ),
        );
      },
    );
  }
}

/// Leaves alone a finger that is not the deck's from the start: it is still
/// the player's own, or the system's.
class _DeckDrag extends HorizontalDragGestureRecognizer {
  _DeckDrag(this.mayStart);

  final bool Function(Offset at) mayStart;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      mayStart(event.position) && super.isPointerAllowed(event);
}

/// The playing cover where nothing swipes it: the new one fades in over the
/// old while the two go a little the way of the queue, in the cover's own cut.
/// They are larger by as much as they are off, so no edge of either shows.
class CoverTurn extends ConsumerStatefulWidget {
  final Widget Function(PlayableTrack? track) builder;

  const CoverTurn({super.key, required this.builder});

  @override
  ConsumerState<CoverTurn> createState() => _CoverTurnState();
}

class _CoverTurnState extends ConsumerState<CoverTurn> {
  /// Of the cover's side: 24 of 680.
  static const double _travel = 0.035;

  PlayableTrack? _last;
  int _way = 0;

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(currentTrackProvider.select((s) => s.value));
    if (track?.id != _last?.id) {
      _way = FlumaelMotion.reduced(context) ? 0 : wayOf(ref, _last, track);
    }
    _last = track;
    final key = ValueKey(track?.id);
    final way = _way;
    return AnimatedSwitcher(
      duration: FlumaelMotion.swap(context, FlumaelMotion.surfaceIn),
      switchInCurve: FlumaelMotion.curve,
      switchOutCurve: FlumaelMotion.curve.flipped,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.passthrough, children: [...previous, ?current]),
      transitionBuilder: (child, animation) {
        final arriving = child.key == key;
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) => FractionalTranslation(
            translation: Offset(
              (arriving ? way : -way) * _travel * (1 - animation.value),
              0,
            ),
            // The old one stays whole under the new: the ground never
            // shows through the two.
            child: Transform.scale(
              scale: way == 0 ? 1 : 1 + 2 * _travel * (1 - animation.value),
              child: Opacity(
                opacity: arriving ? animation.value.clamp(0.0, 1.0) : 1,
                child: child,
              ),
            ),
          ),
          child: ExcludeSemantics(excluding: !arriving, child: child),
        );
      },
      child: KeyedSubtree(key: key, child: widget.builder(track)),
    );
  }
}
