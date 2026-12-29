import 'package:flumael/player/audio/providers/spectrum_provider.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Compact 3-bar visualiser driven by the engine's real-time FFT.
///
/// Subscribes to [spectrumBandsProvider] and renders each log-spaced
/// band (lows / mids / highs) as a vertical bar, post-DSP. mpv's
/// spectrum pipeline is configured to emit exactly [_kBandCount] bands
/// at the player level (`MpvPlayer.init` calls
/// `setSpectrum(SpectrumSettings(bandCount: 3))`), so the data the
/// widget receives is already at draw resolution — no downsampling.
///
/// The pipeline is lazy: when the last of these that can be seen goes,
/// mpv tears down the FFT and the poll loop. Heights
/// react to what the user is hearing (after volume, EQ, compressor, …)
/// — no fake animation timers.
///
/// A reading repaints the bars and nothing else: no build, no layout. A
/// paused player sends none, and the bars keep the last one.
class MusicVisualizer extends ConsumerStatefulWidget {
  static const int _kBandCount = 3;

  final Color? color;

  static const Size size = Size(16, 14);

  /// The bars' heights, as fractions of its height, while nothing moves them.
  static const List<double> restProfile = [0.55, 1.0, 0.75];

  /// Below this on every band the spectrum is silence, and the bars rest.
  static const double restThreshold = 0.02;

  /// Smoothing between spectrum readings (~30 a second), not a UI movement:
  /// under reduce motion the bars stand still anyway.
  static const Duration _barEase = Duration(milliseconds: 80);

  const MusicVisualizer({super.key, this.color});

  @override
  ConsumerState<MusicVisualizer> createState() => _MusicVisualizerState();
}

class _MusicVisualizerState extends ConsumerState<MusicVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ease = AnimationController(
    vsync: this,
    duration: MusicVisualizer._barEase,
    value: 1,
  );
  late final _Levels _levels = _Levels(_ease);

  @override
  void dispose() {
    _ease.dispose();
    super.dispose();
  }

  bool _live = false;

  /// Goes to [bands], or stands there at once with [jump].
  void _onBands(List<double>? bands, {bool jump = false}) {
    if (bands == null) return;
    // In silence the bars stand in a fixed equaliser profile. At the 20 %
    // stub each, three rounded squares on the bottom edge read as the
    // "more" glyph of a menu.
    final to = bands.every((v) => v < MusicVisualizer.restThreshold)
        ? MusicVisualizer.restProfile
        : [
            for (var i = 0; i < MusicVisualizer._kBandCount; i++)
              // Clamp and baseline: a band at zero, or missing, still shows
              // a small stub instead of disappearing.
              (i < bands.length ? bands[i].clamp(0.0, 1.0) : 0.0) * 0.8 + 0.2,
          ];
    if (_levels.turnTo(to)) jump ? _ease.value = 1 : _ease.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    // Only while it can be seen: a page covered by another, a section not on
    // screen (their TickerMode is off) and reduce motion listen to nothing —
    // the spectrum ticks ~30 times a second and keeps mpv's analysis alive.
    final live =
        TickerMode.valuesOf(context).enabled &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (live) {
      ref.listen(spectrumBandsProvider, (_, next) => _onBands(next.value));
      // The reading another one of these already shows.
      if (!_live) _onBands(ref.read(spectrumBandsProvider).value, jump: true);
    } else {
      _levels.turnTo(MusicVisualizer.restProfile);
      _ease.value = 1;
    }
    _live = live;
    return RepaintBoundary(
      child: SizedBox.fromSize(
        size: MusicVisualizer.size,
        child: CustomPaint(
          painter: _BarsPainter(
            _levels,
            widget.color ?? FlumaelTokens.of(context).ink,
          ),
        ),
      ),
    );
  }
}

/// The bars' heights on their way from one reading to the next.
class _Levels {
  final Animation<double> ease;
  List<double> _from = MusicVisualizer.restProfile;
  List<double> _to = MusicVisualizer.restProfile;

  _Levels(this.ease);

  /// The share of the height bar [i] has now.
  double operator [](int i) =>
      _from[i] + (_to[i] - _from[i]) * Curves.easeOut.transform(ease.value);

  /// Whether [next] is somewhere new, to start for from where the bars are.
  bool turnTo(List<double> next) {
    if (listEquals(next, _to)) return false;
    _from = [for (var i = 0; i < next.length; i++) this[i]];
    _to = next;
    return true;
  }
}

/// The bars side by side at even distances, each centred: the profile sits
/// in the middle of whatever holds it (the playing row's disc), not on its
/// edge.
class _BarsPainter extends CustomPainter {
  final _Levels levels;
  final Color color;

  _BarsPainter(this.levels, this.color) : super(repaint: levels.ease);

  static const Radius _radius = Radius.circular(2);

  @override
  void paint(Canvas canvas, Size size) {
    const count = MusicVisualizer._kBandCount;
    final bar = size.width / count * 0.6;
    final gap = (size.width - bar * count) / (count + 1);
    final paint = Paint()..color = color;
    for (var i = 0; i < count; i++) {
      final height = levels[i] * size.height;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            gap + i * (bar + gap),
            (size.height - height) / 2,
            bar,
            height,
          ),
          _radius,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.color != color || old.levels != levels;
}
