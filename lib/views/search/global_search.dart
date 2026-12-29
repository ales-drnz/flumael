import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Search is not a place: it opens over whatever page is on screen, from the
/// sidebar, a phone's dock, Ctrl+K or `/`, or on a desktop simply by typing.
/// Closing it (Esc, the ×) shows the page exactly as it was.
@immutable
class GlobalSearchState {
  final bool open;
  final String query;

  /// Bumped on every [GlobalSearch.open], so the field can take focus and
  /// seed its field even when the search was already open.
  final int openCount;

  /// The text to seed the field with on the latest open (the key the user
  /// typed to start the search), or null to keep what is there.
  final String? seed;

  /// The latest open asked for the keyboard; else the field waits for a press
  /// and the page can be read.
  final bool write;

  /// Closed only for a page opened from it: going back from that page finds
  /// it as it was.
  final bool under;

  const GlobalSearchState({
    this.write = true,
    this.under = false,
    this.open = false,
    this.query = '',
    this.openCount = 0,
    this.seed,
  });

  /// Results are on screen (over the page).
  bool get searching => open && query.trim().isNotEmpty;
}

class GlobalSearch extends Notifier<GlobalSearchState> {
  @override
  GlobalSearchState build() => const GlobalSearchState();

  void open({String? seed, bool write = true}) => state = GlobalSearchState(
    open: true,
    query: seed ?? (state.open ? state.query : ''),
    openCount: state.openCount + 1,
    seed: seed,
    write: write,
  );

  /// Gives way to a page opened from it.
  void leave() => state = GlobalSearchState(
    under: true,
    query: state.query,
    openCount: state.openCount,
  );

  /// As it was when that page was opened.
  void comeBack() => state = GlobalSearchState(
    open: true,
    query: state.query,
    openCount: state.openCount + 1,
    write: false,
  );

  /// A key typed while the field has not taken focus yet: append it rather than
  /// lose it.
  void type(String character) => state = GlobalSearchState(
    open: true,
    query: state.query + character,
    openCount: state.openCount + 1,
    seed: state.query + character,
  );

  void setQuery(String query) => state = GlobalSearchState(
    open: state.open,
    query: query,
    openCount: state.openCount,
  );

  void close() => state = GlobalSearchState(openCount: state.openCount);
}

final globalSearchProvider = NotifierProvider<GlobalSearch, GlobalSearchState>(
  GlobalSearch.new,
);

/// Whether a key press should start a search: a printable character,
/// typed while no text field has focus.
bool startsSearch(KeyEvent event) {
  if (event is! KeyDownEvent) return false;
  final c = event.character;
  if (c == null || c.isEmpty || c.trim().isEmpty) return false;
  if (c.codeUnitAt(0) < 0x20) return false;
  final keys = HardwareKeyboard.instance;
  if (keys.isControlPressed || keys.isMetaPressed || keys.isAltPressed) {
    return false;
  }
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return true;
  return focused.widget is! EditableText &&
      focused.findAncestorWidgetOfExactType<EditableText>() == null;
}
