import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The app's text field: the label above, the field a filled box at least
/// [FlumaelTokens.controlXL] tall (it grows with the text size), a 2 pt
/// border while focused and a danger one with the error under it. An optional
/// button beside it (a folder picker) and help text below.
///
/// The label is read *with* the field ("Server address, text field"), not
/// as a separate line; the error is announced when it appears.
class FlumaelTextField extends StatefulWidget {
  final String label;

  /// The label stands over the field, unless a heading there says the same.
  final bool labelled;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? placeholder;
  final String? help;
  final String? error;
  final bool obscure;
  final bool readOnly;
  final bool enabled;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Widget? trailing;
  final Iterable<String>? autofillHints;

  const FlumaelTextField({
    super.key,
    required this.label,
    this.labelled = true,
    required this.controller,
    this.focusNode,
    this.placeholder,
    this.help,
    this.error,
    this.obscure = false,
    this.readOnly = false,
    this.enabled = true,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.trailing,
    this.autofillHints,
  });

  @override
  State<FlumaelTextField> createState() => _FlumaelTextFieldState();
}

class _FlumaelTextFieldState extends State<FlumaelTextField> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  late bool _hidden = widget.obscure;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final ring = widget.error != null
        ? t.danger
        : _focus.hasFocus
        ? t.primary
        : Colors.transparent;
    final ink = widget.enabled ? t.ink : t.inkDisabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Read with the field, below.
        if (widget.labelled) ...[
          ExcludeSemantics(
            child: Text(
              widget.label,
              style: FlumaelTokens.caption(color: t.inkMuted),
            ),
          ),
          const SizedBox(height: 6),
        ],
        Row(
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: FlumaelMotion.state,
                constraints: const BoxConstraints(
                  minHeight: FlumaelTokens.controlXL,
                ),
                // With the line round it, a button at the end is 8 from every side.
                padding: const EdgeInsets.only(left: 16, right: 6),
                decoration: BoxDecoration(
                  color: t.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(
                    FlumaelTokens.controlXL / 2,
                  ),
                  border: Border.all(color: ring, width: 2),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: MergeSemantics(
                        child: Semantics(
                          label: widget.label,
                          child: TextField(
                            controller: widget.controller,
                            focusNode: _focus,
                            enabled: widget.enabled,
                            obscureText: _hidden,
                            readOnly: widget.readOnly,
                            autofocus: widget.autofocus,
                            keyboardType: widget.keyboardType,
                            textInputAction: widget.textInputAction,
                            onSubmitted: widget.onSubmitted,
                            onChanged: widget.onChanged,
                            autofillHints: widget.autofillHints,
                            autocorrect: false,
                            enableSuggestions: !widget.obscure,
                            cursorColor: t.ink,
                            style: FlumaelTokens.bodyL(color: ink),
                            decoration: InputDecoration.collapsed(
                              hintText: widget.placeholder,
                              hintStyle: FlumaelTokens.bodyL(color: t.inkMuted),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (widget.obscure)
                      FlumaelIconButton(
                        tooltip: _hidden
                            ? l10n.settingsServersShowPassword
                            : l10n.settingsServersHidePassword,
                        onTap: widget.enabled
                            ? () => setState(() => _hidden = !_hidden)
                            : null,
                        icon: _hidden
                            ? AppIcons.visibility
                            : AppIcons.visibility_off,
                      ),
                  ],
                ),
              ),
            ),
            if (widget.trailing != null) ...[
              const SizedBox(width: 8),
              widget.trailing!,
            ],
          ],
        ),
        if (widget.error != null || widget.help != null) ...[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: widget.error != null,
            child: Text(
              widget.error ?? widget.help!,
              style: FlumaelTokens.caption(
                color: widget.error != null ? t.danger : t.inkMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
