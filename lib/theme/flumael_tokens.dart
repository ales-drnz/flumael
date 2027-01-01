import 'dart:math' as math;

import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/theme/field_color.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_color_utilities/material_color_utilities.dart'
    show Hct;
import 'package:material_ui/material_ui.dart';

export 'package:flumael/theme/title_text.dart';

part 'album_tones.dart';

/// The design system: Material 3 Expressive in greys, with **colour near the
/// covers**.
///
/// The frame is monochrome: panes on a grey ground, lists as filled
/// segments, one black (or white) main action. What belongs to one cover —
/// the playing track's row, an album's buttons, a friend's card — takes that
/// cover's scheme ([FlumaelTokens.cover]), and the player is a field in the
/// cover's own colour, or in a deep tone of it in the dark theme
/// ([FlumaelTokens.field]).
///
/// Every widget reads its colours through [FlumaelTokens.of], which answers
/// the set of the surface it stands on ([TokenScope]): one button serves the
/// page, a cover's card and the player.
@immutable
class FlumaelTokens {
  final Brightness brightness;

  // ── The Material roles ────────────────────────────────────────────────

  final Color primary, onPrimary, primaryContainer, onPrimaryContainer;
  final Color secondary, onSecondary, secondaryContainer, onSecondaryContainer;
  final Color tertiary, onTertiary, tertiaryContainer, onTertiaryContainer;
  final Color error, onError, errorContainer, onErrorContainer;

  /// A phone's page.
  final Color surface;

  /// From the quietest fill to the strongest: a menu is low, the window's
  /// ground and a list's segments plain, a segment under the pointer high, a
  /// field highest.
  final Color surfaceContainerLowest, surfaceContainerLow, surfaceContainer;
  final Color surfaceContainerHigh, surfaceContainerHighest;

  final Color onSurface, onSurfaceVariant, outline, outlineVariant;

  /// A message over the page.
  final Color inverseSurface, onInverseSurface;

  // ── What the app adds ─────────────────────────────────────────────────

  /// The surface everything here stands on: a pane, a cover's card, the
  /// player's field.
  final Color ground;

  /// Secondary text, at least 4.5:1 on [ground] and on a list's row there
  /// ([surfaceContainer]).
  final Color inkMuted;

  /// Large text that is not the chosen one (the lyrics not being sung): at
  /// least 3:1 on [ground].
  final Color inkQuiet;

  /// Content of a disabled control.
  final Color inkDisabled;

  /// Menus and popovers, over the page.
  final Color raised;

  /// Reachable, or done.
  final Color positive;

  FlumaelTokens._({
    required this.brightness,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.tertiary,
    required this.onTertiary,
    required this.tertiaryContainer,
    required this.onTertiaryContainer,
    required this.error,
    required this.onError,
    required this.errorContainer,
    required this.onErrorContainer,
    required this.surface,
    required this.surfaceContainerLowest,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineVariant,
    required this.inverseSurface,
    required this.onInverseSurface,
    required this.ground,
    required this.inkMuted,
    required this.inkQuiet,
    required this.inkDisabled,
    required this.raised,
    required this.positive,
  });

  /// Every colour of the set, for [==]: two sets worked out apart from the
  /// same colours are one, so nothing fades or rebuilds between them.
  List<Color> get _colors => [
    primary,
    onPrimary,
    primaryContainer,
    onPrimaryContainer,
    secondary,
    onSecondary,
    secondaryContainer,
    onSecondaryContainer,
    tertiary,
    onTertiary,
    tertiaryContainer,
    onTertiaryContainer,
    error,
    onError,
    errorContainer,
    onErrorContainer,
    surface,
    surfaceContainerLowest,
    surfaceContainerLow,
    surfaceContainer,
    surfaceContainerHigh,
    surfaceContainerHighest,
    onSurface,
    onSurfaceVariant,
    outline,
    outlineVariant,
    inverseSurface,
    onInverseSurface,
    ground,
    inkMuted,
    inkQuiet,
    inkDisabled,
    raised,
    positive,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FlumaelTokens &&
          other.brightness == brightness &&
          listEquals(other._colors, _colors);

  @override
  int get hashCode => Object.hash(brightness, Object.hashAll(_colors));

  // ── Aliases of the roles ──────────────────────────────────────────────

  /// Text and glyphs.
  Color get ink => onSurface;

  /// The hairline where one is still needed.
  Color get line => outlineVariant;

  /// A quiet fill, and a stronger one.
  Color get soft => surfaceContainerHigh;
  Color get softStrong => surfaceContainerHighest;

  Color get danger => error;

  /// The fill of a button that takes something away for good: one full red in
  /// both themes.
  static const Color dangerFill = Color(0xFFC4282B);
  static const Color onDangerFill = Color(0xFFFFFFFF);

  // ── The sets ──────────────────────────────────────────────────────────

  static const Color _seed = Color(0xFF24282D);

  static final FlumaelTokens light = _page(Brightness.light);
  static final FlumaelTokens dark = _page(Brightness.dark);

  static FlumaelTokens _page(Brightness b) => FlumaelTokens._fromScheme(
    ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: b,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
    ),
  );

