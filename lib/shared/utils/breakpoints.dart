import 'package:flutter/widgets.dart';

/// The room from which a page is laid out wide: its large gutter, pictures
/// beside titles, lists in two columns.
///
/// It is about the room a page has, not the window: in a desktop window the
/// sidebar and the player take theirs first, and the shell hands a page its
/// own size as the `MediaQuery`'s.
const double kWideBreakpoint = 600;

/// The window width under which the app is a phone's: sheets come from the
/// bottom, a menu is one of them.
const double kPhoneWindow = 600;

extension IsWide on BuildContext {
  bool get isWide => MediaQuery.sizeOf(this).width >= kWideBreakpoint;

  /// Whether the whole window is a phone's, whatever room this page has in
  /// it: read above the shell, which narrows it.
  bool get isPhoneWindow {
    final root = Navigator.maybeOf(this, rootNavigator: true)?.context ?? this;
    return MediaQuery.sizeOf(root).width < kPhoneWindow;
  }
}
