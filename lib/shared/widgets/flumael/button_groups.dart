import 'dart:math' as math;

import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One value of a [ConnectedButtonGroup]: a word, or a glyph that [label]
/// says.
class GroupItem<T> {
  final T value;
  final String label;
  final IconData? icon;

  const GroupItem(this.value, this.label, {this.icon});
}

/// Buttons joined into one shape, of which one is chosen: a setting's few
/// values, two views of a page. The chosen one is filled and squared, but
/// for the group's own round ends.
///
/// As wide as its content; where that does not fit, as wide as it may be
/// with the values sharing it equally, so that all of them show; and where a
/// word would not fit its share, it scrolls sideways to the chosen one.
/// [expand] shares the width from the start.
class ConnectedButtonGroup<T> extends StatefulWidget {
  final List<GroupItem<T>> items;
  final T? selected;
  final ValueChanged<T>? onSelected;
  final bool expand;

  const ConnectedButtonGroup({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.expand = false,
  });

  static const ControlSize _size = ControlSize.m;

  /// The least room beside a word that shares the width.
  static const double _sharedPad = 4;

  @override
  State<ConnectedButtonGroup<T>> createState() =>
      _ConnectedButtonGroupState<T>();
}

class _ConnectedButtonGroupState<T> extends State<ConnectedButtonGroup<T>> {
  /// One for each value and kept: a key that moved to the chosen button would
  /// build it anew, without its focus.
  final _keys = <T, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(false));
  }

  @override
  void didUpdateWidget(ConnectedButtonGroup<T> old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(true));
    }
  }

  /// Scrolls this row alone: `ensureVisible` would move the page's too.
  void _reveal(bool animate) {
    if (!mounted) return;
    final chosen = _keys[widget.selected]?.currentContext;
    final box = chosen?.findRenderObject() as RenderBox?;
    if (chosen == null || box == null || !box.hasSize) return;
    final position = Scrollable.of(chosen).position;
    if (position.maxScrollExtent <= 0) return;
    position.ensureVisible(
      box,
      alignment: 0.5,
      duration: animate
          ? FlumaelMotion.move(context, FlumaelMotion.swapIn)
          : Duration.zero,
      curve: FlumaelMotion.curve,
    );
  }

  /// The width each value takes of [room]; null at their natural one.
  double? _share(BuildContext context, double room) {
    if (!room.isFinite) return null;
    const size = ConnectedButtonGroup._size;
    final style = DefaultTextStyle.of(
      context,
    ).style.merge(size.label(Colors.transparent));
    var widest = 0.0;
    var words = 0.0;
    for (final item in widget.items) {
      final double w;
      if (item.icon != null) {
        w = size.iconSize;
      } else {
        final painter = TextPainter(
          text: TextSpan(text: item.label, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        w = painter.width;
        painter.dispose();
      }
      widest = widest > w ? widest : w;
      words += w;
    }
    final n = widget.items.length;
    final inner = room - (n - 1) * FlumaelTokens.segmentGap;
    if (!widget.expand && words + 2 * n * size.padding <= inner) return null;
    final share = inner / n;
    return widest + 2 * ConnectedButtonGroup._sharedPad <= share ? share : null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final share = _share(context, c.maxWidth);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        // A held button may pass its place, and the ring of the focus does.
        clipBehavior: share == null ? Clip.hardEdge : Clip.none,
        child: SizedBox(
          // The room itself: the shares' sum may miss it by a rounding.
          width: share == null ? null : c.maxWidth,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: FlumaelTokens.segmentGap,
            children: [
              for (final (i, item) in widget.items.indexed)
                SizedBox(
                  key: _keys.putIfAbsent(item.value, GlobalKey.new),
                  width: share,
                  // One node: the button, and that it is one of a group.
                  child: MergeSemantics(
                    child: Semantics(
                      inMutuallyExclusiveGroup: true,
                      child: _button(
                        context,
                        item,
                        RowPlace.of(i, widget.items.length),
                        shared: share != null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _button(
    BuildContext context,
    GroupItem<T> item,
    RowPlace place, {
    required bool shared,
  }) {
    final t = FlumaelTokens.of(context);
    const size = ConnectedButtonGroup._size;
    final chosen = item.value == widget.selected;
    final enabled = widget.onSelected != null;
    final fg = !enabled
        ? t.inkDisabled
        : chosen
        ? t.onPrimary
        : t.onSurfaceVariant;
    BorderRadius corners(double inner) {
      final outer = Radius.circular(size.height / 2);
      return BorderRadius.horizontal(
        left: place.isFirst ? outer : Radius.circular(inner),
        right: place.isLast ? outer : Radius.circular(inner),
      );
    }

    final icon = item.icon;
    final button = Pressable(
      selected: chosen,
      semanticLabel: icon == null ? null : item.label,
      onTap: enabled ? () => widget.onSelected!(item.value) : null,
      shape: chosen
          ? ControlShape.corners(corners(size.squared))
          : ControlShape.corners(corners(FlumaelShape.s)),
      pressedShape: ControlShape.corners(corners(FlumaelShape.xs)),
      fill: !enabled && chosen
          ? t.disabledFill
          : chosen
          ? t.primary
          : FillLevel.control(context),
      overlayColor: fg,
      child: Container(
        constraints: BoxConstraints(minHeight: size.height),
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: shared ? 0 : size.padding),
        child: ControlInk(
          color: fg,
          builder: (context, ink) => icon != null
              ? Icon(icon, size: size.iconSize, color: ink)
              : Text(item.label, maxLines: 1, style: size.label(ink)),
        ),
      ),
    );
    return icon == null ? button : Tooltip(message: item.label, child: button);
  }
}

/// One place in a [ReactiveButtonGroup].
class ReactiveItem {
  /// Its share of the width, and its share while it is held.
  final double flex;
  final double heldFlex;

  /// Or its own width (a circle's), which gives way to nobody; held, it
  /// takes [heldFlex] from those that share the rest.
  final double? width;

  /// A button as wide as it is given ([IconButtonWidth.fill]).
  final Widget child;

  const ReactiveItem({required this.child})
    : flex = 1,
      heldFlex = 1.3,
      width = null;

  const ReactiveItem.fixed(double this.width, {required this.child})
    : flex = width,
      heldFlex = width * 1.2;

  Widget sized(double share, Widget child) => width != null
      ? SizedBox(width: math.max(0, share), child: child)
      : Expanded(flex: (share * 1000).round().clamp(1, 1 << 20), child: child);
}

/// Buttons side by side that share a width: the one held grows, its
/// neighbours give way. The player's transport, and nothing else, moves like
/// this.
class ReactiveButtonGroup extends StatefulWidget {
  final List<ReactiveItem> items;
  final double gap;

  const ReactiveButtonGroup({
    super.key,
    required this.items,
    this.gap = FlumaelTokens.inlineGap,
  });

  @override
  State<ReactiveButtonGroup> createState() => _ReactiveButtonGroupState();
}

class _ReactiveButtonGroupState extends State<ReactiveButtonGroup> {
  int? _held;

  @override
  Widget build(BuildContext context) {
    final held = FlumaelMotion.reduced(context) ? null : _held;
    return SpringTo<_Shares>(
      value: _Shares([
        for (final (i, item) in widget.items.indexed)
          i == held ? item.heldFlex : item.flex,
      ]),
      lerp: _Shares.lerp,
      builder: (context, shares, _) => Row(
        children: [
          for (final (i, item) in widget.items.indexed) ...[
            if (i > 0) SizedBox(width: widget.gap),
            item.sized(
              shares.of[i],
              NotificationListener<PressNotification>(
                onNotification: (n) {
                  if (n.down) {
                    setState(() => _held = i);
                  } else if (_held == i) {
                    setState(() => _held = null);
                  }
                  return true;
                },
                child: item.child,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The shares of a [ReactiveButtonGroup], equal by value: a rebuild with the
/// same ones moves nothing.
class _Shares {
  final List<double> of;

  const _Shares(this.of);

  static _Shares lerp(_Shares a, _Shares b, double t) => _Shares([
    for (final (i, to) in b.of.indexed)
      i < a.of.length ? a.of[i] + (to - a.of[i]) * t : to,
  ]);

  @override
  bool operator ==(Object other) =>
      other is _Shares && listEquals(other.of, of);

  @override
  int get hashCode => Object.hashAll(of);
}
