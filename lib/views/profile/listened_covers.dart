import 'package:flumael/infrastructure/models/listening_stats.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/profile/page_column.dart';
import 'package:flumael/views/profile/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The artists, or the albums, listened to longest: five across the page,
/// each with its time, and a row that scrolls where five would be too
/// small. One the server does not have any more is left out, and the whole
/// section with the last of them.
class ListenedCovers extends ConsumerWidget {
  final MediaItemType kind;
  final List<ListenedItem> items;

  const ListenedCovers({super.key, required this.kind, required this.items});

  static const int _across = 5;

  /// The room from which they stand side by side.
  static const double _wide = 520;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final artists = kind == MediaItemType.artist;
    final cards = [
      for (final item in items)
        switch (ref.watch(ownItemProvider(item.id))) {
          AsyncValue(:final value, hasValue: true) =>
            value == null
                ? null
                : _Listened(
                    key: ValueKey(item.id),
                    entity: value,
                    time: item.time,
                  ),
          AsyncValue(isLoading: true) => LoadingCover(circle: artists),
          _ => null,
        },
    ].nonNulls.toList();
    if (cards.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: FlumaelTokens.sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageColumn(
            child: SectionHeader(
              artists ? l10n.profileTopArtists : l10n.profileTopAlbums,
            ),
          ),
          const SizedBox(height: FlumaelTokens.titleGap),
          LayoutBuilder(
            builder: (context, c) {
              final room = c.maxWidth - 2 * PageInset.of(context);
              final text = CoverMetrics.textExtent(
                MediaQuery.textScalerOf(context),
              );
              final side = room >= _wide
                  ? (room - CoverMetrics.gap * (_across - 1)) / _across
                  : CoverRail.sideFor(room) * (artists ? 0.8 : 1);
              return Rail(
                itemCount: cards.length,
                itemExtent: side,
                height: side + text,
                itemBuilder: (context, i) => cards[i],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Listened extends ConsumerWidget {
  final MediaEntity entity;
  final Duration time;

  const _Listened({super.key, required this.entity, required this.time});

  /// Its page. While a room host's library is browsed the app goes back to
  /// the user's own first: the page would ask the host for this id.
  void _open(BuildContext context, WidgetRef ref) {
    if (ref.read(activeRoomLibraryProvider) == null) {
      openEntity(context, entity);
      return;
    }
    ref.read(roomLibraryModeProvider.notifier).select(LibrarySource.own);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) openEntity(context, entity);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final artist = entity.type == MediaItemType.artist;
    final align = artist ? TextAlign.center : TextAlign.start;
    return AppMenuRegion(
      contextMenuBuilder: (context) =>
          EntityMenu.buildItems(context: context, ref: ref, entity: entity),
      child: Pressable(
        onTap: () => _open(context, ref),
        pressedScale: FlumaelTokens.pressLarge,
        builder: (context, states) => Column(
          crossAxisAlignment: artist
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Builder(
                builder: (context) {
                  final cover = CommonImage(
                    artwork: entity.toArtworkRef(
                      ref.watch(ownServerIdProvider),
                    ),
                    placeholderIcon: entityIcon(entity),
                    shape: artist ? BoxShape.circle : BoxShape.rectangle,
                    width: double.infinity,
                    height: double.infinity,
                  );
                  return CoverHover(
                    shape: artist
                        ? const ControlShape.pill()
                        : const ControlShape.rounded(FlumaelShape.cover),
                    active: states.hovered || states.pressed,
                    child: cover,
                  );
                },
              ),
            ),
            const SizedBox(height: CoverMetrics.titleGap),
            Text(
              entity.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: align,
              style: CoverMetrics.title(t.ink),
            ),
            Text(
              detailDurationLabel(AppLocalizations.of(context), time),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: align,
              style: CoverMetrics.subtitle(t.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}
