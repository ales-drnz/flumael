import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/panel_arrival.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

export 'package:flumael/shared/widgets/app_menu/menu_items.dart';

/// Every menu of the app. The items ([AppMenuItem], [AppMenuDivider],
/// [AppMenuLabel]) and the surface are the same everywhere, on a phone too: a
/// small panel at the pointer or the finger, or under its button.
abstract final class AppMenu {
  /// The style handed to every [MenuAnchor].
  ///
  /// Every visible property is off: the panel is the one built in
  /// [buildChildren], and Material's own would show behind it.
  static const MenuStyle style = MenuStyle(
    padding: WidgetStatePropertyAll(EdgeInsets.zero),
    elevation: WidgetStatePropertyAll(0),
    backgroundColor: WidgetStatePropertyAll(Colors.transparent),
    shadowColor: WidgetStatePropertyAll(Colors.transparent),
    surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
    // Transparent, it would only clip, and the panel inside owns the corners.
    shape: WidgetStatePropertyAll(RoundedRectangleBorder()),
  );

  static final List<_ClosesOnBackState> _open = [];

  /// Whether a menu is open, wherever it stands: what goes back is it.
  static bool get isOpen => _open.isNotEmpty;

  /// Closes the last one opened; false if there is none.
  static bool closeOpen() {
    if (_open.isEmpty) return false;
    _open.last.close();
    return true;
  }

  static const double minWidth = 224;
  static const double maxWidth = 320;

