/// Resolves the primary artist name from tag metadata.
///
/// Rules:
/// 1. Album Artist tag (`aART`) is the canonical owner — use it as-is
/// 2. If no Album Artist, take Track Artist up to `feat.`, `ft.` or
///    `featuring`. Nothing else parts two artists for sure: "Tilmo &
///    Carfendal" and "Slate, Fern & Ember" are one
/// 3. Fallback to folder name, then "Unknown Artist"
class ArtistResolver {
  ArtistResolver._();

  /// Whose an album of several artists is.
  static const several = 'Various Artists';

  static final _guest = RegExp(
    r'\s*[(\[]?\s*\b(?:featuring|feat|ft)\b\.?\s+(?=\S)',
    caseSensitive: false,
  );

  /// Where names were cut up to schema 12 of the database.
  static final _legacySeparators = RegExp(
    r'\s*(?:&|,|;|\bfeat\.?\b|\bft\.?\b|\bwith\b|\bx\b)\s*',
    caseSensitive: false,
  );

  /// Returns the primary artist name for DB/grouping (the "owner").
  ///
  /// - [albumArtist]: from `aART` / `TPE2` tag (authoritative)
  /// - [trackArtist]: from `©ART` / `TPE1` tag (may contain collabs)
  /// - [folderArtist]: from folder structure fallback
  static String resolvePrimary({
    String? albumArtist,
    String? trackArtist,
    String? folderArtist,
  }) {
    // 1. Album artist is authoritative — never split it
    final aa = _nonEmpty(albumArtist);
    if (aa != null) return aa;

    // 2. Track artist — split to get primary
    final ta = _nonEmpty(trackArtist);
    if (ta != null) return primaryOf(ta);

    // 3. Folder fallback
    final fa = _nonEmpty(folderArtist);
    if (fa != null) return fa;

    return 'Unknown Artist';
  }

  /// Returns the full track artist string for display purposes.
  /// This is NOT split — "Marta Vell & Nino Dosca" stays as-is.
  static String resolveDisplay({
    String? trackArtist,
    String? albumArtist,
    String? folderArtist,
  }) {
    return _nonEmpty(trackArtist) ??
        _nonEmpty(albumArtist) ??
        _nonEmpty(folderArtist) ??
        'Unknown Artist';
  }

  /// "Marta Vell feat. Ilzé" is "Marta Vell".
  static String primaryOf(String artist) => _upTo(_guest, artist);

  /// The same, as it was read up to schema 12: the ids of artists and albums
  /// are made of it, so what names an old one has to be found.
  static String legacyPrimary(String artist) =>
      _upTo(_legacySeparators, artist);

  static String _upTo(RegExp separator, String artist) {
    final primary = artist.split(separator).first.trim();
    return primary.isEmpty ? artist : primary;
  }

  static String? _nonEmpty(String? s) {
    if (s == null) return null;
    final t = s.trim();
    return t.isEmpty ? null : t;
  }
}
