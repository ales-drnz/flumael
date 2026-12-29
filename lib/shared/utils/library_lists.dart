import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

/// The albums of the tracks played lately, newest first, each once.
List<MediaEntity> albumsOf(List<MediaEntity> tracks) {
  final seen = <String>{};
  return [
    for (final t in tracks)
      if (t.albumId case final id? when id.isNotEmpty && seen.add(id))
        MediaEntity(
          id: id,
          name: t.album ?? t.name,
          type: MediaItemType.album,
          artist: t.artist,
          artistId: t.artistId,
          artworkVersion: t.artworkVersion,
        ),
  ];
}

/// [genres] by the user's listening, the rest as the server listed them.
List<MediaEntity> orderGenresByTaste(
  List<MediaEntity> genres,
  TasteProfile? profile,
) => profile == null ? genres : profile.rankByGenre(genres, (g) => g.name);
