import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/network_wait_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Between the two times, while the next track is being loaded ahead: a few
/// words a light passes over. While the player waits for the network they say
/// that instead, and only then does a screen reader hear them.
class PreparingNext extends ConsumerStatefulWidget {
  final StrutStyle strut;

  const PreparingNext({super.key, required this.strut});

  /// A load shorter than this is not said, and what is said stays long
  /// enough to be read: nothing blinks.
  static const Duration after = Duration(milliseconds: 300);
  static const Duration least = Duration(milliseconds: 1600);

  @override
  ConsumerState<PreparingNext> createState() => _PreparingNextState();
}

class _PreparingNextState extends ConsumerState<PreparingNext> {
  Timer? _appear;
  Timer? _hold;
  bool _loading = false;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      preparingNextProvider.select((s) => s.value ?? false),
      (_, loading) => _onLoading(loading),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _appear?.cancel();
    _hold?.cancel();
    super.dispose();
  }

  void _onLoading(bool loading) {
    _loading = loading;
    _appear?.cancel();
    if (!loading) {
      if (_shown && !(_hold?.isActive ?? false)) setState(() => _shown = false);
      return;
    }
    if (_shown) return;
    _appear = Timer(PreparingNext.after, () {
      setState(() => _shown = true);
      _hold = Timer(PreparingNext.least, () {
        if (!_loading) setState(() => _shown = false);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final waits = ref.watch(networkWaitShownProvider);
    final words = waits
        ? l10n.playerWaitingForNetwork
        : _shown
        ? l10n.playerPreparingNext
        : null;
    return AnimatedSwitcher(
      duration: FlumaelMotion.swap(context, FlumaelMotion.state),
      child: words == null
          ? const SizedBox.shrink()
          : Semantics(
              key: ValueKey(words),
              liveRegion: waits,
              child: ExcludeSemantics(
                excluding: !waits,
                child: _Shimmer(words, strut: widget.strut),
              ),
            ),
    );
  }
}

/// Words in the quiet ink with a band of the full one going over them. Under
/// *Reduce motion* they are still, in the muted ink.
class _Shimmer extends StatefulWidget {
  final String text;
  final StrutStyle strut;

  const _Shimmer(this.text, {required this.strut});

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pass = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final moves = WavySeekBar.animate && !FlumaelMotion.reduced(context);
    if (moves && !_pass.isAnimating) _pass.repeat();
    if (!moves) _pass.stop();
  }

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    // Whole in any room there is: a bar can be short.
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        widget.text,
        maxLines: 1,
        style: FlumaelTokens.caption(color: t.inkMuted),
        strutStyle: widget.strut,
      ),
    );
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _pass,
        child: text,
        builder: (context, child) => !_pass.isAnimating
            ? child!
            : ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (box) => LinearGradient(
                  // The muted ink is too near the full one to show a light.
                  colors: [t.inkQuiet, t.ink, t.inkQuiet],
                  stops: const [0.3, 0.5, 0.7],
                  // From wholly before the words to wholly past them.
                  transform: _Slide(_pass.value * 2 - 1),
                ).createShader(box),
                child: child,
              ),
      ),
    );
  }
}

class _Slide extends GradientTransform {
  final double by;

  const _Slide(this.by);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * by, 0, 0);
}
