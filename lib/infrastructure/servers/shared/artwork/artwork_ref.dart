import 'package:freezed_annotation/freezed_annotation.dart';

part 'artwork_ref.freezed.dart';

/// Address of an artwork in the unified per-server storage layout.
///
/// Sealed sum type with two shapes:
///
/// 1. **Single** (`ArtworkRef(serverId, itemId, albumId?)`) — one item
///    one cover. Used for albums, artists, tracks, playlists with a
///    real cover.
/// 2. **Composite** (`ArtworkRef.composite(serverId, compositeId, sourceItemIds)`)
///    — N covers blended into a 4-quadrant grid. Used for playlists /
///    genres without a real cover, where the cover is derived from the
///    first ~4 items in the collection.
///
/// Both variants share the same Riverpod family slot so multiple
/// widgets requesting the same artwork (single or composite) share a
/// single resolution future — no duplicate file checks, no duplicate
/// fetches. Equality is structural via freezed.
@freezed
sealed class ArtworkRef with _$ArtworkRef {
  const ArtworkRef._();

  /// Single-item artwork. `albumId` is an optional fallback hint:
  /// Plex/Jellyfin try the album's cover when the track itself has
  /// none; SMB/Local ignore it (their `findTrackFor` already does the
  /// rollup).
  ///
  /// `version` is the server's stamp for the cover (`MediaEntity
  /// .artworkVersion`). When it differs from the one the cached file was
  /// fetched under, the file is fetched again and replaced — at the same
  /// path. Null never invalidates: the file on disk is served as it is.
  /// Part of equality, so a new version is a new provider entry and its
  /// bytes a new `Uint8List` (a fresh decode, see `artworkBytesProvider`).
  const factory ArtworkRef({
    required String serverId,
    required String itemId,
    String? albumId,
    String? version,
  }) = SingleArtworkRef;

  /// Composite artwork — a 4-quadrant grid blended from up to 4 source
  /// items. Sources are themselves resolved via the unified pipeline
  /// (`artworkPathProvider`), so cache hits / fetches / negative cache
  /// all apply to them too. The blended result lives at
  /// `<cache>/<serverId>/composites/<compositeId>.jpg`.
  const factory ArtworkRef.composite({
    required String serverId,
    required String compositeId,
    required List<String> sourceItemIds,
  }) = CompositeArtworkRef;

  /// The one cover to stand for this one where a blend cannot: the first of
  /// its sources, which are sorted, so it stays the same. Its colour is the
  /// blend's.
  ArtworkRef get leading => switch (this) {
    CompositeArtworkRef(:final serverId, :final sourceItemIds)
        when sourceItemIds.isNotEmpty =>
      ArtworkRef(serverId: serverId, itemId: sourceItemIds.first),
    _ => this,
  };
}
