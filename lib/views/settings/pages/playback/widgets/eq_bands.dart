import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The equalizer's ten bands side by side, each a track with a knob, filled
/// from 0 dB, over what they are called by who listens: bass, mids, treble.
/// The band in hand says its gain in its name's place, and it snaps to half a
/// decibel.
///
///  * **Pointer.** A drag that starts on a knob moves that band; with a
///    mouse, a drag anywhere moves the nearest one. A tap sets the nearest
///    band to where it landed. A touch drag that starts away from the knobs
///    is the page's: it scrolls. Nothing moves until the gesture is the
///    bands', and one taken away (the scroll won, the pointer was
///    cancelled) puts them back instead of committing it.
///  * **Keyboard.** Tab focuses the bands; ←/→ pick a band, ↑/↓ move it by
///    half a decibel, Page ↑/↓ by three, Home puts it back to 0 dB.
///  * **Screen readers.** One adjustable node per band, "31 Hz, +1.5 dB".
///
/// Reports the final gains through [onChangeEnd] — on release, or once per
/// key; the settings are written then, not per frame.
class EqBands extends StatefulWidget {
  final List<double> gains;
  final List<String> bands;
  final bool enabled;
  final ValueChanged<List<double>> onChangeEnd;

  const EqBands({
    super.key,
    required this.gains,
    required this.bands,
    required this.enabled,
    required this.onChangeEnd,
  });

  /// The gain at the top and, taken away, at the bottom.
  static const double maxGain = 15;

  /// A key's step, and Page ↑/↓'s.
  static const double step = 0.5;
  static const double pageStep = 3;

  /// How far from a knob's centre a touch still grabs it.
  static const double grabRadius = 28;

  @override
  State<EqBands> createState() => _EqBandsState();
}

class _EqBandsState extends State<EqBands> {
  List<double>? _live;

  /// The band a pointer is moving.
  int? _band;

  /// The band the keyboard is on.
  int _keyBand = 0;
  bool _focused = false;

  Size _size = Size.zero;

  static const double _pad = 22;
  static const double _labels = 44;

  List<double> get _gains => _live ?? widget.gains;
  int get _count => widget.gains.length;

  double _xOf(int i, double w) => _pad + i * (w - 2 * _pad) / (_count - 1);

  double _yOf(double g) {
    final h = _size.height - _labels;
    return h / 2 - g / EqBands.maxGain * (h / 2 - _pad);
  }

  int _nearest(Offset p) => List.generate(_count, (i) => i).reduce(
    (a, b) =>
        (p.dx - _xOf(a, _size.width)).abs() <=
            (p.dx - _xOf(b, _size.width)).abs()
        ? a
        : b,
  );

  /// The band whose knob is under [p], if any.
  int? _knobAt(Offset p) {
    final i = _nearest(p);
    final c = Offset(_xOf(i, _size.width), _yOf(_gains[i]));
    return (p - c).distance <= EqBands.grabRadius ? i : null;
  }

  double _snap(double g) =>
      ((g * 2).roundToDouble() / 2).clamp(-EqBands.maxGain, EqBands.maxGain);

  double _gainAt(Offset p) {
    final h = _size.height - _labels;
    return _snap((h / 2 - p.dy) / (h / 2 - _pad) * EqBands.maxGain);
  }

  void _setLive(int band, double gain) {
    final next = List<double>.of(_gains);
    if (next[band] == gain) return;
    next[band] = gain;
    setState(() => _live = next);
  }

  // ── pointer ──

  bool _allowDrag(PointerDownEvent e) =>
      widget.enabled &&
      (e.kind == PointerDeviceKind.mouse || _knobAt(e.localPosition) != null);

  void _dragStart(DragStartDetails d) {
    _band = _knobAt(d.localPosition) ?? _nearest(d.localPosition);
    _setLive(_band!, _gainAt(d.localPosition));
  }

  void _dragUpdate(DragUpdateDetails d) {
    final band = _band;
    if (band != null) _setLive(band, _gainAt(d.localPosition));
  }

  /// A drag recogniser ends an accepted drag the same way on a lift and on
  /// a cancel; the cancel is seen here first (render-object listeners get
  /// the event before the recognisers do), so the end can tell them apart.
  bool _cancelled = false;

