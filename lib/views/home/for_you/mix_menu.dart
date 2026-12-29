import 'dart:async';

import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What can be done with a mix without opening it, but for what stands
/// [beside] the menu. A mix is no item of the server: nothing to favourite,
/// rename or link to.
List<Widget> mixMenuItems(
  BuildContext context,
  WidgetRef ref,
  ForYouMixResult mix, {
  Set<BesideMenu> beside = const {},
}) {
  final l10n = AppLocalizations.of(context);
  final player = ref.read(playerControllerProvider.notifier);
  final from = QueueSource.mix(id: mix.id, name: mix.title);
  final messenger = ScaffoldMessenger.maybeOf(context);
  // A guest of a room is refused, and told so.
  final refused = ref.read(roomGuestProvider) != null;
  Future<void> queue(Future<void> added, String done) async {
    try {
      await added;
      if (refused) return;
      showAppMessage(messenger, done);
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'for-you', context: 'queue a mix');
      if (context.mounted) {
        await ErrorDialog.failure(context, l10n.menuQueueFailed, e);
      }
    }
  }

  return [
    if (!beside.contains(BesideMenu.play))
      AppMenuItem(
        icon: AppIcons.play_arrow,
        label: l10n.play,
        onPressed: () => unawaited(player.playAlbum(mix.tracks, from: from)),
      ),
    if (!beside.contains(BesideMenu.shuffle))
      AppMenuItem(
        icon: AppIcons.shuffle,
        label: l10n.commonShuffle,
        onPressed: () => unawaited(player.shufflePlay(mix.tracks, from: from)),
      ),
    AppMenuItem(
      icon: AppIcons.playlist_play,
      label: l10n.menuPlayNext,
      onPressed: () => unawaited(
        queue(
          player.playAllNext(mix.tracks),
          l10n.menuQueuedNext(mix.tracks.length),
        ),
      ),
    ),
    AppMenuItem(
      icon: AppIcons.queue_music,
      label: l10n.menuPlayLast,
      onPressed: () => unawaited(
        queue(
          player.addAllToQueue(mix.tracks),
          l10n.menuQueuedLast(mix.tracks.length),
        ),
      ),
    ),
  ];
}
