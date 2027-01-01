import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One thing a menu does: a low row, filled under the pointer or the
/// keyboard's focus (↓/↑ move, Enter picks, Esc closes and gives the focus
/// back to the anchor).
///
/// Only a danger ([isDestructive]) has a colour of its own. The current
/// choice ([selected]) is filled and ends on a check. An item with no [onPressed] is
/// greyed, never hidden: what is not allowed should still be seen.
class AppMenuItem extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// In place of the glyph: an avatar.
  final Widget? leading;

  /// A muted second line.
  final String? subtitle;
  final bool selected;
  final bool isDestructive;

  /// It opens something else to choose from.
  final bool more;

  /// What opens beside it under the pointer, where there is room; a press still
  /// does [onPressed].
  final WidgetBuilder? submenu;

  /// A press opens [submenu] too, under a finger as well: there is nothing
  /// else to do before one of them is chosen.
  final bool chooses;

  /// The first row of a submenu its menu has turned to: a press goes back.
  final bool _back;

  const AppMenuItem({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.subtitle,
    this.selected = false,
    this.isDestructive = false,
    this.more = false,
    this.submenu,
  }) : chooses = false,
       _back = false;

  const AppMenuItem.choice({
    super.key,
    required this.label,
    required this.icon,
    required WidgetBuilder this.submenu,
  }) : onPressed = null,
       leading = null,
       subtitle = null,
       selected = false,
       isDestructive = false,
       more = true,
       chooses = true,
       _back = false;

  const AppMenuItem.back({
    super.key,
    required this.label,
    required VoidCallback this.onPressed,
  }) : icon = AppIcons.chevron_left,
       leading = null,
       subtitle = null,
       selected = false,
       isDestructive = false,
       more = false,
       submenu = null,
       chooses = false,
       _back = true;

  static const double height = 44;

  @override
  State<AppMenuItem> createState() => _AppMenuItemState();
}

class _AppMenuItemState extends State<AppMenuItem> {
  bool _hover = false;
  bool _focus = false;

  /// What opens beside it is open.
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final submenu = widget.submenu;
    if (submenu == null || (widget.onPressed == null && !widget.chooses)) {
      return _panel(context);
    }
    return _Submenu(
      label: widget.label,
      builder: submenu,
      onOpen: (open) => setState(() => _open = open),
      child: Builder(builder: _panel),
    );
  }

  Widget _words(TextStyle style, Color muted) {
    final label = Text(
      widget.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final subtitle = widget.subtitle;
    if (subtitle == null) return label;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          label,
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.text(13, color: muted),
          ),
        ],
      ),
    );
  }

  Widget? _end(double size, Color color) => widget.selected
      ? Icon(AppIcons.check, size: size, color: color)
      : widget.more
      ? Icon(AppIcons.chevron_right, size: size, color: color)
      : null;

  Widget _panel(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final onPressed = widget.chooses
        ? context.findAncestorStateOfType<_SubmenuState>()!._show
        : widget.onPressed;
    final enabled = onPressed != null;
    final on = enabled && (_hover || _focus || _open);
    // Not under the pointer, whose own fill takes its place.
    final chosen = widget.selected && enabled && !on;
    final color = !enabled
        ? t.inkDisabled
        : widget.isDestructive
        ? t.danger
        : chosen
        ? t.onTertiaryContainer
        : t.ink;
    final row = MenuItemButton(
      onPressed: onPressed,
      closeOnActivate: !widget.chooses && !widget._back,
      onHover: (v) => setState(() => _hover = v),
      onFocusChange: (v) => setState(() => _focus = v),
      leadingIcon:
          widget.leading ??
          (widget.icon != null
              ? Icon(widget.icon, size: 20, color: color)
              // Under the words of the way back, not under its glyph.
              : MenuCardState.of(context).turned
              ? const SizedBox.square(dimension: 20)
              : null),
      trailingIcon: _end(20, color),
      requestFocusOnHover: false,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(
          Size(0, widget.subtitle != null ? 52 : AppMenuItem.height),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: chosen
                ? BorderRadius.circular(FlumaelShape.m)
                : MenuItemPlace.cornersOf(context),
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 16),
        ),
        backgroundColor: WidgetStatePropertyAll(
          on
              ? t.surfaceContainerHighest
              : widget.selected
              ? t.tertiaryContainer
              : Colors.transparent,
        ),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
        splashFactory: NoSplash.splashFactory,
      ),
      // `MenuItemButton` lays its label out in a `mainAxisSize: max` Row, so
      // a label wider than whatever the anchor leaves on screen overflows
      // rather than being clipped.
      child: _words(
        FlumaelTokens.text(
          16,
          color: color,
          weight: widget._back ? FontWeight.w600 : FontWeight.w400,
          height: 24 / 16,
        ),
        t.inkMuted,
      ),
    );
    if (!widget._back) return row;
    return Semantics(hint: AppLocalizations.of(context).commonBack, child: row);
  }
}

