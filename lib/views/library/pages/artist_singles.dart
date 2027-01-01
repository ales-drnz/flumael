import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/shelf.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Whether [album] is a single or an EP: six songs at most, in less than half
/// an hour. No server says it of all of them. [tracks] are the artist's own,
/// for a length the album does not say: null while they are needed and not in
/// yet. In doubt it is an album.
bool? isShortRelease(MediaEntity album, List<MediaEntity>? tracks) {
  final count = album.childCount;
  if (count == null || count < 1 || count > 6) return false;
  var ticks = album.durationTicks ?? 0;
  if (ticks <= 0) {
    // Three songs are hardly an album, and more may be.
    if (tracks == null) return count <= 3 ? true : null;
    final own = [
      for (final t in tracks)
        if (t.albumId == album.id) t,
    ];
    if (own.length != count || own.any((t) => (t.durationTicks ?? 0) <= 0)) {
      return count <= 3;
    }
    ticks = own.fold(0, (sum, t) => sum + t.durationTicks!);
  }
  return ticks < const Duration(minutes: 30).inMicroseconds * 10;
}

/// An artist's singles and EPs, in a row under the albums.
class ArtistSingles extends StatelessWidget {
  final MediaEntity artist;
  final List<MediaEntity> items;

  final SignShow? Function(MediaEntity entity)? sign;

  const ArtistSingles({
    super.key,
    required this.artist,
    required this.items,
    this.sign,
  });

  /// With no more than these the row is enough.
  static const int _few = 10;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final more = items.length > _few;
    return ShelfScope(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
            child: ShelfHeader(
              l10n.artistSingles,
              action: more ? l10n.commonAll : null,
              onAction: more
                  ? () => openPage(
                      context,
                      ArtistSinglesPage(artist: artist, items: items),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: FlumaelTokens.titleGap),
          CoverRail(
            itemCount: items.length,
            itemBuilder: (context, i) {
              return CoverCard(
                key: ValueKey(items[i].id),
                entity: items[i],
                omitArtist: artist.name,
                sign: sign?.call(items[i]),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// All of them, as the artist's page read them.
class ArtistSinglesPage extends StatelessWidget {
  final MediaEntity artist;
  final List<MediaEntity> items;

  const ArtistSinglesPage({
    super.key,
    required this.artist,
    required this.items,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PageScroll(
      slivers: [
        PageSliver(
          child: PageTitle(
            AppLocalizations.of(context).artistSinglesTitle(artist.name),
          ),
        ),
        SliverEntities(
          items: items,
          grid: true,
          omitArtist: artist.name,
          sign: (_) => SignShow.adding,
        ),
      ],
    ),
  );
}
