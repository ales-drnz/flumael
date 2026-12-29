import 'package:dart_jellyfin/dart_jellyfin.dart';

import 'package:flumael/infrastructure/models/media_entity.dart';

/// Maps the typed DTOs from `dart_jellyfin` onto the app's [MediaEntity].
///
/// JSON parsing lives in `dart_jellyfin`: this only reads its strongly typed
/// [JellyfinItem].
class JellyfinMapper {
  JellyfinMapper._();

  static MediaEntity fromItem(JellyfinItem it) {
    final type = MediaItemType.fromJellyfin(it.type);

    // Artist resolution.
    final artistFromItems = it.artistItems.isNotEmpty
        ? it.artistItems.first.name
        : null;
    final artist = artistFromItems ?? it.albumArtist;
    final artistId = it.artistItems.isNotEmpty ? it.artistItems.first.id : null;

    // Composer — Jellyfin lists it among the item's `People` (a field the
    // request must ask for).
    final composer = it.people
        .where((p) => p.type == 'Composer')
        .map((p) => p.name)
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join(', ');

    // Audio details — Jellyfin packs them under MediaSources[0].MediaStreams.
    final source = it.mediaSources.isNotEmpty ? it.mediaSources.first : null;
    final streams = source?.mediaStreams ?? it.mediaStreams;
    final audioStream = streams.isEmpty
        ? null
        : streams.firstWhere((s) => s.isAudio, orElse: () => streams.first);

    // Child count: Jellyfin exposes it on the item itself, or — for
    // artists — as `AlbumCount` (the `ItemCounts` field, which the server
    // sends flat on the item).
    int? childCount = it.childCount;
    if (type == MediaItemType.artist) childCount ??= it.albumCount;

    final primaryTag = it.imageTags['Primary'];
    // A song's cover is cached under its album (`toArtworkRef`), so its
    // version is the album's tag.
    final usesAlbumCover =
        type == MediaItemType.song && it.albumId != null && it.albumId != it.id;
    final artworkVersion = usesAlbumCover
        ? it.albumPrimaryImageTag
        : primaryTag;

    return MediaEntity(
      id: it.id,
      name: it.name.isNotEmpty ? it.name : 'Unknown',
      type: type,
      artist: artist,
      album: it.album,
      albumId: it.albumId,
      artistId: artistId,
      indexNumber: it.indexNumber,
      parentIndexNumber: it.parentIndexNumber,
      productionYear: it.productionYear,
      releaseDate: it.premiereDate?.toIso8601String().split('T').first,
      overview: it.overview,
      durationTicks: it.runTimeTicks,
      isFavorite: it.userData?.isFavorite,
      imageTag: primaryTag,
      imageTags: it.imageTags,
      artworkVersion: artworkVersion,
      blurHash: it.imageBlurHashes['Primary'],
      artistNames: it.artists,
      childCount: childCount,
      genres: it.genres,
      recursiveItemCount: it.recursiveItemCount,
      bitRate: audioStream?.bitRate,
      sampleRate: audioStream?.sampleRate,
      bitDepth: audioStream?.bitDepth,
      channels: audioStream?.channels,
      codec: audioStream?.codec,
      container: source?.container ?? it.container,
      size: source?.size,
      composer: composer.isEmpty ? null : composer,
      // Jellyfin's own analysis (`EnableLUFSScan`); it sends no peak.
      trackGain: it.normalizationGain,
      albumGain: it.albumNormalizationGain,
      // Present only on a playlist's items: the entry, not the track.
      playlistItemId: it.playlistItemId,
      // `userData` is only populated when the request asked for it
      // (`enableUserData: true`, the default on `items.list`). A null
      // userData means "not requested", not "never played" — hence null
      // rather than 0, so the taste profile can tell the two apart.
      playCount: it.userData?.playCount,
      lastPlayedAt: it.userData?.lastPlayedDate,
    );
  }
}
