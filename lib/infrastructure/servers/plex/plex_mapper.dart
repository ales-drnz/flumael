import 'package:dart_plex/dart_plex.dart';

import 'package:flumael/infrastructure/models/media_entity.dart';

/// Maps the typed DTOs from `dart_plex` onto the app's [MediaEntity].
///
/// JSON parsing lives in `dart_plex`: this only reads its strongly typed
/// [PlexMetadata] and its variants.
class PlexMapper {
  PlexMapper._();

  static MediaItemType _typeFromMetadata(PlexMetadataType type) {
    return switch (type) {
      PlexMetadataType.artist => MediaItemType.artist,
      PlexMetadataType.album => MediaItemType.album,
      PlexMetadataType.track => MediaItemType.song,
      PlexMetadataType.playlist => MediaItemType.playlist,
      _ => MediaItemType.unknown,
    };
  }

  /// Convert a [PlexMetadata] (artist / album / track / playlist) to the
  /// app's [MediaEntity].
  static MediaEntity fromMetadata(PlexMetadata m) {
    final type = _typeFromMetadata(m.type);

    // Artist resolution.
    //
    // For tracks Plex stores the *track-level* performer in `originalTitle`
    // when the album artist is "Various Artists" (etc); the album artist
    // itself lives in `grandparentTitle`. Prefer `originalTitle` when present
    // so per-track performers don't get swallowed by the album artist.
    final originalTitle = m.originalTitle;
    final albumArtist = type == MediaItemType.song ? m.grandparentTitle : null;
    final artist = type == MediaItemType.song
        ? (originalTitle != null && originalTitle.isNotEmpty
              ? originalTitle
              : albumArtist)
        : m.parentTitle;

    // Artist id.
    final artistId = switch (type) {
      MediaItemType.song => m.grandparentRatingKey,
      MediaItemType.album => m.parentRatingKey,
      _ => null,
    };

    // Album info — only meaningful for tracks.
    final album = type == MediaItemType.song ? m.parentTitle : null;
    final albumId = type == MediaItemType.song ? m.parentRatingKey : null;

    // Duration — Plex uses milliseconds; we store as 100-ns ticks.
    final durationTicks = m.durationMs != null ? m.durationMs! * 10000 : null;

    // Favorite — Plex encodes it as userRating > 0.
    final isFavorite = m.userRating != null && m.userRating! > 0;

    // Artwork — Plex often omits per-track thumb but always provides
    // parentThumb (album cover). Fall back so artwork is always visible.
    final thumb = switch (type) {
      MediaItemType.song => m.thumb ?? m.parentThumb,
      MediaItemType.playlist => m.thumb,
      _ => m.thumb,
    };

    // The cover's version: the thumb path carries Plex's timestamp
    // (`/library/metadata/<id>/thumb/<ts>`), which changes when the cover
    // does. A song's cover is cached under its album (`toArtworkRef`), so
    // its version is the album's thumb, `parentThumb`.
    final artworkVersion = type == MediaItemType.song && albumId != null
        ? m.parentThumb
        : m.thumb;

    // What an item contains is counted under a different name by kind.
    final int? childCount = switch (type) {
      MediaItemType.artist => m.childCount,
      MediaItemType.album || MediaItemType.playlist => m.leafCount,
      _ => null,
    };

    // Audio technical details — taken from Media[0] / Part[0] / Stream[0].
    final media = m.media.isNotEmpty ? m.media.first : null;
    final part = media?.parts.isNotEmpty == true ? media!.parts.first : null;
    final audioStream = part?.streams.firstWhere(
      (s) => s.isAudio,
      orElse: () => part.streams.isNotEmpty
          ? part.streams.first
          : const PlexStream(raw: {}),
    );

    // Plex returns bitrate in kbps; normalise to bps to match Jellyfin units.
    final bitRate = media?.bitrate == null ? null : media!.bitrate! * 1000;

    // Plex reports the container per the MPEG-4 spec, so an .m4a audio file
    // surfaces as "mp4" — which reads wrong in the info sheet next to a
    // .m4a file on disk. Prefer the extension from `part.file` when present.
    final filePath = part?.file;
    final pathExt = filePath != null ? _extensionOf(filePath) : null;
    final container = pathExt ?? part?.container ?? media?.container;

    return MediaEntity(
      id: m.ratingKey,
      name: m.title.isNotEmpty ? m.title : 'Unknown',
      type: type,
      artist: artist,
      album: album,
      albumId: albumId,
      artistId: artistId,
      indexNumber: m.index,
      parentIndexNumber: m.parentIndex,
      productionYear: m.year ?? m.parentYear,
      releaseDate: m.originallyAvailableAt?.toIso8601String().split('T').first,
      overview: m.summary,
      durationTicks: durationTicks,
      isFavorite: isFavorite,
      imageTag: thumb,
      imageTags: thumb != null ? {'Primary': thumb} : const {},
      artworkVersion: artworkVersion,
      artistNames: _parseArtistNames(m, type, artist),
      childCount: childCount,
      bitRate: bitRate,
      sampleRate: audioStream?.samplingRate,
      bitDepth: audioStream?.bitDepth,
      channels: media?.audioChannels ?? audioStream?.channels,
      codec: media?.audioCodec ?? audioStream?.codec,
      container: container,
      size: part?.size,
      streamKey: part?.key,
      // Plex's loudness analysis, on the stream of the full item only.
      trackGain: audioStream?.gain ?? _gainOfLoudness(audioStream?.loudness),
      albumGain: audioStream?.albumGain,
      trackPeak: audioStream?.peak,
      albumPeak: audioStream?.albumPeak,
      // Present only on a playlist's items: the entry, not the track.
      playlistItemId: m.playlistItemId,
      genres: m.genres,
      // Plex counts a play on the item itself; absent means "never
      // played", which is a meaningful zero rather than unknown — but
      // keep null for non-leaf types where Plex aggregates differently.
      playCount: m.viewCount,
      lastPlayedAt: m.lastViewedAt,
    );
  }

