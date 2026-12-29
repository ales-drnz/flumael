/// The order a list is asked for in — the contract's sort, translated by
/// each backend into its own dialect (Plex `titleSort` / `viewCount`, …,
/// Jellyfin `SortName` / `PlayCount`, …, a column for the indexed ones).
///
/// Plex and Jellyfin ignore a sort they do not know, so a spelling passed
/// through would silently fall back to the name. Whether a backend can
/// honour a field for a list is [ServiceCapabilities.sorts]; one it cannot
/// is answered by name, and the UI does not offer it.
enum SortField {
  /// By name, case-insensitively (the backend's sort name where it has one).
  name('SortName'),

  /// By release year.
  year('ProductionYear'),

  /// By when the item came into the library.
  dateAdded('DateCreated'),

  /// By how often it was played (an album or artist: its tracks', where the
  /// backend counts plays per track).
  playCount('PlayCount'),

  /// By when it was last played.
  lastPlayed('DatePlayed'),

  /// A shuffled order, stable while one list is paged (see each backend).
  random('Random');

  const SortField(this.wire);

  /// The field's name on the room protocol's wire (`sort` of a paged
  /// request). Jellyfin's spelling, which hosts and guests of every version
  /// understand.
  final String wire;

  /// A wire spelling back to its field, or null for one no backend knows.
  /// Accepts every spelling an older peer may send (`Name`, `SortName`,
  /// `year`, `ProductionYear,SortName`, …).
  static SortField? fromWire(String? value) => switch (value
      ?.trim()
      .toLowerCase()) {
    'name' || 'sortname' || 'titlesort' => SortField.name,
    'productionyear' || 'year' || 'productionyear,sortname' => SortField.year,
    'datecreated' || 'dateadded' || 'added' => SortField.dateAdded,
    'playcount' => SortField.playCount,
    'dateplayed' || 'lastplayed' => SortField.lastPlayed,
    'random' => SortField.random,
    _ => null,
  };
}

/// The lists a [SortField] applies to, for [ServiceCapabilities.sorts].
enum SortScope {
  albums,
  artists,
  songs,
  playlists,

  /// An artist's albums.
  artistAlbums,

  /// A genre's albums.
  genreAlbums,

  /// A genre's tracks.
  genreTracks;

  /// The scope's name on the room protocol's wire (`caps`).
  String get wire => name;

  static SortScope? fromWire(String? value) =>
      values.where((s) => s.name == value).firstOrNull;
}
