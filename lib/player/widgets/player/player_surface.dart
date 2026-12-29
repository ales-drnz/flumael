import 'dart:async';

import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Between the colours of two tracks, as far as the deck of their covers is
/// from [here] to [there].
typedef FieldLean = ({Color here, Color there, double part});

/// Where a deck of covers says how far it is, for the [PlayerSurface] over it.
class PlayerLean extends InheritedWidget {
  final ValueNotifier<FieldLean?> lean;

  const PlayerLean({super.key, required this.lean, required super.child});

  static ValueNotifier<FieldLean?>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlayerLean>()?.lean;

  @override
  bool updateShouldNotify(PlayerLean old) => old.lean != lean;
}

/// Puts everything under it on the player's coloured field, in the playing
/// cover's colour. From one track's to the next's it goes in [steps], not at
/// every frame: each one builds again what the player holds.
///
/// It goes with the covers while they move ([PlayerLean]), a finger's too, and
/// by itself where it could not: the next colour was not known in time, or
/// nothing moved.
class PlayerSurface extends ConsumerStatefulWidget {
  final Widget child;

  const PlayerSurface({super.key, required this.child});

  static const int steps = 8;

  @override
  ConsumerState<PlayerSurface> createState() => _PlayerSurfaceState();
}

class _PlayerSurfaceState extends ConsumerState<PlayerSurface>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: FlumaelMotion.field,
    value: 1,
    // A colour is no movement: it changes under "Reduce motion" too.
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_onTurn);
  int _step = PlayerSurface.steps;

  /// How many steps a flick may have gone at its first word.
  static const int _joins = 2;

  Brightness? _brightness;
  late FlumaelTokens _from;
  late FlumaelTokens _to;
  late FlumaelTokens _now;

  late final _lean = ValueNotifier<FieldLean?>(null)..addListener(_onLean);

  /// What of [_lean] is shown; null: it goes by itself.
  ({Color here, Color there, int step})? _with;

  /// Two colours it could not join in time: it goes by itself between them.
  (Color, Color)? _alone;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    if (brightness == _brightness) return;
    _brightness = brightness;
    // Light and dark change at once, as the rest of the theme does.
    _step = PlayerSurface.steps;
    _turn.value = 1;
    _with = _alone = null;
    _from = _to = _now = FlumaelTokens.field(
      ref.read(playerFieldColorProvider),
      brightness,
    );
  }

  void _onTurn() {
    final v = FlumaelMotion.curve.transform(_turn.value);
    final step = (v * PlayerSurface.steps).round();
    if (step == _step) return;
    setState(() {
      _step = step;
      _now = _between(_from, _to, step / PlayerSurface.steps);
    });
  }

  FlumaelTokens _field(Color color) => FlumaelTokens.field(color, _brightness!);

  void _onLean() {
    final lean = _lean.value;
    if (lean == null) {
      _alone = null;
      if (_with == null) return;
      _with = null;
      _to = _now;
      return _onColor(ref.read(playerFieldColorProvider));
    }
    final step = (lean.part.clamp(0.0, 1.0) * PlayerSurface.steps).round();
    final next = (here: lean.here, there: lean.there, step: step);
    if (next == _with) return;
    if (_with == null) {
      // Only from where the colour is: it never jumps to join the covers.
      final pair = (lean.here, lean.there);
      if (pair == _alone) return;
      final joins =
          step <= _joins && _field(lean.here) == _now ||
          step >= PlayerSurface.steps - _joins && _field(lean.there) == _now;
      if (!joins) {
        _alone = pair;
        return;
      }
    }
    _turn.stop();
    _with = next;
    final now = _between(
      _field(lean.here),
      _field(lean.there),
      step / PlayerSurface.steps,
    );
    if (now != _now) setState(() => _now = now);
  }

  void _onColor(Color color) {
    if (_with != null) return;
    final to = _field(color);
    if (to == _to) return;
    _from = _now;
    _to = to;
    _step = 0;
    unawaited(_turn.forward(from: 0));
  }

  /// In the light theme the ink of two fields may be white and black: each
  /// step takes its own, never a grey between them.
  static FlumaelTokens _between(
    FlumaelTokens from,
    FlumaelTokens to,
    double t,
  ) {
    if (t <= 0 || t >= 1) return t <= 0 ? from : to;
    return from.primary == from.onSurface && to.primary == to.onSurface
        ? FlumaelTokens.onField(Color.lerp(from.ground, to.ground, t)!)
        : FlumaelTokens.lerp(from, to, t);
  }

  @override
  void dispose() {
    // Not disposed: a deck that goes with it still says so after the frame.
    _lean.removeListener(_onLean);
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(playerFieldColorProvider, (_, color) => _onColor(color));
    return PlayerLean(
      lean: _lean,
      child: TokenScope(tokens: _now, child: widget.child),
    );
  }
}
