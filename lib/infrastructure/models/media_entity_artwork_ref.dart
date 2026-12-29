import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/composite_tag_codec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';

/// Convenience constructor of an [ArtworkRef] from a [MediaEntity].
///
/// `serverId` is the active server's id (typically read via
/// `ref.watch(currentServerIdProvider)`). When null — no server
/// connected — returns null so callers can pass the result directly to
/// `CommonImage(artwork: ...)` and get the placeholder for free.
///
/// **Composite tags** (`composite://compositeId?ids=id1|id2|...`)
/// produced by the services for playlist / genre 4-quadrant covers are
/// parsed into a [CompositeArtworkRef] which the unified
/// `artworkPathProvider` resolves by recursively fetching each source
/// id and blending them via [CompositeArtworkBlender].
///
/// **Album-shared caching for songs** — songs ALWAYS resolve to the
/// album's cache key (`<albumId>.jpg`), never per-track. A track's own
/// `imageTag` says nothing: Plex sets it for every track even when the
/// artwork is inherited from the album, so keying on it would give N
/// separate disk files (and N HTTP fetches, and N UI re-renders with a
/// fade-in "flicker") for the typical N-track album.
///
/// Falling back to a single album-keyed cache means:
///
/// - One HTTP fetch per album instead of N (per track)
/// - One disk file per album instead of N
/// - Track-to-track navigation within an album → same `ArtworkRef`
///   → same `artworkPathProvider` family entry → same `Image` widget
///   key → no rebuild, no fade-in flicker
///
/// The trade-off is per-track custom cover art (a track that has its
/// own cover distinct from the album) — that case is rare in
/// practice and the visual win of "no flicker between sibling
/// tracks" easily outweighs it. Albums and artists keep their own
/// id as the cache key (they ARE the cover root).
///
/// Composite tags (`composite://compositeId?ids=id1|id2|...`) for
/// playlist / genre 4-quadrant covers still go through their own
/// branch — they don't have a single "albumId" to share against.
extension MediaEntityArtworkRef on MediaEntity {
  ArtworkRef? toArtworkRef(String? serverId) {
    // The favourite songs are no server's playlist: a heart stands for them.
    if (serverId == null || isFavouriteSongs) return null;
    final tag = imageTag;
    if (tag != null && tag.startsWith('composite://')) {
      return _parseComposite(tag, serverId);
    }
    // For songs, promote `albumId` to the primary cache key. See
    // the docstring above for the rationale.
    final isSong = type == MediaItemType.song;
    final useAlbumAsCacheKey = isSong && albumId != null && albumId != id;
    return ArtworkRef(
      serverId: serverId,
      itemId: useAlbumAsCacheKey ? albumId! : id,
      // The mappers already pick the album's stamp for a song (see
      // `MediaEntity.artworkVersion`), matching the promotion above.
      version: artworkVersion,
    );
  }

  /// Parses `composite://<compositeId>?ids=<id1>|<id2>|...` into a
  /// [CompositeArtworkRef]. Returns null when the tag is malformed —
  /// callers fall back to the placeholder rather than risk a crash.
  static ArtworkRef? _parseComposite(String tag, String serverId) =>
      CompositeTagCodec.parse(tag, serverId: serverId);
}
