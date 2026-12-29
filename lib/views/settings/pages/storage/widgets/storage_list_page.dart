import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/storage/open_folder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What one server keeps on the device, item by item: the frame the
/// downloads and the covers share, with their two actions in the title.
class StorageListPage<T> extends StatelessWidget {
  final String title;
  final AsyncValue<List<T>> items;
  final Future<void> Function() onRefresh;
  final String openFolderTooltip;
  final VoidCallback onOpenFolder;
  final String deleteTooltip;
  final VoidCallback onDelete;
  final PageMessage empty;

  /// The items as a sliver.
  final Widget Function(List<T> items) builder;

  const StorageListPage({
    super.key,
    required this.title,
    required this.items,
    required this.onRefresh,
    required this.openFolderTooltip,
    required this.onOpenFolder,
    required this.deleteTooltip,
    required this.onDelete,
    required this.empty,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final list = items.value;
    final any = list != null && list.isNotEmpty;
    return Scaffold(
      body: PageScroll(
        onRefresh: onRefresh,
        slivers: [
          PageSliver(
            child: PageTitle(
              title,
              actions: [
                if (canOpenFolders)
                  FlumaelIconButton(
                    icon: AppIcons.folder_open,
                    tooltip: openFolderTooltip,
                    onTap: any ? onOpenFolder : null,
                  ),
                FlumaelIconButton(
                  icon: AppIcons.delete,
                  tooltip: deleteTooltip,
                  color: any ? FlumaelTokens.of(context).danger : null,
                  onTap: any ? onDelete : null,
                ),
              ],
            ),
          ),
          if (list == null && items.hasError)
            SliverPageMessage(
              child: PageMessage(
                icon: AppIcons.error,
                title: l10n.commonAnErrorOccurred,
                error: items.error,
                onAction: onRefresh,
              ),
            )
          else if (list == null)
            const SliverLoadingRows()
          else if (list.isEmpty)
            SliverPageMessage(child: empty)
          else
            builder(list),
        ],
      ),
    );
  }
}
