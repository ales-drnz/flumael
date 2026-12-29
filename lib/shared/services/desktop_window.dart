import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

/// Where the desktop window was left: read when the app starts, written as
/// the window is moved and resized.
///
/// The size is the *content's*, without the title bar. On Linux a window that
/// is not on screen yet has no title bar to measure, so a size saved with it
/// and set before the window shows would grow by its height at every launch.
class WindowPlacementStore {
  WindowPlacementStore(this._prefs, {this.delay = _defaultDelay, this.screen});

  static const Size defaultSize = Size(1280, 800);
  static const Size minimumSize = Size(350, 700);

  /// The height a screen keeps for the window's title bar and its own bars.
  static const double _bars = 96;

  /// The size a window opens at the first time: the default one, or what
  /// [screen] has room for. Null: the screen is not known.
  static Size firstSize(Size? screen) => screen == null || screen.isEmpty
      ? defaultSize
      : Size(
          defaultSize.width.clamp(
            minimumSize.width,
            math.max(minimumSize.width, screen.width),
          ),
          defaultSize.height.clamp(
            minimumSize.height,
            math.max(minimumSize.height, screen.height - _bars),
          ),
        );

  /// A drag reports every step, and each write rewrites the whole
  /// preferences file.
  static const Duration _defaultDelay = Duration(milliseconds: 400);

  static const _width = 'window_width';
  static const _height = 'window_height';
  static const _x = 'window_x';
  static const _y = 'window_y';

  final SharedPreferences _prefs;
  final Duration delay;

  /// How large the screen is, for a window that has no size of its own yet.
  final Size? screen;
  Timer? _timer;

  Size get size {
    final width = _prefs.getDouble(_width);
    final height = _prefs.getDouble(_height);
    return width == null || height == null
        ? firstSize(screen)
        : Size(width, height);
  }

  /// Null until the window has been moved once: it opens in the middle.
  Offset? get position {
    final x = _prefs.getDouble(_x);
    final y = _prefs.getDouble(_y);
    return x == null || y == null ? null : Offset(x, y);
  }

  /// Saves what [read] answers once the window has been still for [delay].
  /// [read] answers null for a window that is maximized, full screen or
  /// minimized: that is not the place to put it back to.
  void windowChanged(({Offset position, Size size})? Function() read) {
    _timer?.cancel();
    _timer = Timer(delay, () {
      final now = read();
      if (now == null || now.size.isEmpty) return;
      unawaited(_save(now.position, now.size));
    });
  }

  Future<void> _save(Offset position, Size size) async {
    await _prefs.setDouble(_width, size.width);
    await _prefs.setDouble(_height, size.height);
    await _prefs.setDouble(_x, position.dx);
    await _prefs.setDouble(_y, position.dy);
  }
}

/// Puts the desktop window where it was left, shows it, and keeps its place.
/// The runners create it hidden, so it never shows at another size first.
void openDesktopWindow(SharedPreferences prefs) {
  final window = WindowManager.instance.getCurrent();
  if (window == null) return;
  final display = PlatformDispatcher.instance.displays.firstOrNull;
  final store = WindowPlacementStore(
    prefs,
    screen: display == null ? null : display.size / display.devicePixelRatio,
  );

  window.minimumSize = WindowPlacementStore.minimumSize.toNative();
  window.contentSize = store.size.toNative();
  final position = store.position;
  if (position == null) {
    window.center();
  } else {
    window.position = position.toNative();
  }
  window
    ..show()
    ..focus();

  window.addListener((event) {
    if (event is! WindowResizedEvent && event is! WindowMovedEvent) return;
    store.windowChanged(() {
      if (window.isMaximized || window.isFullScreen || window.isMinimized) {
        return null;
      }
      return (
        position: window.position.toOffset(),
        size: window.contentSize.toSize(),
      );
    });
  });
}