  factory FlumaelTokens._fromScheme(ColorScheme c) {
    final light = c.brightness == Brightness.light;
    return FlumaelTokens._(
      brightness: c.brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primaryContainer,
      onPrimaryContainer: c.onPrimaryContainer,
      secondary: c.secondary,
      onSecondary: c.onSecondary,
      secondaryContainer: c.secondaryContainer,
      onSecondaryContainer: c.onSecondaryContainer,
      tertiary: c.tertiary,
      onTertiary: c.onTertiary,
      tertiaryContainer: c.tertiaryContainer,
      onTertiaryContainer: c.onTertiaryContainer,
      error: c.error,
      onError: c.onError,
      errorContainer: c.errorContainer,
      onErrorContainer: c.onErrorContainer,
      surface: c.surface,
      surfaceContainerLowest: c.surfaceContainerLowest,
      surfaceContainerLow: c.surfaceContainerLow,
      surfaceContainer: c.surfaceContainer,
      surfaceContainerHigh: c.surfaceContainerHigh,
      surfaceContainerHighest: c.surfaceContainerHighest,
      onSurface: c.onSurface,
      onSurfaceVariant: c.onSurfaceVariant,
      outline: c.outline,
      outlineVariant: c.outlineVariant,
      inverseSurface: c.inverseSurface,
      onInverseSurface: c.onInverseSurface,
      ground: light ? c.surfaceContainerLowest : c.surface,
      inkMuted: c.onSurfaceVariant,
      inkQuiet: c.outline,
      inkDisabled: c.onSurface.withValues(alpha: disabledAlpha),
      raised: light ? c.surfaceContainerLow : c.surfaceContainerHigh,
      positive: light ? const Color(0xFF1E7E46) : const Color(0xFF3DDC84),
    );
  }

  static final Map<(int, Brightness), FlumaelTokens> _covers = {};
  static const int _coversKept = 64;

  /// The page's own greys with [cover]'s accents: an album's buttons. What
  /// stands on the cover's container takes [onContainer].
  ///
  /// Computed once per colour and theme. Null, and a cover without a hue,
  /// give the page's own set.
  static FlumaelTokens cover(Color? cover, Brightness brightness) {
    final page = brightness == Brightness.dark ? dark : light;
    if (cover == null) return page;
    final key = (cover.toARGB32(), brightness);
    final known = _covers.remove(key);
    if (known != null) return _covers[key] = known;
    if (_covers.length >= _coversKept) _covers.remove(_covers.keys.first);
    return _covers[key] = page._accented(cover);
  }

  /// The chroma `ColorScheme.fromSeed` gives its main colours.
  static const double _schemeChroma = 36;

