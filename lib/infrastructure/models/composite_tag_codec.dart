import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';

/// Single source of truth for the `composite://` tag format used to
/// pass 4-quadrant cover specifications between music services and
/// the artwork pipeline.
///
/// Format: `composite://<compositeId>?ids=<id1>|<id2>|...`
///
/// Building and parsing sit here together, so no music service can use a
/// different separator or omit the prefix, and [List.sort] is applied
/// inside `build`. That ensures:
///
/// 1. Stable cache key — server-side reordering of source items
///    doesn't invalidate the on-disk composite. Without sort,
///    `[A, B, C]` and `[B, C, A]` would produce different
///    compositeIds and trigger a re-blend on every reorder.
/// 2. One place to evolve the format if needed (versioning, more
///    metadata, etc).
class CompositeTagCodec {
  CompositeTagCodec._();

  static const _prefix = 'composite://';
  static const _idsSep = '?ids=';

  /// Separates the entity id from the source digest inside the composite
  /// id. A character that cannot appear in a Plex ratingKey, a Jellyfin
  /// GUID or an md5 local id, so `<entity><sep><digest>` is unambiguous
  /// and stays safe as a filename.
  static const _digestSep = '~';
  static const _idsDelim = '|';

  /// Builds a `composite://...` tag for [compositeId] with [sourceIds]
  /// as the blend sources. The source list is sorted internally so
  /// the same set of ids in any order yields the same tag.
  ///
  /// **The blend's identity is the entity id *and* a digest of its
  /// sources.** `CompositeArtworkBlender.cachedPath` is a pure file
  /// check on `<cache>/<serverId>/composites/<compositeId>.jpg`, so
  /// whatever goes in [compositeId] is the entire cache key. Keying it on
  /// the entity alone means a blend can never be invalidated by its
  /// contents changing — the sources are recomputed correctly on every
  /// launch and then thrown away, because the file for that genre or
  /// playlist already exists.
  ///
  /// Folding the sources in makes the invalidation automatic: different
  /// sources, different filename, fresh blend on the next render. The
  /// sort keeps the digest stable — a server-side *reorder* of the same set
  /// produces the same digest, so it does not re-blend.
  static String build(String compositeId, Iterable<String> sourceIds) {
    final sorted = sourceIds.where((s) => s.isNotEmpty).toList()..sort();
    final key = '$compositeId$_digestSep${_sourceDigest(sorted)}';
    return '$_prefix$key$_idsSep${sorted.join(_idsDelim)}';
  }

  /// Short, filesystem-safe fingerprint of the blend's sources.
  ///
  /// Eight hex characters: this only has to separate one source set from
  /// another *within a single entity's* namespace, and a collision costs
  /// a stale thumbnail, not corruption.
  static String _sourceDigest(List<String> sortedIds) => md5
      .convert(utf8.encode(sortedIds.join(_idsDelim)))
      .toString()
      .substring(0, 8);

  /// Returns true if [tag] looks like a composite tag — useful for
  /// branching in callers that need to decide between single and
  /// composite handling.
  static bool isCompositeTag(String? tag) =>
      tag != null && tag.startsWith(_prefix);

  /// Parses [tag] into a [CompositeArtworkRef]. Returns null on
  /// malformed input (missing separator, empty composite id, no
  /// sources). Tolerant on purpose — the artwork pipeline falls
  /// back to a placeholder rather than throwing.
  static ArtworkRef? parse(String tag, {required String serverId}) {
    if (!isCompositeTag(tag)) return null;
    final qIdx = tag.indexOf(_idsSep);
    if (qIdx < 0) return null;
    final compositeId = tag.substring(_prefix.length, qIdx);
    if (compositeId.isEmpty) return null;
    final raw = tag.substring(qIdx + _idsSep.length);
    final ids = raw.split(_idsDelim).where((s) => s.isNotEmpty).toList();
    if (ids.isEmpty) return null;
    return ArtworkRef.composite(
      serverId: serverId,
      compositeId: compositeId,
      sourceItemIds: ids,
    );
  }
}
