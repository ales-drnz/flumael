import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Copies [text], and says so where it was pressed: for two seconds it is a
/// tick and "Copied", as wide as before.
class CopyButton extends StatefulWidget {
  /// What it copies, in words; the tooltip of a glyph alone.
  final String label;

  /// Null leaves the word alone.
  final IconData? icon;

  /// Its glyph alone, in a circle.
  final bool glyph;

  /// Null where there is nothing to copy yet, and so is an answer of null.
  final FutureOr<String?> Function()? text;
  final FlumaelButtonStyle? style;
  final ControlSize size;
  final bool expand;

  const CopyButton({
    super.key,
    required this.label,
    required this.text,
    this.icon = AppIcons.content_copy,
    this.style,
    this.size = ControlSize.m,
    this.expand = false,
  }) : glyph = false;

  const CopyButton.glyph({
    super.key,
    required this.label,
    required this.text,
    this.style,
  }) : icon = AppIcons.content_copy,
       size = ControlSize.m,
       expand = false,
       glyph = true;

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  static const _said = Duration(seconds: 2);

  /// Runs while it says that it was copied.
  Timer? _back;

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final text = await widget.text!();
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _back?.cancel();
    setState(() => _back = Timer(_said, () => setState(() => _back = null)));
    // The button is not read again for having another word.
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        AppLocalizations.of(context).commonCopied,
        Directionality.of(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copied = AppLocalizations.of(context).commonCopied;
    final done = _back != null;
    final onTap = widget.text == null ? null : () => unawaited(_copy());
    if (widget.glyph) {
      return FlumaelIconButton(
        icon: done ? AppIcons.check : AppIcons.content_copy,
        style: widget.style,
        tooltip: done ? copied : widget.label,
        onTap: onTap,
      );
    }
    return FlumaelButton(
      icon: done && widget.icon != null ? AppIcons.check : widget.icon,
      label: done ? copied : widget.label,
      otherLabel: done ? widget.label : copied,
      style: widget.style ?? FlumaelButtonStyle.primary,
      size: widget.size,
      expand: widget.expand,
      onTap: onTap,
    );
  }
}
