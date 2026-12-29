import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/home/for_you/mix_covers.dart';
import 'package:flumael/views/home/for_you/mix_menu.dart';
import 'package:flumael/views/home/for_you/stage_section.dart' show mixArtists;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One For You mix, in full.
///
/// It follows the feed by the mix's id: the feed can be rebuilt under an
/// open page, and the page shows what it holds now.
class MixPage extends ConsumerWidget {
  final String mixId;

  const MixPage({super.key, required this.mixId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mix = ref.watch(forYouMixByIdProvider(mixId));
    if (mix == null) {
      // It went with its day, or with its server.
      return Scaffold(
        body: PageScroll(
          slivers: [
            SliverPageMessage(
              child: PageMessage(
                icon: AppIcons.auto_awesome,
                title: l10n.forYouMixUnavailable,
                message: l10n.forYouMixUnavailableMessage,
                actionLabel: l10n.forYouBackHome,
                onAction: () => context.go('/'),
              ),
            ),
          ],
        ),
      );
    }
    final tracks = mix.tracks;
    final from = QueueSource.mix(id: mix.id, name: mix.title);
    final covers = mixCoverRefs(mix, ref.watch(ownServerIdProvider));
    // The server has no item for a mix: this one stands for it where an
    // entity is asked for.
    final entity = MediaEntity(
      id: 'for_you_${mix.id}',
      name: mix.title,
      type: MediaItemType.album,
      artist: mixArtists(l10n, mix),
      childCount: tracks.length,
    );
    return DetailPage(
      // Home's covers, in the place of any other page's one.
      artwork: LayoutBuilder(
        builder: (context, c) =>
            MixCovers(covers: covers, width: c.maxWidth, height: c.maxHeight),
      ),
      cover: covers.firstOrNull,
      title: mix.title,
      subtitle: DetailArtist(name: entity.artist),
      meta: detailMetaLine(
        l10n,
        tracks: tracks.length,
        duration: totalDuration(tracks),
      ),
      actions: [
        DetailPlayButton(tracks: tracks, from: from),
        DetailShuffleButton(tracks: tracks, from: from),
        // On a phone it is in the ⋯: the line is Play's.
        if (context.isWide)
          DetailDownloadButton(collection: entity, tracks: tracks),
      ],
      menu: Builder(
        builder: (context) => MenuDrop(
          menuBuilder: (_) => [
            ...mixMenuItems(
              context,
              ref,
              mix,
              beside: ButtonsBeside.of(context),
            ),
            if (tracks.isNotEmpty) ...[
              const AppMenuDivider(),
              // A mix is gone tomorrow; a playlist stays.
              AppMenuItem(
                icon: AppIcons.playlist_add,
                label: l10n.queueSaveAsPlaylist,
                onPressed: () =>
                    unawaited(_saveAsPlaylist(context, ref, mix.title, tracks)),
              ),
              if (!ButtonsBeside.of(context).contains(BesideMenu.download))
                ?CollectionDownload.read(
                  ref,
                  entity,
                  tracks,
                )?.item(context, ref),
            ],
          ],
          builder: (context, toggle) => DetailIconButton(
            icon: AppIcons.more_horiz,
            tooltip: l10n.menuMoreOptionsFor(mix.title),
            onTap: toggle,
          ),
        ),
      ),
      slivers: [
        if (mix.reason case final reason?)
          PageSliver(
            child: Padding(
              padding: const EdgeInsets.only(bottom: FlumaelTokens.titleGap),
              child: Text(
                reason,
                style: FlumaelTokens.bodyL(
                  color: FlumaelTokens.of(context).inkMuted,
                ),
              ),
            ),
          ),
        SliverList.builder(
          itemCount: tracks.length,
          itemBuilder: (context, i) => TrackRow(
            key: ValueKey(tracks[i].id),
            track: tracks[i],
            place: RowPlace.of(i, tracks.length),
            onTap: () => ref
                .read(playerControllerProvider.notifier)
                .playAlbum(tracks, initialIndex: i, from: from),
          ),
        ),
      ],
    );
  }
}

/// Asks for a name (the mix's title to start with) and creates a playlist
/// with the mix's tracks, in their order. The sheet stays open on a
/// failure and shows it under the field; the success is a snackbar.
Future<void> _saveAsPlaylist(
  BuildContext context,
  WidgetRef ref,
  String title,
  List<MediaEntity> tracks,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final name = await showTextInputSheet(
    context,
    title: l10n.queueSaveAsPlaylist,
    label: l10n.libraryPlaylistNameHint,
    initial: title,
    confirmLabel: l10n.commonCreate,
    validate: (name) => name.isEmpty ? '' : null,
    submit: (name) async {
      try {
        await ref
            .read(ownMusicServiceProvider)
            .createPlaylist(name, itemIds: [for (final t in tracks) t.id]);
        ref.read(libraryMutationSignalProvider.notifier).notify();
        return null;
      } catch (e, s) {
        ErrorReporter.report(
          e,
          s,
          source: 'for-you',
          context: 'save as playlist',
        );
        return l10n.libraryCreatePlaylistFailed;
      }
    },
  );
  if (name != null) {
    showAppMessage(messenger, l10n.forYouPlaylistSaved(name));
  }
}
