import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A horizontal row of cards as **one** stop in the Tab order: a roving focus,
/// like a toolbar's.
///
/// Tab enters the row on the card the keyboard left it on (the first card the
/// first time); ← and → move between the cards, Home and End go to the first
/// and the last, Page Up and Page Down by the cards in sight ([stride]); Tab
/// again leaves for whatever follows the row, and Shift+Tab for what precedes
/// it. With a stop per card, a row would be a Tab chain as long as it holds
/// albums.
///
/// Only the current card is *traversable*: the others stay focusable (an arrow
/// key focuses them) and stay nodes of their own for a screen reader, which
/// reads every card. A card's own controls (a mix card's Play, a friend's Join)
/// are Tab stops after the card, while that card is the current one.
///
/// [builder] builds the scrolling row: it must hand [ScrollController] to
/// its scroll view and wrap each card in a [CarouselFocusItem] carrying
/// the card's index. In a lazy list the current card is kept alive, so
/// the row stays reachable after the pointer has scrolled it away.
class CarouselFocus extends StatefulWidget {
  final int itemCount;

  /// From one card to the next, where they are all as wide.
  final double? stride;
  final Widget Function(BuildContext context, ScrollController controller)
  builder;

  const CarouselFocus({
    super.key,
    required this.itemCount,
    this.stride,
    required this.builder,
  });

  @override
  State<CarouselFocus> createState() => CarouselFocusState();
}

class CarouselFocusState extends State<CarouselFocus> {
  final ScrollController _controller = ScrollController();
  final Map<int, _CarouselFocusItemState> _items = {};
  int _current = 0;

  /// The card Tab enters the row on.
  int get current =>
      _current.clamp(0, widget.itemCount - 1 < 0 ? 0 : widget.itemCount - 1);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _register(int index, _CarouselFocusItemState item) =>
      _items[index] = item;

  void _unregister(int index, _CarouselFocusItemState item) {
    if (identical(_items[index], item)) _items.remove(index);
  }

  void _focused(int index) {
    if (index == _current) return;
    setState(() => _current = index);
  }

  int? _focusedIndex() {
    for (final e in _items.entries) {
      if (e.value._node.hasFocus) return e.key;
    }
    return null;
  }

  /// Focuses card [index]; a card the lazy list has not built yet is
  /// scrolled into the built range first.
  void _moveTo(int index, [int attempts = 0]) {
    if (!mounted) return;
    final item = _items[index];
    if (item != null && item._focusPrimary()) return;
    if (attempts > 3 || !_controller.hasClients) return;
    final p = _controller.position;
    final last = widget.itemCount - 1;
    final target = index <= 0
        ? p.minScrollExtent
        : index >= last
        ? p.maxScrollExtent
        : p.minScrollExtent +
              (p.maxScrollExtent - p.minScrollExtent) * index / last;
    _controller.jumpTo(target);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _moveTo(index, attempts + 1),
    );
  }

  /// How many whole cards are in sight.
  int get _page {
    final stride = widget.stride;
    if (stride == null || !_controller.hasClients) return 1;
    return (_controller.position.viewportDimension / stride).floor().clamp(
      1,
      widget.itemCount,
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keys = HardwareKeyboard.instance;
    // Alt+← is "back", Shift+←/→ seek, Ctrl/⌘ belong to the shell.
    if (keys.isAltPressed ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final at = _focusedIndex();
    if (at == null || widget.itemCount == 0) return KeyEventResult.ignored;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final key = event.logicalKey;
    final last = widget.itemCount - 1;
    int? to;
    if (key == LogicalKeyboardKey.arrowRight) {
      to = at + (rtl ? -1 : 1);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      to = at + (rtl ? 1 : -1);
    } else if (key == LogicalKeyboardKey.home && event is KeyDownEvent) {
      to = 0;
    } else if (key == LogicalKeyboardKey.end && event is KeyDownEvent) {
      to = last;
    } else if (key == LogicalKeyboardKey.pageDown) {
      to = at + _page;
    } else if (key == LogicalKeyboardKey.pageUp) {
      to = at - _page;
    }
    if (to == null) return KeyEventResult.ignored;
    // At either end the key is spent: it must not wander off to whatever
    // the app's directional focus finds beside the row.
    to = to.clamp(0, last);
    if (to != at) _moveTo(to);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: _CarouselScope(
          state: this,
          current: current,
          child: widget.builder(context, _controller),
        ),
      ),
    );
  }
}

class _CarouselScope extends InheritedWidget {
  final CarouselFocusState state;
  final int current;

  const _CarouselScope({
    required this.state,
    required this.current,
    required super.child,
  });

  @override
  bool updateShouldNotify(_CarouselScope old) => current != old.current;
}

/// One card of a [CarouselFocus] row, at [index].
class CarouselFocusItem extends StatefulWidget {
  final int index;
  final Widget child;

  const CarouselFocusItem({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<CarouselFocusItem> createState() => _CarouselFocusItemState();
}

class _CarouselFocusItemState extends State<CarouselFocusItem>
    with AutomaticKeepAliveClientMixin {
  final FocusNode _node = FocusNode(
    debugLabel: 'CarouselFocusItem',
    canRequestFocus: false,
    skipTraversal: true,
  );
  CarouselFocusState? _row;
  bool _isCurrent = false;

  @override
  bool get wantKeepAlive => _isCurrent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = context.dependOnInheritedWidgetOfExactType<_CarouselScope>();
    if (!identical(scope?.state, _row)) {
      _row?._unregister(widget.index, this);
      _row = scope?.state;
    }
    _row?._register(widget.index, this);
    final current = scope == null || scope.current == widget.index;
    if (current != _isCurrent) {
      _isCurrent = current;
      updateKeepAlive();
    }
  }

  @override
  void didUpdateWidget(CarouselFocusItem old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _row?._unregister(old.index, this);
      _row?._register(widget.index, this);
    }
  }

  @override
  void dispose() {
    _row?._unregister(widget.index, this);
    _node.dispose();
    super.dispose();
  }

  /// Focuses the card's outermost focusable control — the card itself,
  /// not a button inside it.
  bool _focusPrimary() {
    FocusNode? best;
    var bestDepth = 0;
    for (final n in _node.descendants) {
      if (!n.canRequestFocus || n.context == null) continue;
      final depth = n.ancestors.length;
      if (best == null || depth < bestDepth) {
        best = n;
        bestDepth = depth;
      }
    }
    best?.requestFocus();
    return best != null;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Focus(
      focusNode: _node,
      descendantsAreTraversable: _isCurrent,
      onFocusChange: (has) {
        if (has) _row?._focused(widget.index);
      },
      child: widget.child,
    );
  }
}
