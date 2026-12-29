import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/search_pill.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A sheet to pick something of the library from: a field, and what
/// matches it.
class PickerBody extends StatelessWidget {
  final String title;
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool loading;
  final List<MediaEntity> items;

  /// Said where the list would be when there is nothing in it.
  final String empty;

  /// Reads the list again, where it could not be read: [empty] says so.
  final VoidCallback? onRetry;

  /// Under the list: what just went wrong with one of them.
  final Widget? note;
  final void Function(MediaEntity entity) onPick;
  final Widget Function(MediaEntity entity)? trailing;
  final List<Widget> actions;

  const PickerBody({
    super.key,
    required this.title,
    required this.hint,
    required this.controller,
    required this.onChanged,
    this.loading = false,
    required this.items,
    required this.empty,
    this.onRetry,
    this.note,
    required this.onPick,
    this.trailing,
    this.actions = const [],
  });

  static const double _listHeight = 340;

  @override
  Widget build(BuildContext context) => FlumaelSheetBody(
    title: title,
    body: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchPill(
          controller: controller,
          hint: hint,
          autofocus: true,
          onChanged: onChanged,
        ),
        const SizedBox(height: FlumaelTokens.controlGap),
        SizedBox(
          height: _listHeight,
          child: loading
              ? const SingleChildScrollView(
                  physics: NeverScrollableScrollPhysics(),
                  child: PageInset(inset: 0, child: LoadingSegments(count: 5)),
                )
              : items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: FlumaelTokens.itemGap,
                    children: [
                      Text(
                        empty,
                        textAlign: TextAlign.center,
                        style: FlumaelTokens.body(
                          color: FlumaelTokens.of(context).inkMuted,
                        ),
                      ),
                      if (onRetry != null)
                        FlumaelButton(
                          label: AppLocalizations.of(context).commonTryAgain,
                          style: FlumaelButtonStyle.soft,
                          onTap: onRetry,
                        ),
                    ],
                  ),
                )
              : PageInset(
                  inset: 0,
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: items.length,
                    itemBuilder: (context, i) => EntityRow(
                      key: ValueKey(items[i].id),
                      entity: items[i],
                      place: RowPlace.of(i, items.length),
                      onTap: () => onPick(items[i]),
                      trailing: trailing?.call(items[i]),
                      menu: false,
                    ),
                  ),
                ),
        ),
        if (note != null) ...[
          const SizedBox(height: FlumaelTokens.controlGap),
          note!,
        ],
      ],
    ),
    actions: actions,
  );
}
