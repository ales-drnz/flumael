part of 'flumael_tokens.dart';

/// The app's greys in the colour of an album, each surface by its distance
/// from the player: the window round the panes takes a clear wash of it, the
/// page a trace.
///
/// Tones and chroma are HCT. A cover without a hue gives the greys
/// themselves, and one with a little fades in from them.
abstract final class AlbumTones {
  static const _light = <_Tone, (double tone, double chroma)>{
    _Tone.frame: (90, 14),
    _Tone.frameHigh: (86, 16),
    _Tone.frameHighest: (82, 17),
    _Tone.frameChosen: (80, 24),
    _Tone.ground: (98.5, 4),
    _Tone.surface: (97, 7),
    _Tone.lowest: (100, 0),
    _Tone.low: (96, 7),
    _Tone.container: (93.5, 8),
    _Tone.high: (91, 10),
    _Tone.highest: (88, 12),
    _Tone.chosen: (86, 20),
    _Tone.onChosen: (12, 16),
    _Tone.ink: (10, 6),
    _Tone.muted: (30, 10),
    _Tone.quiet: (48, 10),
    _Tone.line: (82, 10),
    _Tone.primary: (18, 26),
    _Tone.onPrimary: (98, 4),
    _Tone.inverse: (20, 8),
    _Tone.onInverse: (95, 4),
  };

  static const _dark = <_Tone, (double tone, double chroma)>{
    _Tone.frame: (14, 16),
    _Tone.frameHigh: (20, 17),
    _Tone.frameHighest: (25, 18),
    _Tone.frameChosen: (27, 24),
    _Tone.ground: (6, 5),
    _Tone.surface: (7, 7),
    _Tone.lowest: (4, 4),
    _Tone.low: (10, 6),
    _Tone.container: (12, 8),
    _Tone.high: (17, 10),
    _Tone.highest: (22, 11),
    _Tone.chosen: (25, 18),
    _Tone.onChosen: (92, 10),
    _Tone.ink: (91, 4),
    _Tone.muted: (80, 8),
    _Tone.quiet: (60, 9),
    _Tone.line: (28, 10),
    _Tone.primary: (92, 14),
    _Tone.onPrimary: (12, 14),
    _Tone.inverse: (90, 5),
    _Tone.onInverse: (20, 8),
  };

  /// How much of its chroma a hue keeps, by hue: a light red turns to candy
  /// before a light green does, a dark yellow to mud.
  static const _lightHues = [
    (0.0, 0.7),
    (30.0, 0.7),
    (60.0, 0.8),
    (100.0, 1.0),
    (200.0, 1.0),
    (260.0, 0.95),
    (290.0, 0.85),
    (330.0, 0.8),
    (360.0, 0.7),
  ];
  static const _darkHues = [
    (0.0, 0.85),
    (30.0, 0.8),
    (60.0, 0.75),
    (100.0, 0.65),
    (125.0, 0.7),
    (150.0, 0.9),
    (200.0, 1.0),
    (290.0, 1.0),
    (330.0, 0.9),
    (360.0, 0.85),
  ];

  /// A dark yellow is olive: it goes towards amber, by these degrees.
  static const _darkTurn = [
    (0.0, 0.0),
    (80.0, 0.0),
    (100.0, -16.0),
    (112.0, -10.0),
    (125.0, 0.0),
    (360.0, 0.0),
  ];

  static final Map<(int, Brightness), (FlumaelTokens, FlumaelTokens)> _known =
      {};
  static const int _kept = 16;

  /// The page's set and the window's, for [cover]; the greys without one.
  static (FlumaelTokens page, FlumaelTokens frame) of(
    Color? cover,
    Brightness brightness,
  ) {
    final grey = brightness == Brightness.dark
        ? FlumaelTokens.dark
        : FlumaelTokens.light;
    if (cover == null) return (grey, grey);
    final key = (cover.toARGB32(), brightness);
    final known = _known.remove(key);
    if (known != null) return _known[key] = known;
    if (_known.length >= _kept) _known.remove(_known.keys.first);
    return _known[key] = _mix(cover, grey);
  }

