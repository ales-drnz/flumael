import 'dart:async';

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/collection/moving_rail.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/shelf.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Albums and artists of the same server that are not in the collection,
/// under the reason they are here. One added stays, with a check, until the
/// shelf is made again; one set aside leaves.
class SuggestionShelf extends ConsumerWidget {
  final String title;
  final List<MediaEntity> items;

  const SuggestionShelf({super.key, required this.title, required this.items});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(collectionProvider.select((c) => c.setAside));
    final now = ref.read(collectionProvider);
    final collecting = ref.watch(collectingProvider);
    return ShelfScope(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
            child: ShelfHeader(title),
          ),
          const SizedBox(height: FlumaelTokens.titleGap),
          MovingRail(
            items: [
              for (final e in items)
                if (!now.isSetAside(e)) e,
            ],
            itemBuilder: (context, e) => CoverCard(
              key: ValueKey(e.id),
              entity: e,
              sign: SignShow.adding,
              // Where the Library is everything, nothing is let in or kept out.
              onSetAside: collecting ? () => setAside(context, ref, e) : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Takes [e] away from what is suggested, and offers it back.
void setAside(BuildContext context, WidgetRef ref, MediaEntity e) {
  final controller = ref.read(collectionProvider.notifier);
  unawaited(controller.setAside(e));
  showAppMessage(
    ScaffoldMessenger.maybeOf(context),
    AppLocalizations.of(context).collectionNotSuggested(e.name),
    onUndo: () => controller.suggestAgain(e),
  );
}

/// What stands under a page's list: it is built, and asks for what it shows,
/// only once the end of the list is near.
class SliverNearEnd extends StatefulWidget {
  final WidgetBuilder builder;

  const SliverNearEnd({super.key, required this.builder});

  @override
  State<SliverNearEnd> createState() => _SliverNearEndState();
}

class _SliverNearEndState extends State<SliverNearEnd> {
  bool _near = false;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, c) {
      _near = _near || c.remainingCacheExtent > 0;
      return SliverToBoxAdapter(child: _near ? widget.builder(context) : null);
    },
  );
}

/// The last shelf of an album's or an artist's page: nothing with fewer than
/// three to show.
class SliverSimilar extends StatelessWidget {
  final MediaEntity entity;

  const SliverSimilar({super.key, required this.entity});

  @override
  Widget build(BuildContext context) =>
      SliverNearEnd(builder: (context) => _Similar(entity: entity));
}

class _Similar extends ConsumerStatefulWidget {
  final MediaEntity entity;

  const _Similar({required this.entity});

  @override
  ConsumerState<_Similar> createState() => _SimilarState();
}

class _SimilarState extends ConsumerState<_Similar> {
  /// What was in when the page opened: one added here stays.
  late final Collection _before = ref.read(collectionProvider);

  @override
  Widget build(BuildContext context) {
    final entity = widget.entity;
    if (entity.name.isEmpty) return const SizedBox.shrink();
    final collecting = ref.watch(collectingProvider);
    final items = [
      for (final e
          in ref.watch(similarProvider(entity)).value ?? const <MediaEntity>[])
        if (!collecting || !_before.holds(e) && !_before.isSetAside(e)) e,
    ];
    return items.length < 3
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: FlumaelTokens.sectionGap),
            child: SuggestionShelf(
              title: AppLocalizations.of(
                context,
              ).collectionSimilarTo(entity.name),
              items: items,
            ),
          );
  }
}

/// The other albums of [album]'s artist, from the newest, under its songs.
class SliverOtherAlbums extends StatelessWidget {
  final MediaEntity album;

  const SliverOtherAlbums({super.key, required this.album});

  @override
  Widget build(BuildContext context) {
    final artist = album.artist;
    if (album.artistId == null ||
        artist == null ||
        artist.isEmpty ||
        artist == 'Unknown Artist' ||
        artist == 'Various Artists') {
      return const SliverToBoxAdapter();
    }
    return SliverNearEnd(
      builder: (context) => _OtherAlbums(album: album, artist: artist),
    );
  }
}

class _OtherAlbums extends ConsumerWidget {
  final MediaEntity album;
  final String artist;

  const _OtherAlbums({required this.album, required this.artist});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final items = [
      for (final a
          in ref.watch(albumsByArtistProvider(album.artistId!)).value ??
              const <MediaEntity>[])
        if (a.id != album.id) a,
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: FlumaelTokens.sectionGap),
      child: ShelfScope(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
              child: ShelfHeader(
                l10n.albumOthersOf(artist),
                action: l10n.commonAll,
                onAction: () => openEntity(
                  context,
                  MediaEntity(
                    id: album.artistId!,
                    name: artist,
                    type: MediaItemType.artist,
                  ),
                ),
              ),
            ),
            const SizedBox(height: FlumaelTokens.titleGap),
            CoverRail(
              itemCount: items.length,
              itemBuilder: (context, i) => CoverCard(
                key: ValueKey(items[i].id),
                entity: items[i],
                omitArtist: artist,
                sign: SignShow.adding,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
