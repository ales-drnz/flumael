import 'package:flutter/widgets.dart';

/// The parts of the window that F6 goes between, each of which remembers where
/// the keyboard was in it. A long list never lets Tab out: there are always
/// more rows.
class PaneFocus {
  /// Round what each part holds, in the order F6 takes: they cannot have the
  /// keyboard themselves.
  final FocusNode sidebar = _node('sidebar pane');
  final FocusNode page = _node('page pane');

  /// The bar of the picked songs, while it is there on a wide window.
  final FocusNode picked = _node('picked songs pane');
  final FocusNode player = _node('player pane');

  final Map<FocusNode, FocusNode> _last = {};

  static FocusNode _node(String label) =>
      FocusNode(debugLabel: label, canRequestFocus: false, skipTraversal: true);

  void dispose() {
    sidebar.dispose();
    page.dispose();
    picked.dispose();
    player.dispose();
  }

  /// The keyboard goes to the next part (1) or the one before (-1); one with
  /// nothing to press is passed over.
  void go(int by) {
    final panes = [sidebar, page, picked, player];
    final now = FocusManager.instance.primaryFocus;
    var at = panes.indexWhere((p) => now != null && now.ancestors.contains(p));
    if (at < 0) {
      at = panes.indexOf(page) - by;
    } else if (now is! FocusScopeNode) {
      _last[panes[at]] = now!;
    }
    for (var i = 1; i <= panes.length; i++) {
      final pane = panes[(at + by * i) % panes.length];
      final to = _placeIn(pane);
      if (to == null) continue;
      to.requestFocus();
      return;
    }
  }

  FocusNode? _placeIn(FocusNode pane) {
    final last = _last[pane];
    if (last != null && last.ancestors.contains(pane) && _inReach(last)) {
      return last;
    }
    FocusNode? first;
    for (final node in pane.traversalDescendants) {
      if (node is FocusScopeNode || !_inReach(node)) continue;
      if (first == null || _before(node.rect, first.rect)) first = node;
    }
    return first;
  }

  /// On the page in sight, not on one under it.
  static bool _inReach(FocusNode node) {
    final context = node.context;
    return context != null &&
        node.canRequestFocus &&
        ModalRoute.of(context)?.isCurrent != false;
  }

  static bool _before(Rect a, Rect b) =>
      a.top != b.top ? a.top < b.top : a.left < b.left;
}