  FlumaelTokens _accented(Color cover) {
    // A grey has no hue to spread: the scheme would invent one.
    final grey = !hasHue(cover);
    final c = grey
        ? null
        : ColorScheme.fromSeed(seedColor: cover, brightness: brightness);
    // The scheme gives every hue the same chroma: a pale sky would come out a
    // vivid teal. A cover that has less keeps its own; the tones, and so the
    // contrast, stay.
    final vivid = math.min(
      1.0,
      Hct.fromInt(cover.toARGB32()).chroma * 1.15 / _schemeChroma,
    );
    Color? own(Color? color) {
      if (color == null || vivid == 1) return color;
      final hct = Hct.fromInt(color.toARGB32());
      return Color(Hct.from(hct.hue, hct.chroma * vivid, hct.tone).toInt());
    }

    // The page's own container is a near black in light: too loud for a row.
    final fill = own(c?.primaryContainer) ?? secondaryContainer;
    final onFill = own(c?.onPrimaryContainer) ?? onSecondaryContainer;
    return _with(
      primary: own(c?.primary),
      onPrimary: own(c?.onPrimary),
      primaryContainer: fill,
      onPrimaryContainer: onFill,
      secondary: own(c?.secondary),
      onSecondary: own(c?.onSecondary),
      secondaryContainer: fill,
      onSecondaryContainer: onFill,
      tertiary: own(c?.tertiary),
      onTertiary: own(c?.onTertiary),
      tertiaryContainer: own(c?.tertiaryContainer),
      onTertiaryContainer: own(c?.onTertiaryContainer),
    );
  }

  /// This set for what stands on its [primaryContainer]: the playing row, a
  /// friend's card.
  late final FlumaelTokens onContainer = _standingOn(
    primaryContainer,
    onPrimaryContainer,
    primary: primary,
    onPrimary: onPrimary,
  );

  /// This set for a page's header: the container's hue, deeper than the
  /// player beside it and lighter than the window round it.
  late final FlumaelTokens onHeader = () {
    final container = Hct.fromInt(primaryContainer.toARGB32());
    // Of a cover paler than the scheme's own chroma, as much less.
    final vivid = math.min(
      1.0,
      Hct.fromInt(primary.toARGB32()).chroma / _schemeChroma,
    );
    // A pale container has little chroma left, a grey one none.
    Color tone(double tone, double chroma) => Color(
      Hct.from(
        container.hue,
        math.min(chroma * vivid, container.chroma * 3),
        tone,
      ).toInt(),
    );
    return _standingOn(
      isDark ? tone(19, 30) : tone(82, 34),
      isDark ? tone(92, 16) : tone(12, 24),
      primary: primary,
      onPrimary: onPrimary,
    );
  }();

  /// The set of the player over a cover in [cover]: a field in that very
  /// colour on the light page; on the dark one, where it would glare, its
  /// deep container with the light accent on the main action.
  static FlumaelTokens field(Color cover, Brightness brightness) =>
      brightness == Brightness.dark
      ? FlumaelTokens.cover(cover, brightness).onContainer
      : FlumaelTokens.onField(fieldFor(cover));

  /// This set for a sheet standing on its [ground]: the phone's player's.
  late final FlumaelTokens onSheet = _standingOn(
    surfaceContainer,
    onSurface,
    primary: primary,
    onPrimary: onPrimary,
  );

  /// The set of a player field in [color] (already made readable by
  /// [fieldFor]): its ink as the main action, and shares of it as fills.
  factory FlumaelTokens.onField(Color color) {
    final ink = fieldInk(color);
    final page = ink == const Color(0xFFFFFFFF) ? dark : light;
    return page._standingOn(color, ink, primary: ink, onPrimary: color);
  }

  FlumaelTokens _standingOn(
    Color ground,
    Color ink, {
    required Color primary,
    required Color onPrimary,
  }) {
    Color mix(double alpha) =>
        Color.alphaBlend(ink.withValues(alpha: alpha), ground);
    final row = mix(0.08);
    final muted = mix(fieldInkAlpha(ground, 4.5, 0.85, ink: ink, row: row));
    final danger = readableOn(ground, error);
    return FlumaelTokens._(
      brightness: ground.computeLuminance() > 0.18
          ? Brightness.light
          : Brightness.dark,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: mix(0.24),
      onPrimaryContainer: ink,
      secondary: ink,
      onSecondary: ground,
      secondaryContainer: mix(0.14),
      onSecondaryContainer: ink,
      tertiary: ink,
      onTertiary: ground,
      tertiaryContainer: mix(0.24),
      onTertiaryContainer: ink,
      error: danger,
      onError: ground,
      errorContainer: mix(0.14),
      onErrorContainer: danger,
      surface: ground,
      surfaceContainerLowest: ground,
      surfaceContainerLow: mix(0.05),
      surfaceContainer: row,
      surfaceContainerHigh: mix(0.12),
      surfaceContainerHighest: mix(0.18),
      onSurface: ink,
      onSurfaceVariant: ink,
      outline: mix(0.6),
      outlineVariant: mix(0.2),
      inverseSurface: ink,
      onInverseSurface: ground,
      ground: ground,
      inkMuted: muted,
      inkQuiet: mix(fieldInkAlpha(ground, 3, 0.62, ink: ink)),
      inkDisabled: ink.withValues(alpha: disabledAlpha),
      raised: mix(0.12),
      positive: ink,
    );
  }

