import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the page of [item] says when it is pinned and the server answered that
/// it has it no more, with the way to unpin it; null otherwise. A server that
/// could not be asked says nothing of it.
Widget? watchPinGone(
  BuildContext context,
  WidgetRef ref,
  MediaEntity item,
  AsyncValue<MediaEntity?> server,
) {
  final gone =
      server.hasValue &&
      server.value == null &&
      !server.isLoading &&
      !server.hasError &&
      watchHostLibrary(context, ref) == null &&
      ref.watch(
        pinsProvider.select((p) => p?.any((p) => p.id == item.id) ?? false),
      );
  if (!gone) return null;
  final l10n = AppLocalizations.of(context);
  return SliverPageMessage(
    child: PageMessage(
      icon: AppIcons.keep_off,
      title: item.type == MediaItemType.album
          ? l10n.pinnedGoneAlbum
          : l10n.pinnedGonePlaylist,
      message: l10n.pinnedGoneMessage,
      actionLabel: l10n.unpinItem,
      onAction: () {
        unawaited(ref.read(pinsProvider.notifier).unpin(item.id));
        unawaited(Navigator.of(context).maybePop());
      },
    ),
  );
}
