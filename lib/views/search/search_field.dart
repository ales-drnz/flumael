import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/field_decoration.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flumael/views/search/recent_searches.dart';
import 'package:flumael/views/search/search_results_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the search looks in, as the field's placeholder: the library, or in
/// a listening room the host's.
abstract final class SearchHint {
  static TextStyle style(Color color, {required bool dense}) => dense
      ? FlumaelTokens.text(14, color: color)
      : FlumaelTokens.bodyL(color: color);

  static String of(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final host = ref.watch(
      activeRoomLibraryProvider.select((b) => b?.hostName),
    );
    return host == null ? l10n.navSearch : l10n.roomSearchFrom(host);
  }
}

/// The search field, in the bar while the search is open, or [dense] over the
/// sidebar's places and as tall as their dock. Its × closes the search; in a phone's dock, where the way back is
/// beside it, it only takes away what was typed and the keyboard.
class SearchField extends ConsumerStatefulWidget {
  final bool dense;

  /// In a phone's dock, whose pill and glyph are its own: only the words and
  /// the ×.
  final bool bare;

  const SearchField({super.key, this.dense = false, this.bare = false});

  static const double height = 48;

  @override
  ConsumerState<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<SearchField> {
  late final TextEditingController _controller;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(globalSearchProvider).query,
    );
    // A desktop text field selects its whole text when it gains focus, so
    // the next key would replace what was typed to open the search.
    _focus.addListener(() {
      if (!_focus.hasFocus) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _caretToEnd();
      });
    });
    _takeFocus();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _caretToEnd() => _controller.selection = TextSelection.collapsed(
    offset: _controller.text.length,
  );

  void _takeFocus() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && ref.read(globalSearchProvider).write) _focus.requestFocus();
  });

  /// The on-screen keyboard's search key puts the keyboard away, so the
  /// results it covers can be seen. Enter on a hardware keyboard (held down
  /// as the field submits) opens, or plays, the best match.
  void _submit() {
    ref.read(recentSearchesProvider.notifier).add(_controller.text);
    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    if (pressed.contains(LogicalKeyboardKey.enter) ||
        pressed.contains(LogicalKeyboardKey.numpadEnter)) {
      ref.read(searchResultsActionsProvider).openBest();
    } else {
      _focus.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(globalSearchProvider, (prev, next) {
      // A suggestion, or the search opened again with a key.
      if (next.open && next.query != _controller.text) {
        _controller.text = next.query;
        _caretToEnd();
      }
      if (next.open && next.openCount != prev?.openCount) _takeFocus();
    });
    final t = FlumaelTokens.of(context);
    final search = ref.read(globalSearchProvider.notifier);
    final dense = widget.dense;
    final bare = widget.bare;
    final field = Container(
      height: bare
          ? null
          : dense
          ? DockPill.height
          : SearchField.height,
      padding: bare
          ? EdgeInsets.zero
          : EdgeInsetsDirectional.only(end: dense ? 12 : 4),
      decoration: bare
          ? null
          : ShapeDecoration(
              color: dense ? t.surfaceContainerHigh : t.surfaceContainerHighest,
              shape: const StadiumBorder(),
            ),
      child: Row(
        children: [
          Expanded(
            // Sees ↓ before the field's own shortcuts, which would move the
            // caret to the end. Never focused itself.
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (node, event) =>
                  event is! KeyUpEvent &&
                      event.logicalKey == LogicalKeyboardKey.arrowDown &&
                      ref.read(searchResultsActionsProvider).focusResults()
                  ? KeyEventResult.handled
                  : KeyEventResult.ignored,
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                // Names of artists are in no keyboard's dictionary.
                autocorrect: false,
                enableSuggestions: false,
                onChanged: search.setQuery,
                onSubmitted: (_) => _submit(),
                // Keep the keyboard: Enter on a song plays it and the search
                // stays open for the next one.
                onEditingComplete: () {},
                textInputAction: TextInputAction.search,
                cursorColor: t.ink,
                style: SearchHint.style(t.ink, dense: dense),
                decoration: bare
                    ? InputDecoration.collapsed(
                        hintText: SearchHint.of(context, ref),
                        hintStyle: SearchHint.style(t.inkMuted, dense: dense),
                      )
                    : boxedField(
                        context,
                        style: SearchHint.style(t.ink, dense: dense),
                        height: dense ? DockPill.height : SearchField.height,
                        hint: SearchHint.of(context, ref),
                        hintColor: t.inkMuted,
                        start: 16,
                        leading: Padding(
                          padding: const EdgeInsetsDirectional.only(end: 12),
                          child: Icon(AppIcons.search, size: 24, color: t.ink),
                        ),
                      ),
              ),
            ),
          ),
          if (bare)
            ListenableBuilder(
              listenable: Listenable.merge([_focus, _controller]),
              builder: (context, child) =>
                  _focus.hasFocus || _controller.text.isNotEmpty
                  ? child!
                  : const SizedBox.shrink(),
              child: FlumaelIconButton(
                icon: AppIcons.close,
                size: FlumaelTokens.controlL,
                tooltip: AppLocalizations.of(context).commonClear,
                onTap: () {
                  _focus.unfocus();
                  _controller.clear();
                  search.setQuery('');
                },
              ),
            )
          else
            FlumaelIconButton(
              icon: AppIcons.close,
              size: dense ? 32 : FlumaelTokens.controlM,
              tooltip: AppLocalizations.of(context).commonClose,
              onTap: search.close,
            ),
        ],
      ),
    );
    // All of a dock's pill, not the line of the words alone.
    return bare
        ? GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onTap: _focus.requestFocus,
            child: field,
          )
        : field;
  }
}