  /// This set on a phone, whose page is no pane: it stands on [surface].
  late final FlumaelTokens onPhone = _with(ground: surface);

  FlumaelTokens _with({
    Color? ground,
    Color? primary,
    Color? onPrimary,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? secondary,
    Color? onSecondary,
    Color? secondaryContainer,
    Color? onSecondaryContainer,
    Color? tertiary,
    Color? onTertiary,
    Color? tertiaryContainer,
    Color? onTertiaryContainer,
    Color? surface,
    Color? surfaceContainerLowest,
    Color? surfaceContainerLow,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? surfaceContainerHighest,
    Color? onSurface,
    Color? onSurfaceVariant,
    Color? outline,
    Color? outlineVariant,
    Color? inverseSurface,
    Color? onInverseSurface,
    Color? inkMuted,
    Color? inkQuiet,
    Color? inkDisabled,
    Color? raised,
    Color? error,
  }) => FlumaelTokens._(
    brightness: brightness,
    primary: primary ?? this.primary,
    onPrimary: onPrimary ?? this.onPrimary,
    primaryContainer: primaryContainer ?? this.primaryContainer,
    onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
    secondary: secondary ?? this.secondary,
    onSecondary: onSecondary ?? this.onSecondary,
    secondaryContainer: secondaryContainer ?? this.secondaryContainer,
    onSecondaryContainer: onSecondaryContainer ?? this.onSecondaryContainer,
    tertiary: tertiary ?? this.tertiary,
    onTertiary: onTertiary ?? this.onTertiary,
    tertiaryContainer: tertiaryContainer ?? this.tertiaryContainer,
    onTertiaryContainer: onTertiaryContainer ?? this.onTertiaryContainer,
    error: error ?? this.error,
    onError: onError,
    errorContainer: errorContainer,
    onErrorContainer: onErrorContainer,
    surface: surface ?? this.surface,
    surfaceContainerLowest:
        surfaceContainerLowest ?? this.surfaceContainerLowest,
    surfaceContainerLow: surfaceContainerLow ?? this.surfaceContainerLow,
    surfaceContainer: surfaceContainer ?? this.surfaceContainer,
    surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
    surfaceContainerHighest:
        surfaceContainerHighest ?? this.surfaceContainerHighest,
    onSurface: onSurface ?? this.onSurface,
    onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
    outline: outline ?? this.outline,
    outlineVariant: outlineVariant ?? this.outlineVariant,
    inverseSurface: inverseSurface ?? this.inverseSurface,
    onInverseSurface: onInverseSurface ?? this.onInverseSurface,
    ground: ground ?? this.ground,
    inkMuted: inkMuted ?? this.inkMuted,
    inkQuiet: inkQuiet ?? this.inkQuiet,
    inkDisabled: inkDisabled ?? this.inkDisabled,
    raised: raised ?? this.raised,
    positive: positive,
  );

  static const int _inkSteps = 4;