  void _dragEnd(DragEndDetails _) => _cancelled ? _discard() : _commit();

  void _commit() {
    final live = _live;
    setState(() {
      _band = null;
      _live = null;
    });
    if (live != null) widget.onChangeEnd(live);
  }

  /// The gesture was taken away: nothing was chosen, put the bands back.
  void _discard() {
    if (_band == null && _live == null) return;
    setState(() {
      _band = null;
      _live = null;
    });
  }

  void _tapUp(TapUpDetails d) {
    final band = _nearest(d.localPosition);
    _keyBand = band;
    _setLive(band, _gainAt(d.localPosition));
    _commit();
  }

  // ── keyboard and semantics ──

  void _nudge(int band, double delta) => _setBand(band, _gains[band] + delta);

  void _setBand(int band, double gain) {
    if (!widget.enabled) return;
    final g = _snap(gain);
    if (g == _gains[band]) return;
    final next = List<double>.of(_gains)..[band] = g;
    widget.onChangeEnd(next);
  }

  String _db(double g) =>
      '${decimalLabel(AppLocalizations.of(context).localeName, g, signed: true)} dB';

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final enabled = widget.enabled;
    return LayoutBuilder(
      builder: (context, c) {
        _size = Size(c.maxWidth, c.maxHeight);
        final gains = _gains;
        return FocusableActionDetector(
          enabled: enabled,
          onShowFocusHighlight: (v) {
            setState(() => _focused = v);
            if (v) revealFocused(context);
          },
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.arrowLeft): _Band(-1),
            SingleActivator(LogicalKeyboardKey.arrowRight): _Band(1),
            SingleActivator(LogicalKeyboardKey.arrowUp): _Gain(EqBands.step),
            SingleActivator(LogicalKeyboardKey.arrowDown): _Gain(-EqBands.step),
            SingleActivator(LogicalKeyboardKey.pageUp): _Gain(EqBands.pageStep),
            SingleActivator(LogicalKeyboardKey.pageDown): _Gain(
              -EqBands.pageStep,
            ),
            SingleActivator(LogicalKeyboardKey.home): _Gain.reset(),
          },
          actions: {
            _Band: CallbackAction<_Band>(
              onInvoke: (i) => setState(
                () => _keyBand = (_keyBand + i.delta).clamp(0, _count - 1),
              ),
            ),
            _Gain: CallbackAction<_Gain>(
              onInvoke: (i) => i.delta == null
                  ? _setBand(_keyBand, 0)
                  : _nudge(_keyBand, i.delta!),
            ),
          },
          child: Stack(
            children: [
              RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                gestures: {
                  _KnobDrag: GestureRecognizerFactoryWithHandlers<_KnobDrag>(
                    () => _KnobDrag(allow: _allowDrag),
                    (r) => r
                      ..dragStartBehavior = DragStartBehavior.down
                      ..onStart = _dragStart
                      ..onUpdate = _dragUpdate
                      ..onEnd = _dragEnd
                      ..onCancel = _discard,
                  ),
                  TapGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        TapGestureRecognizer
                      >(
                        TapGestureRecognizer.new,
                        (r) => r.onTapUp = enabled ? _tapUp : null,
                      ),
                },
                child: Listener(
                  onPointerDown: (_) => _cancelled = false,
                  onPointerCancel: (_) => _cancelled = true,
                  child: MouseRegion(
                    cursor: enabled
                        ? SystemMouseCursors.resizeUpDown
                        : MouseCursor.defer,
                    child: CustomPaint(
                      size: _size,
                      painter: _BandsPainter(
                        gains: gains,
                        figure: (g) =>
                            decimalLabel(l10n.localeName, g, signed: true),
                        bands: widget.bands,
                        zones: [
                          l10n.settingsEqBass,
                          l10n.settingsEqMids,
                          l10n.settingsEqTreble,
                        ],
                        active: _band ?? (_focused ? _keyBand : null),
                        focused: _focused ? _keyBand : null,
                        ink: enabled ? t.ink : t.inkDisabled,
                        muted: enabled ? t.inkMuted : t.inkDisabled,
                        fill: enabled ? t.primary : t.inkDisabled,
                        track: FillLevel.control(context),
                        ground: FillLevel.segment(context),
                      ),
                    ),
                  ),
                ),
              ),
              // One adjustable node per band, where its knob is.
              for (var i = 0; i < _count; i++)
                Positioned(
                  left: _xOf(i, _size.width) - 16,
                  top: 0,
                  width: 32,
                  height: _size.height,
                  child: Semantics(
                    slider: true,
                    enabled: enabled,
                    label: l10n.settingsEqBand(widget.bands[i]),
                    value: _db(gains[i]),
                    increasedValue: _db(_snap(gains[i] + EqBands.step)),
                    decreasedValue: _db(_snap(gains[i] - EqBands.step)),
                    onIncrease: enabled ? () => _nudge(i, EqBands.step) : null,
                    onDecrease: enabled ? () => _nudge(i, -EqBands.step) : null,
                    child: const SizedBox.expand(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// A vertical drag that the bands take only when it starts on a knob (or
/// comes from a mouse, which scrolls with its wheel): any other touch drag
/// is left to the page's scroll view.
class _KnobDrag extends VerticalDragGestureRecognizer {
  final bool Function(PointerDownEvent) allow;

  _KnobDrag({required this.allow});

  @override
  bool isPointerAllowed(PointerEvent event) =>
      event is PointerDownEvent &&
      allow(event) &&
      super.isPointerAllowed(event);
}

class _Band extends Intent {
  final int delta;
  const _Band(this.delta);
}

class _Gain extends Intent {
  /// Null: back to 0 dB.
  final double? delta;
  const _Gain(double this.delta);
  const _Gain.reset() : delta = null;
}

class _BandsPainter extends CustomPainter {
  final List<double> gains;
  final String Function(double gain) figure;
  final List<String> bands;

  /// The names of the three parts, and the last band of the first two.
  final List<String> zones;
  static const _zoneEnds = [2, 6];
  final int? active;

  /// The band the keyboard is on, ringed while the bands have focus.
  final int? focused;
  final Color ink, muted, fill, track, ground;

  _BandsPainter({
    required this.gains,
    required this.figure,
    required this.bands,
    required this.zones,
    required this.active,
    required this.focused,
    required this.ink,
    required this.muted,
    required this.fill,
    required this.track,
    required this.ground,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const pad = _EqBandsState._pad;
    final h = size.height - _EqBandsState._labels;
    final w = size.width;
    double x(int i) => pad + i * (w - 2 * pad) / (gains.length - 1);
    double y(double g) => h / 2 - g / EqBands.maxGain * (h / 2 - pad);

    void bar(double x, double from, double to, Color color) => canvas.drawLine(
      Offset(x, from),
      Offset(x, to),
      Paint()
        ..color = color
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    for (var i = 0; i < gains.length; i++) {
      final c = Offset(x(i), y(gains[i]));
      final r = i == active ? 11.0 : 9.0;
      bar(c.dx, y(EqBands.maxGain), y(-EqBands.maxGain), track);
      bar(c.dx, y(0), c.dy, fill);
      // Clear of its track on both sides.
      canvas
        ..drawCircle(c, r + 2, Paint()..color = ground)
        ..drawCircle(c, r, Paint()..color = fill);
      if (i == focused) {
        canvas.drawCircle(
          c,
          r + FlumaelTokens.focusRingGap + FlumaelTokens.focusRingWidth / 2,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = FlumaelTokens.focusRingWidth,
        );
      }
      _text(
        canvas,
        i == active ? figure(gains[i]) : bands[i],
        Offset(c.dx, h + 5),
        i == active
            ? FlumaelTokens.labelM(color: ink)
            : FlumaelTokens.micro(color: muted),
      );
    }

    final edges = [0, for (final i in _zoneEnds) i + 1, gains.length];
    for (var i = 0; i < zones.length; i++) {
      _text(
        canvas,
        zones[i],
        Offset((x(edges[i]) + x(edges[i + 1] - 1)) / 2, h + 26),
        FlumaelTokens.caption(color: muted),
      );
    }
  }

  void _text(Canvas canvas, String s, Offset topCenter, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, topCenter - Offset(tp.width / 2, 0));
  }

  @override
  bool shouldRepaint(_BandsPainter old) =>
      old.gains != gains ||
      old.active != active ||
      old.focused != focused ||
      old.ink != ink ||
      old.muted != muted ||
      old.fill != fill ||
      old.track != track ||
      old.ground != ground;
}
