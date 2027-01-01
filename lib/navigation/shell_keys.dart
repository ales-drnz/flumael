import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kBackMouseButton;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// What "back" means while the shell has something open over the pages.
///
/// The player and the search layer sit *above* the branch navigators, so a
/// back gesture that a page route detects on its own would take away the
/// page underneath them instead of closing them. Every page-level back
/// gesture (the edge swipe, Android's predictive back) checks [isBlocked]
/// first and declines while it is true; the system back then falls through
/// to the shell, which closes what is open.
class ShellBackScope extends InheritedWidget {
  final ValueListenable<bool> blocked;

  const ShellBackScope({
    super.key,
    required this.blocked,
    required super.child,
  });

  /// Read between frames (in a gesture handler), never in build: it takes
  /// no dependency.
  static bool isBlocked(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellBackScope>()?.blocked.value ??
      false;

  @override
  bool updateShouldNotify(ShellBackScope oldWidget) =>
      blocked != oldWidget.blocked;
}

/// The keys that mean "go back": Esc everywhere, Alt+← on Linux and
/// Windows, ⌘[ and ⌘← on macOS.
bool isBackKey(KeyEvent event, {TargetPlatform? platform}) {
  if (event is! KeyDownEvent) return false;
  final key = event.logicalKey;
  final keys = HardwareKeyboard.instance;
  if (key == LogicalKeyboardKey.escape) {
    return !keys.isControlPressed &&
        !keys.isMetaPressed &&
        !keys.isAltPressed &&
        !keys.isShiftPressed;
  }
  final mac = (platform ?? defaultTargetPlatform) == TargetPlatform.macOS;
  if (mac) {
    return keys.isMetaPressed &&
        !keys.isAltPressed &&
        !keys.isShiftPressed &&
        !keys.isControlPressed &&
        (key == LogicalKeyboardKey.bracketLeft ||
            key == LogicalKeyboardKey.arrowLeft);
  }
  return key == LogicalKeyboardKey.arrowLeft &&
      keys.isAltPressed &&
      !keys.isControlPressed &&
      !keys.isMetaPressed;
}

/// Whether the keyboard is in a text field. Back keys and the `/`
/// shortcut are the field's there: Esc may clear it, ⌘← moves the caret,
/// and a `/` is a character someone is typing ("OK/KO", "http://").
bool isEditingText() {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  return focused.widget is EditableText ||
      focused.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// Whether the keyboard is inside a route drawn over the pages — a sheet,
/// a dialog, a popup — which closes itself on Esc through the app's
/// default `DismissIntent`. The shell must leave the key to it.
bool isFocusInPopup() {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  final route = ModalRoute.of(focused);
  return route != null && route is! PageRoute;
}

/// What a key means to the shell.
enum ShellKeyAction {
  /// Not the shell's: let it go on up the tree (to a sheet, a menu, a
  /// text field, the app's default shortcuts).
  none,

  /// Go back: close the search, else the player, else pop the page.
  back,

  /// Open an empty search (Ctrl/⌘+K, `/`).
  openSearch,

  /// Open a search that starts with the typed character.
  startSearch,

  /// The search is open but its field hasn't taken the keyboard yet: the
  /// character belongs to the query.
  typeIntoSearch,

  /// Space: play or pause.
  playPause,

  /// Shift+← / Shift+→: ten seconds back / ahead.
  seekBack,
  seekForward,

  /// Ctrl+← / Ctrl+→ (⇧⌘ on macOS, where ⌘← is back): the track before /
  /// after.
  previousTrack,
  nextTrack,

  /// Ctrl/⌘+↑ / ↓: the volume, a step at a time.
  volumeUp,
  volumeDown,

  /// Ctrl/⌘+/: every shortcut there is.
  showShortcuts,

  /// F6 / Shift+F6: the keyboard goes to the next part of the window, or the
  /// one before.
  nextPane,
  previousPane,

  /// F5, Ctrl/⌘+R: reads the page on screen again.
  refresh,

  /// Ctrl/⌘+A: picks every song of the list on screen.
  selectAll,

  /// Ctrl/⌘+comma.
  settings,

  /// Ctrl/⌘+1 to 4.
  home,
  library,
  downloads,
  friends,
}

/// How far Shift+← / Shift+→ move the playhead.
const Duration shellSeekStep = Duration(seconds: 10);

/// Whether the focused control takes Space itself: a button, a tab, a row
/// (anything with an `ActivateIntent`, as every `Pressable` has). Space then
/// presses it; only with nothing of the kind focused does it play or pause.
bool isFocusOnControl() {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  final action = Actions.maybeFind<ActivateIntent>(focused);
  return action != null && action.isEnabled(const ActivateIntent());
}

/// Decides [ShellKeyAction] for [event]. Everything the shell must *not*
/// take is [ShellKeyAction.none], so the key goes on up the tree:
///
///  * a back key while a sheet or dialog has the keyboard (it closes
///    itself through the app's `DismissIntent`);
///  * a back key, `/` or any character while a text field has it — unless
///    the search or the player is open, when Esc closes them first;
///  * anything while the player is open, except a back key and the
///    playback keys;
///  * Space on a control that presses with it, and the playback keys in a
///    text field or a sheet.
ShellKeyAction shellKeyAction(
  KeyEvent event, {
  required bool searchOpen,
  required bool playerOpen,
}) {
  if (isBackKey(event)) {
    if (isFocusInPopup()) return ShellKeyAction.none;
    if (!searchOpen && !playerOpen && isEditingText()) {
      return ShellKeyAction.none;
    }
    return ShellKeyAction.back;
  }
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
    return ShellKeyAction.none;
  }
  final keys = HardwareKeyboard.instance;
  // With the search open, keys belong to the query.
  final playback = searchOpen ? ShellKeyAction.none : _playbackKey(event, keys);
  if (playback != ShellKeyAction.none) {
    // A field types, a sheet or a menu has its own keys, and a control
    // (or a slider, which takes the arrows) acts on its own.
    if (isEditingText() || isFocusInPopup()) return ShellKeyAction.none;
    if (playback == ShellKeyAction.playPause && isFocusOnControl()) {
      return ShellKeyAction.none;
    }
    return playback;
  }
  if (event is! KeyDownEvent) return ShellKeyAction.none;
  final window = _windowKey(event, keys);
  if (window != ShellKeyAction.none) {
    // The open player is all there is, and a sheet keeps the keyboard; what
    // the search covers is not the page on screen.
    final refused =
        playerOpen ||
        isFocusInPopup() ||
        searchOpen && window == ShellKeyAction.refresh;
    return refused ? ShellKeyAction.none : window;
  }
  if (event.logicalKey == LogicalKeyboardKey.keyK &&
      (keys.isControlPressed || keys.isMetaPressed) &&
      !keys.isAltPressed) {
    return ShellKeyAction.openSearch;
  }
  final place = _placeKey(event, keys);
  if (place != ShellKeyAction.none) {
    return isFocusInPopup() ? ShellKeyAction.none : place;
  }
  if (event.logicalKey == LogicalKeyboardKey.slash &&
      (keys.isControlPressed || keys.isMetaPressed) &&
      !keys.isAltPressed &&
      !isFocusInPopup()) {
    return ShellKeyAction.showShortcuts;
  }
  // startsSearch already refuses a focused text field.
  if (playerOpen || !startsSearch(event)) return ShellKeyAction.none;
  if (searchOpen) return ShellKeyAction.typeIntoSearch;
  // `/` opens an empty search: it is not a query.
  if (event.character == '/') return ShellKeyAction.openSearch;
  return ShellKeyAction.startSearch;
}

/// The keys for the window's parts and its page. None of them writes, so they
/// answer in a field too, but for the one that picks: there it is the text's.
ShellKeyAction _windowKey(KeyEvent event, HardwareKeyboard keys) {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  final main = mac ? keys.isMetaPressed : keys.isControlPressed;
  final other = mac ? keys.isControlPressed : keys.isMetaPressed;
  if (keys.isAltPressed || other) return ShellKeyAction.none;
  return switch (event.logicalKey) {
    LogicalKeyboardKey.f6 when !main =>
      keys.isShiftPressed
          ? ShellKeyAction.previousPane
          : ShellKeyAction.nextPane,
    LogicalKeyboardKey.f5 when !main && !keys.isShiftPressed =>
      ShellKeyAction.refresh,
    LogicalKeyboardKey.keyR when main && !keys.isShiftPressed =>
      ShellKeyAction.refresh,
    LogicalKeyboardKey.keyA
        when main && !keys.isShiftPressed && !isEditingText() =>
      ShellKeyAction.selectAll,
    _ => ShellKeyAction.none,
  };
}

/// The keys for a place of the app, from anywhere in it: a field and the open
/// player let them through.
ShellKeyAction _placeKey(KeyEvent event, HardwareKeyboard keys) {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  final (main, other) = mac
      ? (keys.isMetaPressed, keys.isControlPressed)
      : (keys.isControlPressed, keys.isMetaPressed);
  if (!main || other || keys.isAltPressed) return ShellKeyAction.none;
  final key = event.logicalKey;
  if (!keys.isShiftPressed) {
    if (key == LogicalKeyboardKey.keyF) return ShellKeyAction.openSearch;
    if (key == LogicalKeyboardKey.comma) return ShellKeyAction.settings;
  }
  // By their place: some keyboards write a figure with Shift.
  return switch (event.physicalKey) {
    PhysicalKeyboardKey.digit1 => ShellKeyAction.home,
    PhysicalKeyboardKey.digit2 => ShellKeyAction.library,
    PhysicalKeyboardKey.digit3 => ShellKeyAction.downloads,
    PhysicalKeyboardKey.digit4 => ShellKeyAction.friends,
    _ => ShellKeyAction.none,
  };
}

ShellKeyAction _playbackKey(KeyEvent event, HardwareKeyboard keys) {
  final key = event.logicalKey;
  if (keys.isControlPressed || keys.isMetaPressed || keys.isAltPressed) {
    return _chord(event, keys);
  }
  if (key == LogicalKeyboardKey.space && !keys.isShiftPressed) {
    // Held down, Space must not flip play and pause at the repeat rate.
    return event is KeyDownEvent
        ? ShellKeyAction.playPause
        : ShellKeyAction.none;
  }
  if (keys.isShiftPressed) {
    if (key == LogicalKeyboardKey.arrowLeft) return ShellKeyAction.seekBack;
    if (key == LogicalKeyboardKey.arrowRight) {
      return ShellKeyAction.seekForward;
    }
  }
  return ShellKeyAction.none;
}

/// The playback keys held with Ctrl, or with ⌘ on macOS.
ShellKeyAction _chord(KeyEvent event, HardwareKeyboard keys) {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  final (main, other) = mac
      ? (keys.isMetaPressed, keys.isControlPressed)
      : (keys.isControlPressed, keys.isMetaPressed);
  if (!main || other || keys.isAltPressed) return ShellKeyAction.none;
  final key = event.logicalKey;
  // One track a press; the volume goes on while the key is held.
  if (event is KeyDownEvent && keys.isShiftPressed == mac) {
    if (key == LogicalKeyboardKey.arrowLeft) {
      return ShellKeyAction.previousTrack;
    }
    if (key == LogicalKeyboardKey.arrowRight) return ShellKeyAction.nextTrack;
  }
  if (keys.isShiftPressed) return ShellKeyAction.none;
  if (key == LogicalKeyboardKey.arrowUp) return ShellKeyAction.volumeUp;
  if (key == LogicalKeyboardKey.arrowDown) return ShellKeyAction.volumeDown;
  return ShellKeyAction.none;
}

/// The shell's keyboard and mouse: [shellKeyAction] on every key that
/// reaches it, and the mouse's back button.
class ShellKeys extends StatelessWidget {
  final bool Function() searchOpen;
  final bool Function() playerOpen;