  /// One set on its way to another, colour by colour: no scheme is computed
  /// for a step. The inks go there in [_inkSteps] only: a text in another
  /// colour is painted and described to a screen reader anew, which costs more
  /// than all the fills, and from one ink to another there is little to see.
  static FlumaelTokens lerp(FlumaelTokens a, FlumaelTokens b, double v) {
    if (v <= 0 || identical(a, b)) return v <= 0 ? a : b;
    if (v >= 1) return b;
    Color c(Color x, Color y) => Color.lerp(x, y, v)!;
    final inkAt = (v * _inkSteps).round() / _inkSteps;
    Color ink(Color x, Color y) => Color.lerp(x, y, inkAt)!;
    return FlumaelTokens._(
      brightness: b.brightness,
      primary: c(a.primary, b.primary),
      onPrimary: c(a.onPrimary, b.onPrimary),
      primaryContainer: c(a.primaryContainer, b.primaryContainer),
      onPrimaryContainer: ink(a.onPrimaryContainer, b.onPrimaryContainer),
      secondary: c(a.secondary, b.secondary),
      onSecondary: ink(a.onSecondary, b.onSecondary),
      secondaryContainer: c(a.secondaryContainer, b.secondaryContainer),
      onSecondaryContainer: ink(a.onSecondaryContainer, b.onSecondaryContainer),
      tertiary: c(a.tertiary, b.tertiary),
      onTertiary: ink(a.onTertiary, b.onTertiary),
      tertiaryContainer: c(a.tertiaryContainer, b.tertiaryContainer),
      onTertiaryContainer: ink(a.onTertiaryContainer, b.onTertiaryContainer),
      error: c(a.error, b.error),
      onError: ink(a.onError, b.onError),
      errorContainer: c(a.errorContainer, b.errorContainer),
      onErrorContainer: ink(a.onErrorContainer, b.onErrorContainer),
      surface: c(a.surface, b.surface),
      surfaceContainerLowest: c(
        a.surfaceContainerLowest,
        b.surfaceContainerLowest,
      ),
      surfaceContainerLow: c(a.surfaceContainerLow, b.surfaceContainerLow),
      surfaceContainer: c(a.surfaceContainer, b.surfaceContainer),
      surfaceContainerHigh: c(a.surfaceContainerHigh, b.surfaceContainerHigh),
      surfaceContainerHighest: c(
        a.surfaceContainerHighest,
        b.surfaceContainerHighest,
      ),
      onSurface: ink(a.onSurface, b.onSurface),
      onSurfaceVariant: ink(a.onSurfaceVariant, b.onSurfaceVariant),
      outline: c(a.outline, b.outline),
      outlineVariant: c(a.outlineVariant, b.outlineVariant),
      inverseSurface: c(a.inverseSurface, b.inverseSurface),
      onInverseSurface: ink(a.onInverseSurface, b.onInverseSurface),
      ground: c(a.ground, b.ground),
      inkMuted: ink(a.inkMuted, b.inkMuted),
      inkQuiet: ink(a.inkQuiet, b.inkQuiet),
      inkDisabled: ink(a.inkDisabled, b.inkDisabled),
      raised: c(a.raised, b.raised),
      positive: c(a.positive, b.positive),
    );
  }

  factory FlumaelTokens.of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TokenScope>()?.tokens ??
      FlumaelTokens.page(context);

  /// [FlumaelTokens.of] for one moment, a drag's start: [context] is not
  /// rebuilt when the surface changes colour.
  factory FlumaelTokens.read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TokenScope>()?.tokens ??
      FlumaelTokens.page(context);

  /// The page's own set, whatever surface [context] stands on: a menu or a
  /// sheet opened from the player.
  factory FlumaelTokens.page(BuildContext context) =>
      PageTint.maybeOf(context)?.page ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  /// The set of what stands on the window's own ground, round the panes: the
  /// page's, or a stronger dose of the album's colour ([AlbumTones]).
  static FlumaelTokens frame(BuildContext context) =>
      PageTint.maybeOf(context)?.frame ?? FlumaelTokens.page(context);

  /// [cover]'s accents on this page, whatever colour this page has.
  FlumaelTokens accentedBy(Color? cover) {
    if (cover == null) return this;
    final set = FlumaelTokens.cover(cover, brightness);
    if (identical(this, light) || identical(this, dark)) return set;
    return _with(
      primary: set.primary,
      onPrimary: set.onPrimary,
      primaryContainer: set.primaryContainer,
      onPrimaryContainer: set.onPrimaryContainer,
      secondary: set.secondary,
      onSecondary: set.onSecondary,
      secondaryContainer: set.secondaryContainer,
      onSecondaryContainer: set.onSecondaryContainer,
      tertiary: set.tertiary,
      onTertiary: set.onTertiary,
      tertiaryContainer: set.tertiaryContainer,
      onTertiaryContainer: set.onTertiaryContainer,
    );
  }

