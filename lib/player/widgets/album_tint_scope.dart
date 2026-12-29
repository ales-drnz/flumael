import 'dart:async';

import 'package:flumael/player/providers/album_tint_provider.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The whole app in the playing album's colour ([AlbumTones]).
///
/// The player turns first, by itself; the room follows once the colour has
/// stayed for [rest], so skipping through a queue does not flicker. It goes
/// there in [steps], not at every frame: each one rebuilds what is on screen.
class AlbumTintScope extends ConsumerStatefulWidget {
  final Widget child;

  const AlbumTintScope({super.key, required this.child});

  static const Duration rest = Duration(milliseconds: 250);
  static const Duration turn = Duration(milliseconds: 800);
  static const int steps = 10;

  @override
  ConsumerState<AlbumTintScope> createState() => _AlbumTintScopeState();
}

class _AlbumTintScopeState extends ConsumerState<AlbumTintScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: AlbumTintScope.turn,
    value: 1,
    // A colour is no movement: it changes under "Reduce motion" too.
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_onTurn);
  Timer? _rest;
  int _step = AlbumTintScope.steps;

  late Color? _seed = ref.read(albumTintProvider);
  Brightness? _brightness;
  late (FlumaelTokens, FlumaelTokens) _from;
  late (FlumaelTokens, FlumaelTokens) _to;
  late (FlumaelTokens, FlumaelTokens) _now;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    if (brightness == _brightness) return;
    _brightness = brightness;
    // Light and dark change at once, as the rest of the theme does.
    _step = AlbumTintScope.steps;
    _turn.value = 1;
    _from = _to = _now = AlbumTones.of(_seed, brightness);
  }

  void _onTurn() {
    final v = Curves.easeInOut.transform(_turn.value);
    final step = (v * AlbumTintScope.steps).round();
    if (step == _step) return;
    setState(() {
      _step = step;
      final at = step / AlbumTintScope.steps;
      _now = (
        FlumaelTokens.lerp(_from.$1, _to.$1, at),
        FlumaelTokens.lerp(_from.$2, _to.$2, at),
      );
    });
  }

  void _onSeed(Color? seed) {
    _rest?.cancel();
    if (seed == _seed) return;
    _rest = Timer(AlbumTintScope.rest, () {
      setState(() {
        _seed = seed;
        _from = _now;
        _to = AlbumTones.of(seed, _brightness!);
        _step = 0;
      });
      unawaited(_turn.forward(from: 0));
    });
  }

  @override
  void dispose() {
    _rest?.cancel();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(albumTintProvider, (_, seed) => _onSeed(seed));
    return PageTint(
      page: _now.$1,
      frame: _now.$2,
      target: _to,
      child: widget.child,
    );
  }
}
