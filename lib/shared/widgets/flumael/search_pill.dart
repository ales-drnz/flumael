import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The field that searches what is under it, in a sheet: the app's search
/// field in the small.
class SearchPill extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  /// The keyboard comes up with it.
  final bool autofocus;

  const SearchPill({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: FlumaelTokens.controlL),
      padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
      decoration: ShapeDecoration(
        color: t.surfaceContainerHighest,
        shape: const StadiumBorder(),
      ),
      child: Row(
        children: [
          Icon(AppIcons.search, size: 24, color: t.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              label: hint,
              child: TextField(
                controller: controller,
                autofocus: autofocus,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.search,
                onChanged: onChanged,
                cursorColor: t.ink,
                style: FlumaelTokens.bodyL(color: t.ink),
                decoration: InputDecoration.collapsed(
                  hintText: hint,
                  hintStyle: FlumaelTokens.bodyL(color: t.inkMuted),
                ),
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox(width: 12)
                : FlumaelIconButton(
                    icon: AppIcons.close,
                    tooltip: AppLocalizations.of(context).commonClear,
                    onTap: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