  bool get isDark => brightness == Brightness.dark;

  /// Painted over a control under the pointer, and while held, in the
  /// content's colour.
  static const double hoverAlpha = 0.08;
  static const double pressAlpha = 0.10;
  static const double disabledAlpha = 0.38;

  /// The veil under a sheet.
  /// A QR code, the same in both themes: a camera wants it dark on light.
  static const Color qrLight = Color(0xFFFFFFFF);
  static const Color qrDark = Color(0xFF111111);

  static const Color scrim = Color.from(alpha: 0.32, red: 0, green: 0, blue: 0);

  /// Laid over a cover that something is drawn on, and the colour of what is
  /// drawn: they read over any picture, in both themes.
  static const Color coverVeil = Color.from(
    alpha: 0.45,
    red: 0,
    green: 0,
    blue: 0,
  );
  static const Color onCoverVeil = Color(0xFFFFFFFF);

  /// The veil beside a round picture, on the page itself, where the other would
  /// be a hole.
  static const Color pageVeil = Color.from(
    alpha: 0.7,
    red: 0,
    green: 0,
    blue: 0,
  );

  /// The fill of a disabled control.
  Color get disabledFill => onSurface.withValues(alpha: 0.10);

  static const double focusRingWidth = 3;
  static const double focusRingGap = 2;

  /// Elevation level 2: menus, the only thing that floats over what it does
  /// not belong to. A phone's dock is flat: the page fades out behind it.
  static const List<BoxShadow> floating = [
    BoxShadow(color: Color(0x4D000000), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(
      color: Color(0x26000000),
      offset: Offset(0, 2),
      blurRadius: 6,
      spreadRadius: 2,
    ),
  ];

  // ── Sizes ─────────────────────────────────────────────────────────────

  static const double controlS = 32;
  static const double controlM = 40;
  static const double controlL = 48;
  static const double controlXL = 56;

  /// Aliases of [FlumaelShape]'s corners. A cover's own are
  /// `artworkBorderRadius`.
  static const double radiusThumb = FlumaelShape.s;
  static const double radiusControl = FlumaelShape.l;
  static const double radiusMenu = FlumaelShape.l;
  static const double menuInset = 4;
  static const double radiusMenuItem = FlumaelShape.xs;
  static const double radiusSheet = FlumaelShape.sheet;

  /// How far something with no fill of its own to tighten shrinks while
  /// held.
  static const double pressMedium = 0.97;
  static const double pressLarge = 0.985;

  // ── Spacing ───────────────────────────────────────────────────────────

  /// The page's side inset: 20 on a phone, 24 from [kWideBreakpoint].
  static double gutter(BuildContext context) =>
      context.isWide ? 24 : gutterNarrow;
  static const double gutterNarrow = 20;

  /// Between the sections of a page.
  static const double sectionGap = 36;

  /// Between the groups of a denser page, and from a page's top to it.
  static const double sectionGapDense = 28;

  /// A section's title and its content.
  static const double titleGap = 16;
  static const double subtitleGap = 6;

  /// Inside a box ([soft]) and inside a sheet.
  static const double boxPad = 16;
  static const double sheetPad = 24;

  /// Between covers in a row or a grid.
  static const double itemGap = 16;

  /// Between controls side by side; a cover and its titles.
  static const double controlGap = 12;
  static const double inlineGap = 8;
  static const double glyphGap = 6;

  /// How far a row's hover fill hangs outside its text on both sides: more
  /// than any control at the row's end does (`OnEdge`), and less than a
  /// phone's gutter.
  static const double rowInset = 16;
  static const double rowMin = 56;

  /// Between the segments of a list, and the buttons of a group.
  static const double segmentGap = 2;

  /// Between the panes of a window, and around them.
  static const double paneGap = 8;

  // ── Type ──────────────────────────────────────────────────────────────

  /// The app's font: Google Sans Flex with round ends, in static cuts so that
  /// [FontWeight] alone selects a real weight. [fontDisplay] is the cut for
  /// large sizes, in the two weights titles have.
  static const String font = 'GoogleSansFlex';
  static const String fontDisplay = 'GoogleSansFlexDisplay';
  static const double _displayFrom = 28;

  /// The systems' emoji in colour, asked before any other font for what ours
  /// lacks: Linux gives a heart typed as an emoji a plain glyph otherwise.
  static const List<String> emojiFonts = [
    'Noto Color Emoji',
    'Apple Color Emoji',
    'Segoe UI Emoji',
  ];

  /// The app's text at [size].
  static TextStyle text(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w400,
    double? height,
  }) => TextStyle(
    fontFamily: size >= _displayFrom && weight.value >= 600
        ? fontDisplay
        : font,
    fontFamilyFallback: emojiFonts,
    fontSize: size,
    height: height,
    color: color,
    fontWeight: weight,
    letterSpacing: size * _tracking(size),
  );