  /// Goes back; returns whether anything did (a key nothing used goes on
  /// up the tree).
  final bool Function() onBack;
  final void Function(String? seed) onSearch;
  final void Function(String character) onType;

  /// Space, with no control or field to take it.
  final VoidCallback? onPlayPause;

  /// Shift+←/→, by ±[shellSeekStep].
  final void Function(Duration delta)? onSeekBy;

  /// Ctrl+←/→: the track before (-1) or after (1).
  final void Function(int by)? onTrack;

  /// Ctrl+↑/↓: the volume, up (1) or down (-1) a step.
  final void Function(int by)? onVolume;
  final VoidCallback? onShortcuts;

  /// F6: the next part of the window (1), or the one before (-1).
  final void Function(int by)? onPane;

  /// F5: the page on screen is read again.
  final VoidCallback? onRefresh;

  /// Ctrl+A: returns whether there is a list to pick from.
  final bool Function()? onSelectAll;
  final VoidCallback? onSettings;
  final ValueChanged<ShellSection>? onSection;
  final Widget child;

  const ShellKeys({
    super.key,
    required this.searchOpen,
    required this.playerOpen,
    required this.onBack,
    required this.onSearch,
    required this.onType,
    this.onPlayPause,
    this.onSeekBy,
    this.onTrack,
    this.onVolume,
    this.onShortcuts,
    this.onPane,
    this.onRefresh,
    this.onSelectAll,
    this.onSettings,
    this.onSection,
    required this.child,
  });