/// A row with a panel beside it, open while the pointer is on either of the
/// two. → opens it from the keyboard, ← gives the focus back. Where the panel
/// has no room the card turns to it, for a press or → alone.
class _Submenu extends StatefulWidget {
  final String label;
  final WidgetBuilder builder;
  final ValueChanged<bool> onOpen;
  final Widget child;

  const _Submenu({
    required this.label,
    required this.builder,
    required this.onOpen,
    required this.child,
  });

  @override
  State<_Submenu> createState() => _SubmenuState();
}

class _SubmenuState extends State<_Submenu> {
  /// A pointer that only crosses the row opens nothing, and one that cuts the
  /// corner on its way to the panel does not lose it.
  static const Duration _opens = Duration(milliseconds: 120);
  static const Duration _closes = Duration(milliseconds: 260);

  final MenuController _controller = MenuController();
  final FocusNode _panel = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
  );
  final FocusNode _row = FocusNode(canRequestFocus: false, skipTraversal: true);
  Timer? _timer;

  void _enter() {
    _timer?.cancel();
    if (_controller.isOpen || !MenuCardState.of(context).hasRoomBeside) return;
    _timer = Timer(_opens, _show);
  }

  void _leave() {
    _timer?.cancel();
    _timer = Timer(_closes, () {
      if (mounted) _controller.close();
    });
  }

  void _show() {
    if (!mounted) return;
    final card = MenuCardState.of(context);
    card.hasRoomBeside
        ? _controller.open()
        : card.turn(widget.label, widget.builder);
  }

  KeyEventResult _onRowKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }
    _show();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.isOpen) return;
      _panel.traversalDescendants.firstOrNull?.requestFocus();
    });
    return KeyEventResult.handled;
  }

  KeyEventResult _onPanelKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.arrowLeft) {
      return KeyEventResult.ignored;
    }
    _controller.close();
    _row.traversalDescendants.firstOrNull?.requestFocus();
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _panel.dispose();
    _row.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MenuAnchor(
    controller: _controller,
    clipBehavior: Clip.none,
    style: AppMenu.style.copyWith(alignment: AlignmentDirectional.topEnd),
    // The two cards stand a hair apart, and the first row beside this one.
    alignmentOffset: const Offset(
      FlumaelTokens.menuInset + FlumaelTokens.segmentGap - AppMenu.edgeMargin,
      -FlumaelTokens.menuInset - AppMenu.edgeMargin,
    ),
    onOpen: () => widget.onOpen(true),
    onClose: () {
      if (mounted) widget.onOpen(false);
    },
    menuChildren: [
      MouseRegion(
        onEnter: (_) => _enter(),
        onExit: (_) => _leave(),
        child: Focus(
          focusNode: _panel,
          onKeyEvent: _onPanelKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: AppMenu.buildChildren(
              context: context,
              children: [Builder(builder: widget.builder)],
            ),
          ),
        ),
      ),
    ],
    builder: (context, _, _) => MouseRegion(
      onEnter: (_) => _enter(),
      onExit: (_) => _leave(),
      child: Focus(focusNode: _row, onKeyEvent: _onRowKey, child: widget.child),
    ),
  );
}

/// Where an item stands in its group, for its corners: a group ends round
/// where the panel does.
class MenuItemPlace extends InheritedWidget {
  final RowPlace place;

  const MenuItemPlace({super.key, required this.place, required super.child});

  static BorderRadius cornersOf(BuildContext context) {
    final place =
        context.dependOnInheritedWidgetOfExactType<MenuItemPlace>()?.place ??
        RowPlace.middle;
    Radius r(bool outer) =>
        Radius.circular(outer ? FlumaelShape.m : FlumaelTokens.radiusMenuItem);
    return BorderRadius.vertical(
      top: r(place.isFirst),
      bottom: r(place.isLast),
    );
  }

  /// [items] with each one's place between the dividers around it.
  static List<Widget> group(List<Widget> items) {
    bool ends(int i) => i < 0 || i >= items.length || items[i] is! AppMenuItem;
    return [
      for (final (i, item) in items.indexed)
        item is! AppMenuItem
            ? item
            : MenuItemPlace(
                place: ends(i - 1)
                    ? (ends(i + 1) ? RowPlace.only : RowPlace.first)
                    : (ends(i + 1) ? RowPlace.last : RowPlace.middle),
                child: item,
              ),
    ];
  }

  @override
  bool updateShouldNotify(MenuItemPlace old) => old.place != place;
}

/// The hairline between two groups of items.
class AppMenuDivider extends StatelessWidget {
  const AppMenuDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    child: Divider(
      height: 1,
      thickness: 1,
      color: FlumaelTokens.of(context).line,
    ),
  );
}

/// What the choices under it are about, in a menu that sets more than one
/// thing (order and view).
class AppMenuLabel extends StatelessWidget {
  final String label;
  const AppMenuLabel(this.label, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Semantics(
      header: true,
      child: Text(
        label,
        style: FlumaelTokens.caption(color: FlumaelTokens.of(context).inkMuted),
      ),
    ),
  );
}