  static double _tracking(double size) => switch (size) {
    >= 40 => -0.02,
    >= _displayFrom => -0.01,
    _ => 0,
  };

  static TextStyle labelL({Color? color}) =>
      text(16, color: color, weight: FontWeight.w600, height: 24 / 16);
  static TextStyle labelM({Color? color}) =>
      text(14, color: color, weight: FontWeight.w600, height: 20 / 14);

  /// A row's title, and a card's.
  static TextStyle titleL({Color? color}) =>
      text(18, color: color, weight: FontWeight.w600, height: 24 / 18);
  static TextStyle titleM({Color? color}) =>
      text(16, color: color, weight: FontWeight.w600, height: 24 / 16);
  static TextStyle titleS({Color? color}) =>
      text(14, color: color, weight: FontWeight.w600, height: 20 / 14);

  static TextStyle bodyL({Color? color}) =>
      text(16, color: color, height: 24 / 16);
  static TextStyle body({Color? color}) =>
      text(14, color: color, height: 20 / 14);
  static TextStyle meta({Color? color, double? height}) =>
      text(14, color: color, height: height ?? 20 / 14);
  static TextStyle caption({Color? color}) =>
      text(12, color: color, weight: FontWeight.w500, height: 16 / 12);
  static TextStyle micro({Color? color}) =>
      text(11, color: color, weight: FontWeight.w600, height: 16 / 11);

  /// Durations, counts, times: figures of one width, so a running number
  /// moves nothing.
  static TextStyle figures({Color? color, double size = 14}) => text(
    size,
    color: color,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// Machine text shown as it is: a file path, a licence.
  static TextStyle mono({Color? color, double? height}) => TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    height: height,
    color: color,
  );
}

/// The app in the album's colour: the set of the page and the one of the
/// window round it. Above the navigator, so menus and sheets have it too.
///
/// [target] is where a change of album is going: what nobody sees goes there
/// at once ([PageTint.settled]).
class PageTint extends InheritedWidget {
  final FlumaelTokens page;
  final FlumaelTokens frame;
  final (FlumaelTokens, FlumaelTokens) target;

  const PageTint({
    super.key,
    required this.page,
    required this.frame,
    required this.target,
    required super.child,
  });

  static PageTint? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageTint>();

  @override
  bool updateShouldNotify(PageTint old) =>
      old.page != page || old.frame != frame;
}

/// While it is not [active], what is under it skips the steps of a change of
/// colour and has the last one only.
class TintSettled extends StatelessWidget {
  final bool active;
  final Widget child;

  const TintSettled({super.key, required this.active, required this.child});

  @override
  Widget build(BuildContext context) {
    final tint = PageTint.maybeOf(context);
    final page = tint?.page ?? FlumaelTokens.page(context);
    final frame = tint?.frame ?? page;
    final target = tint?.target ?? (page, frame);
    return PageTint(
      page: active ? page : target.$1,
      frame: active ? frame : target.$2,
      target: target,
      child: child,
    );
  }
}

/// Everything under it stands on a surface with its own colours:
/// [FlumaelTokens.of] answers [tokens]. A cover's surface comes from
/// `CoverScope`.
class TokenScope extends InheritedWidget {
  final FlumaelTokens tokens;

  const TokenScope({super.key, required this.tokens, required super.child});

  @override
  bool updateShouldNotify(TokenScope old) => old.tokens != tokens;
}
