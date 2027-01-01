import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/widgets/flumael/field_decoration.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The user's name as the title of their page, with a pencil: a tap turns it
/// into a box to write in, in the same place. Enter, the tick or a tap
/// elsewhere keeps what was written; Escape does not.
class NameEditor extends ConsumerStatefulWidget {
  final TitleRole role;

  const NameEditor({super.key, required this.role});

  @override
  ConsumerState<NameEditor> createState() => _NameEditorState();
}

class _NameEditorState extends ConsumerState<NameEditor> {
  final TextEditingController _text = TextEditingController();
  late final FocusNode _focus = FocusNode()..addListener(_onFocus);

  /// Held from the start: `ref` may not be used in [dispose].
  late final RoomSettingsController _settings = ref.read(
    roomSettingsControllerProvider.notifier,
  );
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _settings;
  }

  void _start() {
    final name = ref.read(roomSettingsControllerProvider).displayName;
    _text.value = TextEditingValue(
      text: name,
      selection: TextSelection(baseOffset: 0, extentOffset: name.length),
    );
    setState(() => _editing = true);
  }

  void _onFocus() {
    if (!_focus.hasFocus) _keep();
  }

  void _keep() {
    if (!_editing) return;
    setState(() => _editing = false);
    unawaited(_settings.setDisplayName(_text.text));
  }

  void _cancel() => setState(() => _editing = false);

  @override
  void dispose() {
    // A name typed and the page left counts, once the tree is built: no
    // provider may change while it is.
    if (_editing) {
      final name = _text.text;
      scheduleMicrotask(() => unawaited(_settings.setDisplayName(name)));
    }
    _focus
      ..removeListener(_onFocus)
      ..dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _editing ? _box(context) : _title(context);

  Widget _title(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final name = ref.watch(
      roomSettingsControllerProvider.select((s) => s.displayName),
    );
    return Semantics(
      header: true,
      child: Pressable(
        key: const ValueKey('profile_name'),
        semanticLabel: '$name, ${AppLocalizations.of(context).profileNameEdit}',
        shape: const ControlShape.rounded(FlumaelShape.m),
        outset: const EdgeInsets.symmetric(horizontal: 8),
        overlayColor: t.onSurface,
        onTap: _start,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: TitleText(name, role: widget.role, maxLines: 2)),
            const SizedBox(width: FlumaelTokens.inlineGap),
            Icon(AppIcons.edit, size: 20, color: t.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  Widget _box(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
      child: Container(
        constraints: const BoxConstraints(
          minHeight: FlumaelTokens.controlL,
          maxWidth: 480,
        ),
        // With the line round it, the tick is 4 from every side.
        padding: const EdgeInsetsDirectional.only(end: 2),
        decoration: BoxDecoration(
          color: t.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(FlumaelTokens.radiusControl),
          border: Border.all(color: t.primary, width: 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: MergeSemantics(
                child: Semantics(
                  label: l10n.roomDisplayName,
                  child: TextField(
                    key: const ValueKey('profile_name_field'),
                    controller: _text,
                    focusNode: _focus,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [LengthLimitingTextInputFormatter(40)],
                    onSubmitted: (_) => _keep(),
                    onTapOutside: (_) => _keep(),
                    cursorColor: t.primary,
                    style: TitleRole.headline.style(context),
                    decoration: boxedField(
                      context,
                      style: TitleRole.headline.style(context),
                      height: FlumaelTokens.controlL - 2 * 2,
                      start: 16,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: FlumaelTokens.inlineGap),
            // Inside the field's region, or a tap on it would count outside.
            TextFieldTapRegion(
              child: FlumaelIconButton(
                key: const ValueKey('profile_name_keep'),
                icon: AppIcons.check,
                tooltip: l10n.commonSave,
                onTap: _keep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
