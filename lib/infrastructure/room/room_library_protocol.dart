part of 'room_protocol.dart';

/// What the host lets its guests do with its library — "room mode".
///
/// Travels in [RoomState] so a guest learns of a change at once (the host
/// turned browsing off, or started sharing its playlists). A host older
/// than room mode sends none: [RoomState.library] is null and the guest
/// keeps the add sheet (see the `caps` request in [RoomLibraryOps]).
@immutable
class RoomLibraryShare {
  /// Guests may browse the host's library as if it were theirs.
  final bool browse;

  /// …including the host's playlists.
  final bool playlists;

  const RoomLibraryShare({this.browse = true, this.playlists = false});

  Map<String, dynamic> toJson() => {'b': browse, 'pl': playlists};

  static RoomLibraryShare? fromJson(Object? j) {
    if (j is! Map) return null;
    return RoomLibraryShare(browse: j['b'] == true, playlists: j['pl'] == true);
  }

  @override
  bool operator ==(Object other) =>
      other is RoomLibraryShare &&
      other.browse == browse &&
      other.playlists == playlists;

  @override
  int get hashCode => Object.hash(browse, playlists);
}

/// The host's answer to `caps`: whether room mode works with this host and
/// what it shows. A host that does not know `caps` answers with an error,
/// which the guest reads as "no room mode" — the add sheet stays.
@immutable
class RoomLibraryCaps {
  /// The room-mode protocol revision the host speaks ([roomLibraryVersion]).
  final int version;
  final RoomLibraryShare share;

  /// What the host's own server is called ("Plex", a share's name), shown
  /// nowhere yet but cheap to carry.
  final String libraryName;

  /// The orders the host's library honours per list
  /// (`ServiceCapabilities.sorts`), so a guest's sort menu offers only
  /// those. Null from a host older than the field.
  final Map<SortScope, Set<SortField>>? sorts;

  const RoomLibraryCaps({
    required this.version,
    required this.share,
    this.libraryName = '',
    this.sorts,
  });

  Map<String, dynamic> toJson() => {
    'v': version,
    ...share.toJson(),
    'lib': libraryName,
    'sort': ?ServiceCapabilities.sortsToWire(sorts),
    // What the host library cannot do for a guest, whatever its backend
    // can: it is read-only from here.
    'reorder': false,
  };

  static RoomLibraryCaps? fromJson(Object? j) {
    if (j is! Map) return null;
    final v = wireInt(j['v']);
    if (v == null || v < 1) return null;
    return RoomLibraryCaps(
      version: v,
      share: RoomLibraryShare.fromJson(j) ?? const RoomLibraryShare(),
      libraryName: clipText(j['lib'] as String? ?? '', 60),
      sorts: ServiceCapabilities.sortsFromWire(j['sort']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RoomLibraryCaps &&
      other.version == version &&
      other.share == share &&
      other.libraryName == libraryName;

  @override
  int get hashCode => Object.hash(version, share, libraryName);
}

/// Revision of the room-mode requests ([RoomLibraryOps]).
const int roomLibraryVersion = 1;

/// The largest page a guest may ask for; a bigger `limit` is cut to it.
const int roomLibraryMaxLimit = 200;

/// The requests (`req` frames) a guest browses the host's library with.
///
/// Each answers with what the matching `MusicService` read returns, as
/// `MediaEntity.toJson` maps. The host checks its sharing settings on every
/// one: with browsing off they fail with [RoomRequestError.denied]
/// (`caps`, and the older `search`, `album` and `lyrics` the add sheet
/// uses, still answer); with playlists not shared, playlist lists and
/// counts are empty and `playlistTracks` is denied. Asked too fast, a
/// request fails with [RoomRequestError.busy].
///
/// Paged ops take `start`, `limit` (≤ [roomLibraryMaxLimit]), `q` (a name
/// filter), `sort`, `desc` and `played` (`any` | `played` | `unplayed`).
abstract final class RoomLibraryOps {
  /// → [RoomLibraryCaps].
  static const caps = 'caps';

  /// → `{albums, artists, songs, genres, playlists}`.
  static const counts = 'counts';
  static const albums = 'albums';
  static const artists = 'artists';
  static const songs = 'songs';
  static const genres = 'genres';
  static const playlists = 'playlists';

  /// `id` → one entity, or null.
  static const item = 'item';

  /// `id` → its tracks / albums.
  static const albumTracks = 'albumTracks';
  static const artistAlbums = 'artistAlbums';
  static const artistTracks = 'artistTracks';
  static const genreAlbums = 'genreAlbums';
  static const genreTracks = 'genreTracks';
  static const playlistTracks = 'playlistTracks';

  /// `q` → `{songs, albums, artists, playlists, …}`, every kind the host's
  /// search returns.
  static const searchAll = 'searchAll';

  static const all = {
    caps,
    counts,
    albums,
    artists,
    songs,
    genres,
    playlists,
    item,
    albumTracks,
    artistAlbums,
    artistTracks,
    genreAlbums,
    genreTracks,
    playlistTracks,
    searchAll,
  };
}

/// Why the host refused a request (the `err` of a failed `res`).
enum RoomRequestError {
  /// The host does not share that (browsing off, playlists not shared).
  denied,

  /// Asked too fast: try again in a moment.
  busy,

  /// Anything else — an op the host does not know, its server failing.
  failed;

  static RoomRequestError parse(Object? v) => RoomRequestError.values
      .firstWhere((e) => e.name == v, orElse: () => RoomRequestError.failed);
}

/// Thrown by a host delegate to refuse a request with a reason the guest
/// is told ([RoomRequestError]).
class RoomRequestRefused implements Exception {
  final RoomRequestError error;
  const RoomRequestRefused(this.error);
  @override
  String toString() => 'RoomRequestRefused(${error.name})';
}
