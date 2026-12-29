import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/widgets.dart';

/// What a filled part stands on, so that it is always seen: a list's
/// segment on a page or on a sheet, a button group on a page or in a
/// segment. Without one it is the page.
class FillLevel extends InheritedWidget {
  final FillSurface surface;

  const FillLevel({super.key, required this.surface, required super.child});

  static FillSurface of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FillLevel>()?.surface ??
      FillSurface.page;

  /// The fill of a list's segment here.
  static Color segment(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return of(context) != FillSurface.sheet
        ? t.surfaceContainer
        : t.isDark
        ? t.surfaceContainerHigh
        : t.surfaceContainerLowest;
  }

  /// The fill of a control that is off here.
  static Color control(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return switch (of(context)) {
      FillSurface.page => t.surfaceContainer,
      FillSurface.sheet => t.surfaceContainerHigh,
      FillSurface.segment => t.surfaceContainerHighest,
    };
  }

  @override
  bool updateShouldNotify(FillLevel old) => old.surface != surface;
}

enum FillSurface { page, sheet, segment }
