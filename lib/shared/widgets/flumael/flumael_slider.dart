import 'dart:io';
import 'dart:math' as math;

import 'package:flumael/shared/widgets/flumael/immediate_scroll_blocker.dart';
import 'package:flumael/shared/widgets/flumael/pill_interaction_tracker.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The app's slider: Material's thick track, filled up to the value, and an
/// upright handle with a gap at both sides that thins while held. With
/// [wave] it is the thin line of a [WavySeekBar].
///
/// Tap or drag (the whole track is the target; a vertical drag that starts
/// on it still scrolls the page); with the keyboard, ←/→ (and ↑/↓) move a
/// step, Page Up/Down a tenth, Home/End the ends. A screen reader hears it
/// as an adjustable slider with its [semanticLabel] and value, and can
/// raise or lower it.
///
/// [onChanged] follows the finger; [onChangeEnd] fires once per gesture and
/// once per key press — write settings and seek there.
class FlumaelSlider extends StatefulWidget {
  final double value;
  final double min;
  final double max;

  /// Where the fill starts, for a value that goes both ways from a rest (0 dB,
  /// 0 ms): the track is parted there. Null: from the start.
  final double? origin;

  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final bool enabled;

  /// Discrete steps the value snaps to.
  final int? divisions;

  final String? semanticLabel;

  /// Null: a thick track. Otherwise the thin line of a [WavySeekBar], waving
  /// while true.
  final bool? wave;

  /// Not to be moved, and no less alive for it: the line alone, in its own
  /// colours, without the handle.
  final bool bare;

  /// How the value is read out ("40 s", "−2:41"); defaults to a percentage.
  final String Function(double value)? semanticFormat;

  const FlumaelSlider({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 1,
    this.origin,
    this.onChangeStart,
    this.onChanged,
    this.onChangeEnd,
    this.enabled = true,
    this.divisions,
    this.semanticLabel,
    this.semanticFormat,
    this.wave,
    this.bare = false,
  }) : assert(divisions == null || divisions > 0);

  static const double track = 16;
  static const double handle = 4;
  static const double handleHeld = 2;
  static const double height = 44;

  /// Between the handle and the track at both sides.
  static const double gap = 6;

  @override
  State<FlumaelSlider> createState() => _FlumaelSliderState();
}

/// How far through a track, on a line that waves while it plays, flattens
/// when it is paused, and is flat under reduce motion.
///
/// A [FlumaelSlider] in everything else: gestures, keys, semantics. The wave
/// has a ticker of its own that only repaints, and only runs while it moves
/// and can be seen.
class WavySeekBar extends StatelessWidget {
  final double value;
  final bool playing;
  final bool enabled;

  /// Only looked at: a line with no handle.
  final bool bare;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final String? semanticLabel;
  final String Function(double value)? semanticFormat;

  const WavySeekBar({
    super.key,
    required this.value,
    required this.playing,
    this.enabled = true,
    this.bare = false,
    this.onChangeStart,
    this.onChanged,
    this.onChangeEnd,
    this.semanticLabel,
    this.semanticFormat,
  });

  static const double height = 24;

  /// Whether the wave (and the light over "Preparing next") may move at all.
  /// Off under `flutter test`, where a line that moves for ever would keep
  /// every `pumpAndSettle` over a player from settling. The tests of the wave
  /// itself turn it on.
  static bool animate = !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  Widget build(BuildContext context) => FlumaelSlider(
    value: value,
    enabled: enabled && !bare,
    bare: bare,
    onChangeStart: onChangeStart,
    onChanged: onChanged,
    onChangeEnd: onChangeEnd,
    semanticLabel: semanticLabel,
    semanticFormat: semanticFormat,
    wave: playing,
  );
}

/// The wave's height and place, stepped by its own ticker.
class _Wave extends ChangeNotifier {
  _Wave(TickerProvider vsync, {required bool on}) : _amount = on ? 1 : 0 {
    _ticker = vsync.createTicker(_step);
  }

  /// Radians a second, and how fast the wave rises and falls.
  static const double _speed = 4.2;
  static const double _ease = 0.14;

