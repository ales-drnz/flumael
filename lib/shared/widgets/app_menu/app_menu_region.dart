import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A right click or a long press on [child] opens its menu at the point.
///
/// The keyboard and screen readers reach it too: the Menu key or Shift+F10
/// while the region (or a control inside it, like the row's own [Pressable])
/// has the focus, and a "More options" custom action.
///
/// [contextMenuBuilder] runs only while the menu is open. Every card, tile and
/// carousel item in the app wears one of these: building the menu in every
/// `build` would subscribe each of them to the full download state through
/// `EntityMenu`, and a download chunk would rebuild every visible row.
class AppMenuRegion extends StatefulWidget {
  const AppMenuRegion({
    super.key,
    required this.child,
    required this.contextMenuBuilder,
    this.longPress = true,
  });

  /// Off: a long press is the child's, which opens the menu with
  /// [AppMenuRegionState.openAt].
  final bool longPress;

  final Widget child;

  final List<Widget> Function(BuildContext context) contextMenuBuilder;

  @override
  State<AppMenuRegion> createState() => AppMenuRegionState();
}

class AppMenuRegionState extends State<AppMenuRegion> {
  final MenuController _controller = MenuController();
  Offset _tapPosition = Offset.zero;
  bool _armed = false;
  bool _fromKeyboard = false;

  void openAt(Offset global) =>
      _open((context.findRenderObject()! as RenderBox).globalToLocal(global));

  void _open(Offset position, {bool fromKeyboard = false}) {
    if (!context.mounted) return;
    setState(() {
      _tapPosition = position;
      _armed = true;
      _fromKeyboard = fromKeyboard;
    });

    // The anchor moves to the pressed point first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.open();
      }
    });
  }

  /// Opens from the keyboard, under the region's leading edge.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final isMenuKey =
        key == LogicalKeyboardKey.contextMenu ||
        (key == LogicalKeyboardKey.f10 &&
            HardwareKeyboard.instance.isShiftPressed);
    if (!isMenuKey) return KeyEventResult.ignored;
    _openAtRegion();
    return KeyEventResult.handled;
  }

  void _openAtRegion() {
    final box = context.findRenderObject() as RenderBox?;
    final size = box?.hasSize == true ? box!.size : Size.zero;
    // Under the region, a little in from its leading edge — as if it had
    // been right-clicked there.
    _open(Offset(16, size.height), fromKeyboard: true);
  }

  @override
  Widget build(BuildContext context) {
    return ControlActions(
      actions: {
        CustomSemanticsAction(
          label: AppLocalizations.of(context).menuMoreOptions,
        ): _openAtRegion,
      },
      child: Focus(
        // Not a stop of its own: it only hears the keys that bubble up
        // from whatever inside the region has the focus.
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: GestureDetector(
          onSecondaryTapDown: (details) => _open(details.localPosition),
          onLongPressStart: widget.longPress
              ? (details) => _open(details.localPosition)
              : null,
          behavior: HitTestBehavior.translucent,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              widget.child,
              // Invisible point anchor at the pressed point.
              Positioned(
                left: _tapPosition.dx,
                top: _tapPosition.dy,
                child: AppMenu.bounded(
                  builder: (context, reserved) => MenuAnchor(
                    controller: _controller,
                    // Over the panes beside the page: a submenu needs the room.
                    useRootOverlay: true,
                    alignmentOffset: AppMenu.pointOffset,
                    consumeOutsideTap: true,
                    reservedPadding: reserved,
                    style: AppMenu.style,
                    clipBehavior: Clip.none,
                    onClose: () {
                      if (mounted) setState(() => _armed = false);
                    },
                    menuChildren: _armed
                        ? AppMenu.buildChildren(
                            context: context,
                            focusFirst: _fromKeyboard,
                            from:
                                (this.context.findRenderObject()! as RenderBox)
                                    .localToGlobal(_tapPosition),
                            children: widget.contextMenuBuilder(context),
                          )
                        : const [],
                    child: const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