  static (FlumaelTokens, FlumaelTokens) _mix(Color cover, FlumaelTokens grey) {
    final dark = grey.isDark;
    final seed = Hct.fromInt(cover.toARGB32());
    final strength = _ramp(4, 14, seed.chroma);
    if (strength == 0) return (grey, grey);
    final hue = seed.hue + (dark ? _at(_darkTurn, seed.hue) : 0);
    final share = _at(dark ? _darkHues : _lightHues, seed.hue) * strength;
    // Under a pale player the window is paler still.
    final lift = dark
        ? 0.0
        : 4 * _ramp(76, 88, Hct.fromInt(fieldFor(cover).toARGB32()).tone);
    final tones = dark ? _dark : _light;
    Color c(_Tone role, Color today) {
      final (tone, chroma) = tones[role]!;
      final from = Hct.fromInt(today.toARGB32()).tone;
      final to = role.framed ? tone + lift : tone;
      return Color(
        Hct.from(
          hue % 360,
          math.min(chroma, seed.chroma * 0.5) * share,
          from + (to - from) * strength,
        ).toInt(),
      );
    }

    final low = c(_Tone.low, grey.surfaceContainerLow);
    final container = c(_Tone.container, grey.surfaceContainer);
    final high = c(_Tone.high, grey.surfaceContainerHigh);
    final ink = c(_Tone.ink, grey.onSurface);
    final muted = c(_Tone.muted, grey.onSurfaceVariant);
    final quiet = c(_Tone.quiet, grey.outline);
    final onChosen = c(_Tone.onChosen, grey.onSecondaryContainer);
    final page = grey._with(
      ground: c(_Tone.ground, grey.ground),
      surface: c(_Tone.surface, grey.surface),
      surfaceContainerLowest: c(_Tone.lowest, grey.surfaceContainerLowest),
      surfaceContainerLow: low,
      surfaceContainer: container,
      surfaceContainerHigh: high,
      surfaceContainerHighest: c(_Tone.highest, grey.surfaceContainerHighest),
      secondaryContainer: c(_Tone.chosen, grey.secondaryContainer),
      onSecondaryContainer: onChosen,
      primary: c(_Tone.primary, grey.primary),
      onPrimary: c(_Tone.onPrimary, grey.onPrimary),
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: quiet,
      outlineVariant: c(_Tone.line, grey.outlineVariant),
      inverseSurface: c(_Tone.inverse, grey.inverseSurface),
      onInverseSurface: c(_Tone.onInverse, grey.onInverseSurface),
      inkMuted: muted,
      inkQuiet: quiet,
      inkDisabled: ink.withValues(alpha: FlumaelTokens.disabledAlpha),
      raised: dark ? high : low,
      error: readableOn(high, grey.error),
    );
    final wall = c(_Tone.frame, grey.surfaceContainer);
    final wallHigh = c(_Tone.frameHigh, grey.surfaceContainerHigh);
    return (
      page,
      page._with(
        ground: wall,
        surface: wall,
        surfaceContainer: wall,
        surfaceContainerHigh: wallHigh,
        surfaceContainerHighest: c(
          _Tone.frameHighest,
          grey.surfaceContainerHighest,
        ),
        secondaryContainer: c(_Tone.frameChosen, grey.secondaryContainer),
        error: readableOn(wallHigh, grey.error),
      ),
    );
  }

  /// 0 up to [from], 1 from [to], and smooth between them.
  static double _ramp(double from, double to, double x) {
    final v = ((x - from) / (to - from)).clamp(0.0, 1.0);
    return v * v * (3 - 2 * v);
  }

  static double _at(List<(double, double)> knots, double hue) {
    for (var i = 1; i < knots.length; i++) {
      final (h, v) = knots[i];
      if (hue > h) continue;
      final (h0, v0) = knots[i - 1];
      return v0 + (v - v0) * (hue - h0) / (h - h0);
    }
    return knots.last.$2;
  }
}

enum _Tone {
  frame,
  frameHigh,
  frameHighest,
  frameChosen,
  ground,
  surface,
  lowest,
  low,
  container,
  high,
  highest,
  chosen,
  onChosen,
  ink,
  muted,
  quiet,
  line,
  primary,
  onPrimary,
  inverse,
  onInverse;

  bool get framed => index <= frameChosen.index;
}
