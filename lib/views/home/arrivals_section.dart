import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/cover_morph.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/playing_album.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/home_section_state.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/library/library_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What was added last, each on a card in its cover's colour: to the server or,
/// where the Library is only what was chosen, to it.
class ArrivalsSection extends ConsumerWidget {
  const ArrivalsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = homeSectionLoading(ref, HomeSection.recentlyAdded);
    final items = arrivalItems(ref);
    final side = context.isWide ? 232.0 : 216.0;
    return SectionFrame(
      title: AppLocalizations.of(context).homeRecentlyAdded,
      all: const LibraryLink(
        tab: 'albums',
        sort: 'dateAdded',
        order: 'desc',
      ).location,
      rail: true,
      child: Rail(
        itemCount: loading ? 6 : items.length,
        itemExtent: side,
        height: ArrivalCard.heightFor(context, side),
        gap: FlumaelTokens.inlineGap,
        itemBuilder: (context, i) => loading
            ? const LoadingBlock(radius: FlumaelShape.xl)
            : ArrivalCard(key: ValueKey(items[i].id), entity: items[i]),
      ),
    );
  }
}

class ArrivalCard extends ConsumerWidget {
  final MediaEntity entity;

  const ArrivalCard({super.key, required this.entity});

  static const double _pad = FlumaelShape.xl - FlumaelShape.cover;
  static const double _end = 16;

  static double heightFor(BuildContext context, double width) =>
      width -
      _pad +
      CoverMetrics.textExtent(MediaQuery.textScalerOf(context)) +
      _end;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final artwork = entity.toArtworkRef(ref.watch(currentServerIdProvider));
    final artist = entity.type == MediaItemType.artist;
    return AppMenuRegion(
      contextMenuBuilder: (context) =>
          EntityMenu.buildItems(context: context, ref: ref, entity: entity),
      child: CoverScope.surface(
        artwork: artwork,
        child: Builder(
          builder: (context) {
            final t = FlumaelTokens.of(context);
            return Pressable(
              onTap: entity.type == MediaItemType.song
                  ? () => ref
                        .read(playerControllerProvider.notifier)
                        .playTrack(entity)
                  : () => openEntity(context, entity),
              shape: const ControlShape.rounded(FlumaelShape.xl),
              pressedScale: FlumaelTokens.pressLarge,
              fill: t.ground,
              overlayColor: t.ink,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(_pad, _pad, _pad, 0),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: MorphCover(
                        id: entity.id,
                        artwork: artwork,
                        circle: artist,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CommonImage(
                              artwork: artwork,
                              placeholderIcon: entityIcon(entity),
                              shape: artist
                                  ? BoxShape.circle
                                  : BoxShape.rectangle,
                              width: double.infinity,
                              height: double.infinity,
                            ),
                            if (entity.type == MediaItemType.album)
                              PlayingAlbumMark(
                                shown: watchPlayingAlbum(ref, entity),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: CoverMetrics.titleGap),
                  for (final (text, style) in [
                    (entity.name, CoverMetrics.title(t.ink)),
                    (
                      entitySubtitle(l10n, entity),
                      CoverMetrics.subtitle(t.inkMuted),
                    ),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _end),
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
