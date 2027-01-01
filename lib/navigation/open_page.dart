import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/views/home/mix_page.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/artist_page.dart';
import 'package:flumael/views/library/pages/favourite_songs_page.dart';
import 'package:flumael/views/library/pages/genre_page.dart';
import 'package:flumael/views/library/pages/playlist_page.dart';
import 'package:flutter/widgets.dart';

/// How the shell opens a page: whatever is over the pages (the search, the
/// open player) goes away and the page is pushed on the section the user is
/// in. Provided by `AppNavigation`; every "open" and "go to" in the app goes
/// through [openPage] / [openEntity].
class PageOpener extends InheritedWidget {
  final void Function(Widget page) open;

  /// The same, for a page opened from its cover. Null: as [open].
  final void Function(Widget page, CoverStart from)? openFrom;

  /// Goes to a location (another section, a tab of it) the same way: the
  /// search and the open player go away first. Null outside a shell.
  final void Function(String location)? go;

  /// Whether the sections, the Library's too, stand in a sidebar: a page
  /// then does not list them again.
  final bool sidebar;

  const PageOpener({
    super.key,
    required this.open,
    this.openFrom,
    this.go,
    this.sidebar = false,
    required super.child,
  });

  static bool hasSidebar(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageOpener>()?.sidebar ??
      false;

  @override
  bool updateShouldNotify(PageOpener old) => old.sidebar != sidebar;
}

/// Opens [page] in the current section. A second tap while a page is
/// already opening lands on a route that is no longer current and is
/// ignored. The cover it is opened [from], if there is one, goes with it
/// ([CoverJourney]).
void openPage(BuildContext context, Widget page, {CoverStart? from}) {
  if (ModalRoute.of(context)?.isCurrent == false) return;
  final opener = context.getInheritedWidgetOfExactType<PageOpener>();
  if (opener == null) {
    Navigator.of(context).push(FlumaelPageRoute<void>.page(page, from: from));
  } else if (opener.openFrom case final open? when from != null) {
    open(page, from);
  } else {
    opener.open(page);
  }
}

/// The cover of [entity] in what [context] holds, or beside it.
CoverStart? coverOf(BuildContext context, MediaEntity entity) =>
    CoverStart.find(context, (image) {
      final artwork = image.artwork;
      // The favourite songs have a heart for a cover.
      return artwork == null
          ? entity.isFavouriteSongs &&
                image.placeholderIcon == entityIcon(entity)
          : artwork == entity.toArtworkRef(artwork.serverId);
    });

/// The detail page of [entity], or null for a kind that has none (a song).
Widget? detailPageFor(MediaEntity entity) => switch (entity.type) {
  MediaItemType.album => AlbumPage(id: entity.id, album: entity),
  MediaItemType.artist => ArtistPage(id: entity.id, artist: entity),
  MediaItemType.playlist when entity.isFavouriteSongs =>
    const FavouriteSongsPage(),
  MediaItemType.playlist => PlaylistPage(id: entity.id, playlist: entity),
  MediaItemType.genre => GenrePage(id: entity.id, genre: entity),
  _ => null,
};

/// Hears of each item whose page is opened from inside it.
class OpenedScope extends InheritedWidget {
  final ValueChanged<MediaEntity> onOpen;

  const OpenedScope({super.key, required this.onOpen, required super.child});

  @override
  bool updateShouldNotify(OpenedScope old) => false;
}

/// Opens [entity]'s detail page in the current section.
void openEntity(BuildContext context, MediaEntity entity) {
  final page = detailPageFor(entity);
  if (page == null) return;
  context.getInheritedWidgetOfExactType<OpenedScope>()?.onOpen(entity);
  openPage(context, page, from: coverOf(context, entity));
}

/// Opens what the queue was started from.
void openQueueSource(BuildContext context, QueueSource source) => source.isMix
    ? openPage(context, MixPage(mixId: source.id))
    : openEntity(context, source.entity);
