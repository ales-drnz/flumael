import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/message_place.dart';
import 'package:material_ui/material_ui.dart';

/// Says that something was done, over the page or the open player. The newest
/// is the one read: it takes the place of the one before, and never waits
/// behind it.
///
/// [messenger] is taken before the first wait, and is null outside a page.
/// [onUndo] takes back what was done, or does what [action] says, and must
/// not need the widget it was asked from. The shell says where a message stands ([MessagePlace]);
/// [margin] is for what it cannot know, a list in the player: such a one
/// stays where it was said.
void showAppMessage(
  ScaffoldMessengerState? messenger,
  String text, {
  VoidCallback? onUndo,
  String? action,
  EdgeInsets? margin,
  Duration? duration,
}) {
  if (messenger == null || !messenger.mounted) return;
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: margin == null ? MessagePart(child: Text(text)) : Text(text),
        margin: margin,
        duration: duration ?? Duration(seconds: onUndo == null ? 4 : 6),
        // Material keeps one with a button until it is pressed.
        persist: false,
        action: onUndo == null
            ? null
            : _Undo(
                label:
                    action ?? AppLocalizations.of(messenger.context).commonUndo,
                onPressed: onUndo,
                moves: margin == null,
              ),
      ),
    );
}

/// Material's button of a message, which fades with it where it [moves].
class _Undo extends SnackBarAction {
  final bool moves;

  const _Undo({
    required super.label,
    required super.onPressed,
    required this.moves,
  });

  @override
  State<SnackBarAction> createState() => _UndoState();
}

class _UndoState extends State<SnackBarAction> {
  @override
  Widget build(BuildContext context) {
    final undo = widget as _Undo;
    final button = SnackBarAction(label: undo.label, onPressed: undo.onPressed);
    return undo.moves ? MessagePart(child: button) : button;
  }
}
