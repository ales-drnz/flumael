import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where only what was chosen is shown, and nothing is yet.
PageMessage nothingChosen(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  return PageMessage(
    icon: AppIcons.library_music,
    title: l10n.collectionEmptyTitle,
    message: l10n.collectionEmptyBody,
    actionLabel: l10n.navSearch,
    onAction: () => ref
        .read(globalSearchProvider.notifier)
        .open(write: !context.isPhoneWindow),
  );
}