  /// Maps a tag row (from `library.genres(...)`) to a [MediaEntity] of
  /// [MediaItemType.genre].
  ///
  /// [PlexTag.id] is the numeric value that goes back to the server as
  /// `?genre=<id>`; `dart_plex` resolves it from `fastKey` / `key`
  /// across the three shapes servers send, so this mapper doesn't
  /// re-derive it. Callers pass tags with a null id to [fromTag] at
  /// their peril — see `PlexMusicService._genreDirectory`, which drops
  /// them.
  static MediaEntity fromTag(PlexTag tag) {
    return MediaEntity(
      id: '${tag.id}',
      name: tag.title.isNotEmpty ? tag.title : 'Unknown',
      type: MediaItemType.genre,
    );
  }

  /// Build the list of performer names for a track.
  ///
  /// Plex stores multiple performers in the `Role` array (one entry per
  /// person, with `tag` = name). Falls back to the resolved [artist]
  /// string when no `Role` entries are present.
  static List<String> _parseArtistNames(
    PlexMetadata m,
    MediaItemType type,
    String? artist,
  ) {
    if (type == MediaItemType.song) {
      final names = m.roles.where((n) => n.isNotEmpty).toList();
      if (names.isNotEmpty) return names;
    }
    return artist != null ? [artist] : const [];
  }

  /// The track gain for an integrated loudness of [lufs] when Plex sent
  /// the loudness without its `gain`: the distance to ReplayGain 2.0's
  /// reference, -18 LUFS (what Plex's own gains measure against).
  static double? _gainOfLoudness(double? lufs) =>
      lufs == null ? null : -18.0 - lufs;

  /// Lower-cased final path extension (no dot). Returns null when the
  /// path has no extension or is malformed.
  static String? _extensionOf(String path) {
    final lastSlash = path.lastIndexOf(RegExp(r'[/\\]'));
    final name = lastSlash >= 0 ? path.substring(lastSlash + 1) : path;
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return null;
    return name.substring(dot + 1).toLowerCase();
  }
}