  KeyEventResult _go(ShellSection section) {
    onSection?.call(section);
    return onSection == null ? KeyEventResult.ignored : KeyEventResult.handled;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    switch (shellKeyAction(
      event,
      searchOpen: searchOpen(),
      playerOpen: playerOpen(),
    )) {
      case ShellKeyAction.none:
        return KeyEventResult.ignored;
      case ShellKeyAction.back:
        return onBack() ? KeyEventResult.handled : KeyEventResult.ignored;
      case ShellKeyAction.openSearch:
        onSearch(null);
      case ShellKeyAction.startSearch:
        onSearch(event.character);
      case ShellKeyAction.typeIntoSearch:
        onType(event.character!);
      case ShellKeyAction.playPause:
        if (onPlayPause == null) return KeyEventResult.ignored;
        onPlayPause!();
      case ShellKeyAction.seekBack:
        if (onSeekBy == null) return KeyEventResult.ignored;
        onSeekBy!(-shellSeekStep);
      case ShellKeyAction.seekForward:
        if (onSeekBy == null) return KeyEventResult.ignored;
        onSeekBy!(shellSeekStep);
      case ShellKeyAction.previousTrack:
        if (onTrack == null) return KeyEventResult.ignored;
        onTrack!(-1);
      case ShellKeyAction.nextTrack:
        if (onTrack == null) return KeyEventResult.ignored;
        onTrack!(1);
      case ShellKeyAction.volumeUp:
        if (onVolume == null) return KeyEventResult.ignored;
        onVolume!(1);
      case ShellKeyAction.volumeDown:
        if (onVolume == null) return KeyEventResult.ignored;
        onVolume!(-1);
      case ShellKeyAction.showShortcuts:
        if (onShortcuts == null) return KeyEventResult.ignored;
        onShortcuts!();
      case ShellKeyAction.nextPane:
        if (onPane == null) return KeyEventResult.ignored;
        onPane!(1);
      case ShellKeyAction.previousPane:
        if (onPane == null) return KeyEventResult.ignored;
        onPane!(-1);
      case ShellKeyAction.refresh:
        if (onRefresh == null) return KeyEventResult.ignored;
        onRefresh!();
      case ShellKeyAction.selectAll:
        return onSelectAll?.call() ?? false
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      case ShellKeyAction.settings:
        if (onSettings == null) return KeyEventResult.ignored;
        onSettings!();
      case ShellKeyAction.home:
        return _go(ShellSection.home);
      case ShellKeyAction.library:
        return _go(ShellSection.library);
      case ShellKeyAction.downloads:
        return _go(ShellSection.downloads);
      case ShellKeyAction.friends:
        return _go(ShellSection.friends);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (e) {
        if (e.buttons & kBackMouseButton != 0) onBack();
      },
      // It hears the keys, but is no stop: nothing shows that it has them.
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: child,
      ),
    );
  }
}
