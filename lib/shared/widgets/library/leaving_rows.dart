import 'dart:async';

import 'package:flumael/theme/flumael_motion.dart';
import 'package:material_ui/material_ui.dart';

/// Folds away the row in it: its height to nothing and its opacity to 0
/// over [FlumaelMotion.swapOut], then [onDone], also if it is scrolled away
/// before. Under reduce motion no row leaves this way at all (they go at
/// once).
class LeavingRow extends StatefulWidget {
  final VoidCallback? onStart;
  final VoidCallback onDone;
  final Widget child;

  const LeavingRow({
    super.key,
    this.onStart,
    required this.onDone,
    required this.child,
  });

  @override
  State<LeavingRow> createState() => _LeavingRowState();
}

class _LeavingRowState extends State<LeavingRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: FlumaelMotion.swapOut,
    value: 1,
  );
  late final CurvedAnimation _size = CurvedAnimation(
    parent: _c,
    curve: Curves.easeInCubic,
  );

  @override
  void initState() {
    super.initState();
    widget.onStart?.call();
    _c.reverse().whenCompleteOrCancel(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    if (!_c.isDismissed) {
      final done = widget.onDone;
      WidgetsBinding.instance.addPostFrameCallback((_) => done());
    }
    _size.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizeTransition(
    sizeFactor: _size,
    alignment: Alignment.topCenter,
    child: FadeTransition(opacity: _c, child: widget.child),
  );
}

/// A row on its way out of a list ([LeavingRows]).
class LeavingItem<T> {
  final ValueKey<String> key;
  final T item;

  /// The row it sat under when it left, or null for the first.
  ValueKey<String>? _anchor;

  /// Whether its row was built: one out of sight has nothing to fold.
  bool _seen = false;

  /// Finished folding during a drag; dropped when the drag is over.
  bool _done = false;

  LeavingItem._(this.key, this.item, this._anchor);
}

/// The rows that just left a list, drawn where they were while they fold away
/// ([LeavingRow]), then dropped.
///
/// The list asks [arrange] what to draw each time it is built, draws the
/// leaving ones with [row], and is built again when [_onChanged] says so.
class LeavingRows<T> {
  LeavingRows(this._onChanged);

  final VoidCallback _onChanged;
  final List<LeavingItem<T>> _leaving = [];
  bool _disposed = false;

  /// The rows as last arranged: their keys, in order (leaving ones included),
  /// and the live ones' items.
  List<ValueKey<String>> get order => _order;
  List<ValueKey<String>> _order = const [];
  Map<ValueKey<String>, T> get live => _live;
  Map<ValueKey<String>, T> _live = const {};
  List<Object> _display = const [];

  bool get isEmpty => _leaving.isEmpty;

  /// What leaves next goes at once: a swipe has already closed its place, or
  /// the list was read again.
  void nextAtOnce() => _atOnce = true;
  bool _atOnce = false;

  /// The rows to draw: the index of a live one in [items], or a
  /// [LeavingItem]. [keys] names each of [items] and stays with it.
  List<Object> arrange(
    BuildContext context,
    List<ValueKey<String>> keys,
    List<T> items,
  ) {
    _noteLeaving(keys, animate: !FlumaelMotion.reduced(context));
    final display = _display = _arranged(keys);
    _order = [
      for (final e in display) e is int ? keys[e] : (e as LeavingItem<T>).key,
    ];
    _live = {for (final (i, k) in keys.indexed) k: items[i]};
    return display;
  }

  /// Rows of the last build that are gone from [keys] start leaving, only
  /// when nothing new arrived: a list replaced by another changes at once.
  void _noteLeaving(List<ValueKey<String>> keys, {required bool animate}) {
    final atOnce = _atOnce;
    _atOnce = false;
    final now = keys.toSet();
    // A row back in the list is no longer leaving.
    _leaving.removeWhere((l) => now.contains(l.key));
    if (atOnce ||
        !animate ||
        _live.isEmpty ||
        keys.any((k) => !_live.containsKey(k))) {
      return;
    }
    final leaving = {for (final l in _leaving) l.key};
    // Each anchored on the nearest row above it that is still shown, so it
    // folds away where it was even as the rows around it change.
    ValueKey<String>? above;
    var added = false;
    for (final k in _order) {
      if (!now.contains(k) && !leaving.contains(k)) {
        if (!_live.containsKey(k)) continue;
        _leaving.add(LeavingItem._(k, _live[k] as T, above));
        added = true;
      }
      above = k;
    }
    if (!added) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _drop([
        for (final l in _leaving)
          if (!l._seen) l,
      ]),
    );
  }

  /// [keys] in order, each leaving row after its anchor, or first.
  List<Object> _arranged(List<ValueKey<String>> keys) {
    if (_leaving.isEmpty) return [for (var i = 0; i < keys.length; i++) i];
    final under = <ValueKey<String>?, List<LeavingItem<T>>>{};
    for (final l in _leaving) {
      (under[l._anchor] ??= []).add(l);
    }
    final out = <Object>[];
    void after(ValueKey<String>? k) {
      for (final l in under.remove(k) ?? <LeavingItem<T>>[]) {
        out.add(l);
        after(l.key);
      }
    }

    after(null);
    for (final (i, k) in keys.indexed) {
      out.add(i);
      after(k);
    }
    // One whose anchor went without being shown goes first.
    for (final rest in under.values) {
      out.insertAll(0, rest);
    }
    return out;
  }

  /// [child], the leaving [item]'s row as it was, folding away out of reach.
  /// A list that names its rows by their index too keeps it folding when the
  /// index changes.
  Widget row(LeavingItem<T> item, Widget child) => LeavingRow(
    key: GlobalObjectKey(item),
    onStart: () => item._seen = true,
    onDone: () => _drop([item]),
    child: ExcludeFocus(
      child: ExcludeSemantics(child: IgnorePointer(child: child)),
    ),
  );

  void _drop(List<LeavingItem<T>> gone) {
    if (_disposed || gone.isEmpty) return;
    if (_dragging) {
      for (final l in gone) {
        l._done = true;
      }
      return;
    }
    final anchors = {for (final l in gone) l.key: l._anchor};
    final before = _leaving.length;
    _leaving.removeWhere(gone.toSet().contains);
    if (_leaving.length == before) return;
    // The rows that sat under one now sit under what it sat under.
    for (final l in _leaving) {
      while (anchors.containsKey(l._anchor)) {
        l._anchor = anchors[l._anchor];
      }
    }
    _onChanged();
  }

  /// While a row is dragged, the list's indices must hold still: a leaving
  /// row that finishes then is only marked, and goes once the drop has
  /// landed ([_dropSettle] after the drag ends: the list's drop animation
  /// is 250 ms, and it reports the reorder at its end).
  bool _dragging = false;
  Timer? _dropTimer;
  static const _dropSettle = Duration(milliseconds: 300);

  void dragStarted() {
    _dropTimer?.cancel();
    _dragging = true;
  }

  void dragEnded() {
    _dropTimer?.cancel();
    _dropTimer = Timer(_dropSettle, () {
      _dragging = false;
      _drop([
        for (final l in _leaving)
          if (l._done) l,
      ]);
    });
  }

  /// A drop as the list tells it, whose indices count the leaving rows too,
  /// among the live ones: from where, and to where once it is moved. Null for
  /// a leaving row.
  (int, int)? dropped(int from, int to) {
    final moved = _display[from];
    if (moved is! int) return null;
    final rest = [..._display]..removeAt(from);
    return (moved, rest.take(to).whereType<int>().length);
  }

  void dispose() {
    _disposed = true;
    _dropTimer?.cancel();
  }
}
