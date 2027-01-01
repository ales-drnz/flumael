import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// What Material still draws — a tooltip, a snackbar, a progress bar —
/// agreeing with [FlumaelTokens]. The app's own widgets read the tokens.
class AppTheme {
  static final ThemeData light = _build(FlumaelTokens.light);
  static final ThemeData dark = _build(FlumaelTokens.dark);

  static ThemeData _build(FlumaelTokens t) => ThemeData(
    brightness: t.brightness,
    fontFamily: FlumaelTokens.font,
    colorScheme: ColorScheme(
      brightness: t.brightness,
      primary: t.primary,
      onPrimary: t.onPrimary,
      primaryContainer: t.primaryContainer,
      onPrimaryContainer: t.onPrimaryContainer,
      secondary: t.secondary,
      onSecondary: t.onSecondary,
      secondaryContainer: t.secondaryContainer,
      onSecondaryContainer: t.onSecondaryContainer,
      tertiary: t.tertiary,
      onTertiary: t.onTertiary,
      tertiaryContainer: t.tertiaryContainer,
      onTertiaryContainer: t.onTertiaryContainer,
      error: t.error,
      onError: t.onError,
      errorContainer: t.errorContainer,
      onErrorContainer: t.onErrorContainer,
      surface: t.ground,
      onSurface: t.onSurface,
      onSurfaceVariant: t.onSurfaceVariant,
      surfaceContainerLowest: t.surfaceContainerLowest,
      surfaceContainerLow: t.surfaceContainerLow,
      surfaceContainer: t.surfaceContainer,
      surfaceContainerHigh: t.surfaceContainerHigh,
      surfaceContainerHighest: t.surfaceContainerHighest,
      outline: t.outline,
      outlineVariant: t.outlineVariant,
      inverseSurface: t.inverseSurface,
      onInverseSurface: t.onInverseSurface,
    ),
    scaffoldBackgroundColor: t.ground,
    // As far from the ends as the panes' and the sheets' corners go: it is
    // never cut by one.
    scrollbarTheme: const ScrollbarThemeData(mainAxisMargin: FlumaelShape.pane),
    dividerTheme: DividerThemeData(color: t.line, thickness: 1, space: 1),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const FlumaelPageTransitionsBuilder(),
      },
    ),
    // No ripple: a control answers with its own fill (Pressable).
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    hoverColor: t.ink.withValues(alpha: FlumaelTokens.hoverAlpha),
    highlightColor: t.ink.withValues(alpha: FlumaelTokens.pressAlpha),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: t.ink,
      selectionColor: t.softStrong,
      selectionHandleColor: t.ink,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: t.inverseSurface,
        borderRadius: BorderRadius.circular(FlumaelShape.s),
      ),
      textStyle: FlumaelTokens.caption(color: t.onInverseSurface),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      margin: const EdgeInsets.all(8),
      waitDuration: const Duration(milliseconds: 500),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: t.inverseSurface,
      contentTextStyle: FlumaelTokens.body(color: t.onInverseSurface),
      actionTextColor: t.onInverseSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FlumaelShape.l),
      ),
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: t.primary,
      linearTrackColor: t.secondaryContainer,
      circularTrackColor: Colors.transparent,
      // Round ends, a gap before what is left, a dot at a bar's end. A ring
      // is as large as its box.
      // ignore: deprecated_member_use
      year2023: false,
      circularTrackPadding: EdgeInsets.zero,
    ),
  );
}
