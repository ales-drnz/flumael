import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/genre_icon.dart';
import 'package:material_ui/material_ui.dart';

/// The one line under an entity's name: an album's artist (or, on that
/// artist's page, its year), how much a playlist or an artist holds.
String entitySubtitle(
  AppLocalizations l10n,
  MediaEntity entity, {
  String? omitArtist,
}) {
  final count = entity.childCount;
  return switch (entity.type) {
    // No count was read: say nothing rather than "no albums".
    MediaItemType.artist || MediaItemType.genre =>
      count == null
          ? ''
          : count > 0
          ? l10n.albumCount(count)
          : l10n.noAlbums,
    // How many they are is not asked for a line.
    MediaItemType.playlist when entity.isFavouriteSongs => '',
    MediaItemType.playlist =>
      (count ?? 0) > 0 ? l10n.songCount(count!) : l10n.emptyPlaylist,
    _ => _albumLine(l10n, entity, omitArtist),
  };
}

String _albumLine(
  AppLocalizations l10n,
  MediaEntity album,
  String? omitArtist,
) {
  final year = album.productionYear;
  if (omitArtist != null && album.artist == omitArtist) {
    if (year != null) return '$year';
    final tracks = album.childCount ?? 0;
    if (tracks > 0) return l10n.trackCount(tracks);
  }
  // The literal the indexers write; compared elsewhere, never translated.
  return album.artist ?? 'Unknown Artist';
}

/// What stands in for an entity's missing picture.
IconData entityIcon(MediaEntity entity) => switch (entity.type) {
  MediaItemType.artist => AppIcons.person,
  MediaItemType.playlist when entity.isFavouriteSongs => AppIcons.favorite,
  MediaItemType.playlist => AppIcons.queue_music,
  MediaItemType.genre => genreIcon(entity.name),
  MediaItemType.song => AppIcons.music_note,
  _ => AppIcons.album,
};