  late final Ticker _ticker;
  Duration? _last;
  double _target = 0;
  double _amount;
  double _phase = 0;

  /// 0 flat, 1 full height.
  double get amount => _amount;
  double get phase => _phase;

  /// [moves] false goes there at once and stands.
  void turn({required bool on, required bool moves}) {
    _target = on ? 1 : 0;
    if (!moves) {
      _ticker.stop();
      if (_amount != _target) {
        _amount = _target;
        notifyListeners();
      }
      return;
    }
    if (!_ticker.isActive && (on || _amount > 0)) {
      _last = null;
      _ticker.start();
    }
  }

  void _step(Duration at) {
    final last = _last;
    _last = at;
    if (last == null) return;
    final dt = math.min(0.05, (at - last).inMicroseconds / 1e6);
    _amount += (_target - _amount) * math.min(1, dt / _ease);
    if (_target == 0 && _amount < 0.01) {
      _amount = 0;
      _ticker.stop();
    }
    _phase = (_phase + dt * _speed * _target) % (2 * math.pi);
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _FlumaelSliderState extends State<FlumaelSlider>
    with TickerProviderStateMixin {
  static const double _tapMovementSlop = 4.0;

  double _layoutWidth = 0;
  bool _focus = false;
  bool _dragging = false;
  final _interaction = PillInteractionTracker();

  // Arena gating — see [ImmediateScrollBlocker].
  bool _gestureAccepted = false;
  Offset? _downLocal;
  Offset? _lastLocal;
  bool _pendingUp = false;

  late final AnimationController _position = AnimationController(
    vsync: this,
    duration: FlumaelMotion.state,
  )..addListener(_onPositionTick);
  Animation<double>? _positionAnimation;
  late double _displayValue = _clamped;
  double? _animationTarget;

  double get _range => widget.max - widget.min;
  double get _clamped => widget.value.clamp(widget.min, widget.max);

  double get _progress {
    if (_range <= 0) return 0;
    return (_displayValue.clamp(widget.min, widget.max) - widget.min) / _range;
  }

  _Wave? _wave;

  void _turnWave() {
    final on = widget.wave;
    if (on == null) return;
    final reduced = FlumaelMotion.reduced(context);
    (_wave ??= _Wave(
      this,
      on: on && !reduced,
    )).turn(on: on && !reduced, moves: WavySeekBar.animate && !reduced);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _turnWave();
  }

  void _onPositionTick() {
    final a = _positionAnimation;
    if (a != null) _displayValue = a.value;
  }

  @override
  void didUpdateWidget(covariant FlumaelSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wave != widget.wave) _turnWave();
    final target = _clamped;
    // While the finger moves, the handle is exactly under it.
    if (_dragging && _interaction.moved) {
      _position.stop();
      _positionAnimation = null;
      _displayValue = target;
      return;
    }
    // A parent rebuild with the value already being animated to must not
    // restart the tween.
    if (_position.isAnimating &&
        _animationTarget != null &&
        (_animationTarget! - target).abs() < 1e-6) {
      return;
    }
    if ((_displayValue - target).abs() > 1e-6) {
      // A small jump (a playback tick) is set; a real one — a tap on the
      // track, a key — glides, unless motion is reduced.
      if (FlumaelMotion.reduced(context) ||
          (_range > 0 && (_displayValue - target).abs() / _range < 0.02)) {
        _position.stop();
        _positionAnimation = null;
        _displayValue = target;
        return;
      }
      _position.stop();
      _animationTarget = target;
      _positionAnimation = Tween<double>(
        begin: _displayValue,
        end: target,
      ).animate(CurvedAnimation(parent: _position, curve: FlumaelMotion.curve));
      _position.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _position.dispose();
    _wave?.dispose();
    super.dispose();
  }

  double _snap(double raw) {
    final d = widget.divisions;
    if (d == null || _range <= 0) return raw;
    final step = _range / d;
    return (widget.min + ((raw - widget.min) / step).round() * step).clamp(
      widget.min,
      widget.max,
    );
  }

  double _valueAt(double dx) {
    if (_layoutWidth <= 0 || _range <= 0) return widget.min;
    final f = (dx / _layoutWidth).clamp(0.0, 1.0);
    return _snap(widget.min + f * _range);
  }

  // ── pointer ──

  void _onGestureAccepted() {
    if (!mounted) return;
    _gestureAccepted = true;
    if (widget.enabled && !_dragging) setState(() => _dragging = true);
    final down = _downLocal;
    if (down != null && widget.enabled) {
      final v = _valueAt(down.dx);
      widget.onChangeStart?.call(v);
      widget.onChanged?.call(v);
    }
    final last = _lastLocal;
    if (last != null && last != down) _handleMove(last);
    if (_pendingUp) {
      final up = last ?? down;
      if (up != null) _handleEnd(up);
      _pendingUp = false;
    }
  }

  void _onGestureRejected() {
    _gestureAccepted = false;
    _downLocal = null;
    _lastLocal = null;
    _pendingUp = false;
    _interaction.clearMovement();
    if (_dragging) setState(() => _dragging = false);
  }

  void _handleMove(Offset local) {
    if (!widget.enabled) return;
    _interaction.updateMove(dx: local.dx, slop: _tapMovementSlop);
    widget.onChanged?.call(_valueAt(local.dx));
  }

  void _handleEnd(Offset local) {
    if (!widget.enabled) return;
    _interaction.clearMovement();
    if (_dragging) setState(() => _dragging = false);
    widget.onChangeEnd?.call(_valueAt(local.dx));
  }

  // ── keyboard and semantics ──

  double get _step {
    final d = widget.divisions;
    if (d != null) return _range / d;
    return _range * 0.05;
  }

  void _stepBy(double delta) => _set(_clamped + delta);

  void _set(double raw) {
    if (!widget.enabled) return;
    final v = _snap(raw.clamp(widget.min, widget.max));
    if ((v - _clamped).abs() < 1e-9) return;
    widget.onChangeStart?.call(v);
    widget.onChanged?.call(v);
    widget.onChangeEnd?.call(v);
  }

  String _read(double v) =>
      widget.semanticFormat?.call(v) ??
      '${(_range <= 0 ? 0 : (v - widget.min) / _range * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final enabled = widget.enabled;
    final alive = enabled || widget.bare;
    final wavy = widget.wave != null;
    final height = wavy ? WavySeekBar.height : FlumaelSlider.height;
    final discrete = widget.divisions;

    final value = _clamped;
    final up = (value + _step).clamp(widget.min, widget.max);
    final down = (value - _step).clamp(widget.min, widget.max);

    return Semantics(
      slider: true,
      enabled: enabled,
      label: widget.semanticLabel,
      value: _read(value),
      increasedValue: _read(up),
      decreasedValue: _read(down),
      onIncrease: enabled ? () => _stepBy(_step) : null,
      onDecrease: enabled ? () => _stepBy(-_step) : null,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) {
          setState(() => _focus = v);
          if (v) revealFocused(context);
        },
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowRight): _Step(1),
          SingleActivator(LogicalKeyboardKey.arrowUp): _Step(1),
          SingleActivator(LogicalKeyboardKey.arrowLeft): _Step(-1),
          SingleActivator(LogicalKeyboardKey.arrowDown): _Step(-1),
          SingleActivator(LogicalKeyboardKey.pageUp): _Step(10),
          SingleActivator(LogicalKeyboardKey.pageDown): _Step(-10),
          SingleActivator(LogicalKeyboardKey.home): _Step.min(),
          SingleActivator(LogicalKeyboardKey.end): _Step.max(),
        },
        actions: {
          _Step: CallbackAction<_Step>(
            onInvoke: (intent) {
              if (intent.toEnd != null) {
                _set(intent.toEnd! < 0 ? widget.min : widget.max);
              } else if (intent.pages == 10 || intent.pages == -10) {
                _stepBy(_range * 0.1 * intent.pages.sign);
              } else {
                _stepBy(_step * intent.pages);
              }
              return null;
            },
          ),
        },
        // A touch just above or below a thin line is meant for it.
        child: MinHitArea(
          minSize: Pressable.minHitSize(Theme.of(context).platform),
          child: RawGestureDetector(
            gestures: {
              ImmediateScrollBlocker:
                  GestureRecognizerFactoryWithHandlers<ImmediateScrollBlocker>(
                    () => ImmediateScrollBlocker(
                      onAccepted: _onGestureAccepted,
                      onRejected: _onGestureRejected,
                    ),
                    (_) {},
                  ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                _downLocal = e.localPosition;
                _lastLocal = e.localPosition;
                _gestureAccepted = false;
                _pendingUp = false;
                if (enabled) {
                  _interaction.beginPress(startDx: e.localPosition.dx);
                }
              },
              onPointerMove: (e) {
                _lastLocal = e.localPosition;
                if (_gestureAccepted) _handleMove(e.localPosition);
              },
              onPointerUp: (e) {
                _lastLocal = e.localPosition;
                if (_gestureAccepted) {
                  _handleEnd(e.localPosition);
                } else {
                  _pendingUp = true;
                }
              },
              onPointerCancel: (e) {
                if (_gestureAccepted) {
                  _handleEnd(e.localPosition);
                } else {
                  _onGestureRejected();
                }
                _gestureAccepted = false;
                _downLocal = null;
                _lastLocal = null;
                _pendingUp = false;
              },
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _layoutWidth = constraints.maxWidth;
                  return TweenAnimationBuilder<double>(
                    tween: Tween(end: enabled && _dragging ? 1 : 0),
                    duration: FlumaelMotion.move(context, FlumaelMotion.micro),
                    curve: FlumaelMotion.curve,
                    builder: (context, held, _) => RepaintBoundary(
                      child: CustomPaint(
                        size: Size(constraints.maxWidth, height),
                        painter: _SliderPainter(
                          progressOf: () => _progress,
                          repaint: Listenable.merge([_position, _wave]),
                          progress: _progress,
                          origin: switch (widget.origin) {
                            final o? when _range > 0 =>
                              (o.clamp(widget.min, widget.max) - widget.min) /
                                  _range,
                            _ => null,
                          },
                          held: held,
                          focused: _focus,
                          wave: wavy ? _wave : null,
                          stops: discrete != null && discrete <= 20
                              ? discrete
                              : null,
                          handle: !widget.bare,
                          rest: !alive
                              ? t.disabledFill
                              : wavy
                              ? t.ink.withValues(alpha: 0.3)
                              : t.secondaryContainer,
                          fill: alive ? t.primary : t.inkDisabled,
                          onRest: enabled
                              ? t.onSecondaryContainer
                              : t.inkDisabled,
                          onFill: enabled ? t.onPrimary : t.ground,
                          ring: t.secondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Step extends Intent {
  final int pages;
  final int? toEnd;

  const _Step(this.pages) : toEnd = null;
  const _Step.min() : pages = 0, toEnd = -1;
  const _Step.max() : pages = 0, toEnd = 1;
}

class _SliderPainter extends CustomPainter {
  _SliderPainter({
    required this.progressOf,
    required Listenable repaint,
    required this.progress,
    required this.origin,
    required this.held,
    required this.focused,
    required this.wave,
    required this.handle,
    required this.stops,
    required this.rest,
    required this.fill,
    required this.onRest,
    required this.onFill,
    required this.ring,
  }) : super(repaint: repaint);

  /// Read at paint time, so the value's glide repaints without a rebuild.
  final ValueGetter<double> progressOf;

  /// Snapshot, for [shouldRepaint].
  final double progress;

  /// Where on the track the fill starts; null: at its start.
  final double? origin;

  /// 0 at rest, 1 while the handle is held.
  final double held;
  final bool focused;
  final _Wave? wave;
  final bool handle;

  /// The steps to mark on the track.
  final int? stops;
  final Color rest;
  final Color fill;
  final Color onRest;
  final Color onFill;
  final Color ring;

  static const double _line = 4;
  static const double _amplitude = 3;
  static const double _wavelength = 40;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    if (w <= FlumaelSlider.handle) return;
    const half = FlumaelSlider.handle / 2;
    // The handle's edges meet the track's ends.
    final x = half + progressOf() * (w - 2 * half);
    if (wave case final wave?) {
      _paintLine(canvas, size, x, wave);
    } else {
      _paintTrack(canvas, size, x);
    }
    if (!handle) return;

    final width =
        FlumaelSlider.handle -
        (FlumaelSlider.handle - FlumaelSlider.handleHeld) * held;
    final bar = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(x, size.height / 2),
        width: width,
        height: size.height,
      ),
      Radius.circular(width / 2),
    );
    canvas.drawRRect(bar, Paint()..color = fill);
    if (focused) {
      canvas.drawRRect(
        bar.inflate(
          FlumaelTokens.focusRingGap + FlumaelTokens.focusRingWidth / 2,
        ),
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = FlumaelTokens.focusRingWidth,
      );
    }
  }

  void _paintTrack(Canvas canvas, Size size, double x) {
    final w = size.width;
    final cy = size.height / 2;
    const reach = FlumaelSlider.handle / 2 + FlumaelSlider.gap;
    const half = FlumaelSlider.track / 2;
    void bar(double from, double to, Color color) {
      if (to - from < 1) return;
      // Round at the track's own ends, nearly square beside the handle.
      Radius end(bool outer) =>
          Radius.circular(math.min(outer ? half : 2, (to - from) / 2));
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          from,
          cy - half,
          to,
          cy + half,
          topLeft: end(from == 0),
          bottomLeft: end(from == 0),
          topRight: end(to == w),
          bottomRight: end(to == w),
        ),
        Paint()..color = color,
      );
    }

    final start = origin == null
        ? null
        : FlumaelSlider.handle / 2 + origin! * (w - FlumaelSlider.handle);
    if (start == null) {
      bar(0, x - reach, fill);
      bar(x + reach, w, rest);
    } else {
      // Parted at the rest, as the slices of a list are.
      const part = FlumaelTokens.segmentGap / 2;
      final low = math.min(x - reach, start - part);
      final high = math.max(x + reach, start + part);
      bar(0, low, rest);
      bar(high, w, rest);
      if (x > start) bar(start + part, x - reach, fill);
      if (x < start) bar(x + reach, start - part, fill);
    }
    // Where the track ends, and each step of one with few.
    final n = stops ?? 1;
    for (var i = stops == null && start == null ? 1 : 0; i <= n; i++) {
      final at = half + (w - 2 * half) * i / n;
      if ((at - x).abs() < reach + 2) continue;
      // The part in the track is the mark there.
      if (start != null && (at - start).abs() < half) continue;
      canvas.drawCircle(
        Offset(at, cy),
        2,
        Paint()
          ..color = (start == null ? at < x : (at - start) * (at - x) < 0)
              ? onFill
              : onRest,
      );
    }
  }

  void _paintLine(Canvas canvas, Size size, double x, _Wave wave) {
    final cy = size.height / 2;
    final reach =
        (handle ? FlumaelSlider.handle / 2 + FlumaelSlider.gap : 0) + _line / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _line
      ..strokeCap = StrokeCap.round;
    void line(double from, double to) {
      if (to > from) canvas.drawLine(Offset(from, cy), Offset(to, cy), paint);
    }

    const start = _line / 2;
    final end = size.width - _line / 2;
    paint.color = rest;
    line(x + reach, end);

    paint.color = fill;
    final to = x - reach;
    if (to <= start) return;
    final height = _amplitude * wave.amount;
    if (height < 0.05) {
      line(start, to);
      return;
    }
    double y(double at) =>
        cy + height * math.sin(at / _wavelength * 2 * math.pi - wave.phase);
    final path = Path()..moveTo(start, y(start));
    for (var at = start + 2; at < to; at += 2) {
      path.lineTo(at, y(at));
    }
    path.lineTo(to, y(to));
    canvas.drawPath(path, paint..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_SliderPainter o) =>
      o.progress != progress ||
      o.origin != origin ||
      o.held != held ||
      o.focused != focused ||
      o.wave != wave ||
      o.handle != handle ||
      o.stops != stops ||
      o.rest != rest ||
      o.fill != fill;
}
