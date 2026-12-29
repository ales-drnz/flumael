import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

/// How many tracks a menu action on a genre acts on. A genre can hold a
/// library; 500 is what `integration_test/perf_test.dart` measured a queue
/// build at (0 requests, ~0.1 s).
const int kGenreTrackLimit = 500;

/// The tracks an entity's menu action works on: the track itself, or every
/// track of the album / artist / playlist / genre.
///
/// A genre is one query (`getGenreTracks`): walking its albums would be one
/// round trip per album, before Play started.
Future<List<MediaEntity>> entityTracks(
  MusicService service,
  MediaEntity entity,
) async => switch (entity.type) {
  MediaItemType.song => [entity],
  MediaItemType.album => service.getAlbumTracks(entity.id),
  MediaItemType.artist => service.getArtistTracks(entity.id),
  MediaItemType.playlist when entity.isFavouriteSongs => readFavouriteSongs(
    service,
  ),
  MediaItemType.playlist => service.getPlaylistTracks(entity.id),
  MediaItemType.genre => service.getGenreTracks(
    entity.id,
    limit: kGenreTrackLimit,
  ),
  _ => const <MediaEntity>[],
};
