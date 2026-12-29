import 'package:freezed_annotation/freezed_annotation.dart';

part 'media_entity.freezed.dart';
part 'media_entity.g.dart';

enum MediaItemType {
  song,
  album,
  artist,
  playlist,
  genre,
  collection,
  unknown;

  static MediaItemType fromJellyfin(String? type) {
    switch (type?.toLowerCase()) {
      case 'audio':
        return MediaItemType.song;
      case 'musicalbum':
        return MediaItemType.album;
      case 'musicartist':
        return MediaItemType.artist;
      case 'playlist':
        return MediaItemType.playlist;
      case 'genre':
      case 'musicgenre':
        return MediaItemType.genre;
      case 'collectionfolder':
        return MediaItemType.collection;
      default:
        return MediaItemType.unknown;
    }
  }
}

@freezed
abstract class MediaEntity with _$MediaEntity {
  const factory MediaEntity({
    required String id,
    required String name,
    required MediaItemType type,
    String? artist,
    String? album,
    String? albumId,
    String? artistId,
    int? indexNumber,
    int? parentIndexNumber,
    int? productionYear,
    String? releaseDate,
    String? overview,
    int? durationTicks,
    bool? isFavorite,
    String? imageTag,
    String? blurHash,
    @Default({}) Map<String, String> imageTags,

    /// The server's version stamp for the cover [toArtworkRef] addresses —
    /// for a song, its **album's** cover, since songs share the album's
    /// cache file. Jellyfin: the `Primary` image tag (a song's
    /// `AlbumPrimaryImageTag`); Plex: the versioned thumb path
    /// (`/library/metadata/<id>/thumb/<ts>`, a song's `parentThumb`). Null
    /// for the indexed backends and whenever the server sent none; a null
    /// version never invalidates a cached cover. It becomes
    /// `SingleArtworkRef.version`, which is what lets a cover replaced on
    /// the server replace the one on disk.
    String? artworkVersion,
    @Default([]) List<String> artistNames,
    @Default([]) List<String> genres,
    int? childCount,
    int? recursiveItemCount,
    int? bitRate,
    int? sampleRate,
    int? bitDepth,
    int? channels,
    String? codec,
    String? container,
    int? size,
    String? composer,

    /// Loudness normalisation measured by the **server** (Plex's loudness
    /// analysis: the audio stream's `gain` / `albumGain` / `peak` /
    /// `albumPeak`, only in the full item; Jellyfin's `NormalizationGain` /
    /// `AlbumNormalizationGain`, no peak). Gains in dB to the ReplayGain
    /// reference, peaks linear (1.0 = full scale). They survive a transcode
    /// that drops the file's own ReplayGain tags: the engine applies them
    /// as mpv's `replaygain-fallback`, which mpv uses only for a file
    /// without tags (`effectiveReplayGain`). Null when the server never
    /// analysed the file, and on the indexed backends (mpv reads the tags).
    double? trackGain,
    double? albumGain,
    double? trackPeak,
    double? albumPeak,

    /// Plex only: the file's Part key (`/library/parts/…`). Every Plex list
    /// response already carries it, and it is all a direct-play stream URL
    /// needs — so keeping it here saves a `library.item` per track when a
    /// queue is built. Null for the other backends, and on entities
    /// persisted without it; `PlexMusicService.getStreamUrl`
    /// falls back to fetching it.
    String? streamKey,

    /// A track listed in a playlist: its entry there (Plex
    /// `playlistItemID`, Jellyfin `PlaylistItemId`). A playlist may hold
    /// one track twice, and removing or moving names the entry, so the
    /// copy chosen is the one that goes. Null for a track listed anywhere
    /// else, and on the indexed backends, whose playlists hold a track at
    /// most once (their key is playlist + track).
    String? playlistItemId,

    /// A playlist the server fills by a rule (Plex's smart ones): its songs
    /// are not the user's to add, remove or move.
    @Default(false) bool smart,

    /// How many times the **server** thinks this item has been played.
    ///
    /// Plex `viewCount`, Jellyfin `UserData.PlayCount`, and the
    /// `local_tracks.play_count` column for SMB/Local. Null when the
    /// backend doesn't report it for this item type.
    ///
    /// This is the cold-start half of the taste signal: a user arriving
    /// from years of another client of the server already has a rich history
    /// there, and without reading it the For You feed would sit empty until
    /// the device-local `PlayEvents` log filled up. The two are additive —
    /// see `TasteProfile`.
    int? playCount,

    /// When the **server** last saw this item played. Same sources and
    /// same caveats as [playCount].
    DateTime? lastPlayedAt,
  }) = _MediaEntity;

  factory MediaEntity.fromJson(Map<String, dynamic> json) =>
      _$MediaEntityFromJson(json);
}

/// The fields of [entity] the track info sheet shows until the server's
/// details arrive, by name.
Map<String, dynamic> trackInfoFields(MediaEntity entity) => {
  'itemId': entity.id,
  'albumId': entity.albumId,
  'artistId': entity.artistId,
  'imageTag': entity.imageTag,
  'imageTags': entity.imageTags,
  'isFavorite': entity.isFavorite ?? false,
  'indexNumber': entity.indexNumber,
  'parentIndexNumber': entity.parentIndexNumber,
  'productionYear': entity.productionYear,
  'genre': entity.genres.isNotEmpty ? entity.genres.first : null,
  'releaseDate': entity.releaseDate,
  'composer': entity.composer,
  'bitrate': entity.bitRate,
  'sampleRate': entity.sampleRate,
  'bitDepth': entity.bitDepth,
  'channels': entity.channels,
  'codec': entity.codec,
  'container': entity.container,
  'size': entity.size,
  'album': entity.album,
  'albumArtist': entity.artist,
};