  /// The panel [children] stand in, lifted off the page.
  ///
  /// [focusFirst]: the menu was opened from the keyboard, so its first row
  /// takes the focus. [from]: the point of the window it opens out of.
  static List<Widget> buildChildren({
    required BuildContext context,
    required List<Widget> children,
    bool focusFirst = false,
    Offset? from,
  }) {
    final t = FlumaelTokens.of(context);
    return [
      _FocusFirstFromKeyboard(
        enabled: focusFirst,
        // A transparent margin around the card, part of what Material lays
        // out and keeps on screen — so the card itself stays [edgeMargin]
        // inside. Anchors compensate with [dropOffset] / [pointOffset].
        child: Padding(
          padding: const EdgeInsets.all(edgeMargin),
          child: PanelArrival(
            from: from,
            child: _ClosesOnBack(
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: minWidth,
                  maxWidth: maxWidth,
                ),
                padding: const EdgeInsets.all(FlumaelTokens.menuInset),
                decoration: BoxDecoration(
                  color: t.raised,
                  borderRadius: BorderRadius.circular(FlumaelTokens.radiusMenu),
                  boxShadow: FlumaelTokens.floating,
                ),
                child: IntrinsicWidth(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: FlumaelTokens.segmentGap,
                    children: MenuItemPlace.group(children),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  /// How far an open menu's card stays from the edges of the area it may
  /// use. Material keeps a menu on screen but lets it touch the edge; the
  /// card carries this margin as transparent padding ([buildChildren]).
  static const double edgeMargin = 8;

  /// `alignmentOffset` for a menu dropping from a button: the card's top
  /// left 8 pt under the button's bottom left, once the margin is taken off.
  static const Offset dropOffset = Offset(-edgeMargin, 0);

  /// `alignmentOffset` for a menu opening at a point (a right click): the
  /// card's corner at the point.
  static const Offset pointOffset = Offset(-edgeMargin, -edgeMargin);

  /// Hands [builder] the `reservedPadding` for a [MenuAnchor]: the system's
  /// insets and the keyboard's, so a long menu scrolls instead of running
  /// under them.
  static Widget bounded({
    required Widget Function(BuildContext context, EdgeInsets reserved) builder,
  }) {
    return Builder(
      builder: (context) => builder(
        context,
        MediaQuery.paddingOf(context) + MediaQuery.viewInsetsOf(context),
      ),
    );
  }
}

/// A control that opens a menu: [builder] draws it and calls `toggle`.
///
/// [menuBuilder] runs only when the menu opens: a list row carries a menu
/// of ~15 items, and must not pay for it on every rebuild.
class MenuDrop extends StatefulWidget {
  final List<Widget> Function(BuildContext context) menuBuilder;
  final Widget Function(BuildContext context, VoidCallback toggle) builder;

  /// For a control that shows it is open.
  final ValueChanged<bool>? onOpenChanged;

  const MenuDrop({
    super.key,
    required this.menuBuilder,
    required this.builder,
    this.onOpenChanged,
  });

  @override
  State<MenuDrop> createState() => _MenuDropState();
}

class _MenuDropState extends State<MenuDrop> {
  final MenuController _controller = MenuController();
  bool _armed = false;
  bool _fromKeyboard = false;

  /// Where the pointer last went down on the control.
  Offset? _pointer;

  /// What the menu opens out of: the pointer, or the control's middle.
  Offset? get _from {
    final box = context.findRenderObject();
    return _fromKeyboard || _pointer == null
        ? box is RenderBox && box.hasSize
              ? box.localToGlobal(box.size.center(Offset.zero))
              : null
        : _pointer;
  }

  void _toggle() {
    if (_controller.isOpen) {
      _controller.close();
      return;
    }
    // Enter / Space on the focused control. A click does not focus it.
    final focus = FocusManager.instance.primaryFocus?.context;
    _fromKeyboard =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional &&
        focus != null &&
        focus.findAncestorStateOfType<_MenuDropState>() == this;
    // Build the items first, open on the next frame: opening with an empty
    // list would lay the panel out empty for one frame.
    setState(() => _armed = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.open();
      widget.onOpenChanged?.call(true);
    });
  }

  @override
  Widget build(BuildContext context) => AppMenu.bounded(
    builder: (context, reserved) => MenuAnchor(
      controller: _controller,
      useRootOverlay: true,
      // A finger that puts the menu away presses nothing under it.
      consumeOutsideTap: context.isPhoneWindow,
      alignmentOffset: AppMenu.dropOffset,
      reservedPadding: reserved,
      clipBehavior: Clip.none,
      style: AppMenu.style,
      onClose: () {
        if (!mounted) return;
        setState(() => _armed = false);
        widget.onOpenChanged?.call(false);
      },
      builder: (context, _, _) => Listener(
        onPointerDown: (e) => _pointer = e.position,
        child: widget.builder(context, _toggle),
      ),
      menuChildren: _armed
          ? AppMenu.buildChildren(
              context: context,
              focusFirst: _fromKeyboard,
              from: _from,
              children: widget.menuBuilder(context),
            )
          : const [],
    ),
  );
}

/// A glyph that opens a menu.
class MenuButton extends StatelessWidget {
  final IconData icon;
  final List<Widget> Function(BuildContext context) menuBuilder;
  final String? tooltip;

  const MenuButton({
    super.key,
    required this.icon,
    required this.menuBuilder,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) => MenuDrop(
    menuBuilder: menuBuilder,
    builder: (context, toggle) =>
        FlumaelIconButton(icon: icon, tooltip: tooltip, onTap: toggle),
  );
}

/// The system's way back closes the menu it stands in, and not the page under
/// it. It is there only while the menu is open.
class _ClosesOnBack extends StatefulWidget {
  final Widget child;

  const _ClosesOnBack({required this.child});

  @override
  State<_ClosesOnBack> createState() => _ClosesOnBackState();
}

class _ClosesOnBackState extends State<_ClosesOnBack> {
  void close() => MenuController.maybeOf(context)?.close();

  @override
  void initState() {
    super.initState();
    AppMenu._open.add(this);
  }

  @override
  void dispose() {
    AppMenu._open.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) close();
    },
    child: widget.child,
  );
}

/// Moves the focus to a menu's first row when the menu was opened from the
/// keyboard (Enter on a ⋯, the Menu key, Shift+F10) — otherwise the focus
/// stays on the anchor behind the panel and ↓ has nothing to move through.
/// A pointer-opened menu leaves the focus alone: a right click is a
/// "traditional" highlight mode too, so the mode alone cannot tell them
/// apart — the anchor says how it was opened.
class _FocusFirstFromKeyboard extends StatefulWidget {
  final bool enabled;
  final Widget child;
  const _FocusFirstFromKeyboard({required this.enabled, required this.child});

  @override
  State<_FocusFirstFromKeyboard> createState() =>
      _FocusFirstFromKeyboardState();
}

class _FocusFirstFromKeyboardState extends State<_FocusFirstFromKeyboard> {
  final FocusNode _node = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _node.traversalDescendants.firstOrNull?.requestFocus();
    });
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, child: widget.child);
}
