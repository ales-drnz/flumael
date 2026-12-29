import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/library_results.dart';
import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/service_capabilities.dart';
import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';

export 'package:flumael/infrastructure/domain/library_results.dart';
export 'package:flumael/infrastructure/domain/service_capabilities.dart';
export 'package:flumael/infrastructure/domain/sort_field.dart';

/// Play-state narrowing for the list endpoints.
///
/// An enum and not a server's own spelling (Jellyfin's `'IsPlayed'`): Plex
/// ignores a filter it does not know, so a string passed through would
/// return a plain unfiltered listing. The set of narrowings is finite, and
/// each implementation translates it into its own dialect.
enum PlayedFilter {
  /// No narrowing — every item, played or not.
  any,

  /// Only items the user has played at least once.
  played,

  /// Only items the user has never played.
  unplayed,
}

/// One music library — a remote server (Plex, Jellyfin), an indexed one
/// (SMB, local), or a listening room's host.
///
/// ## Errors
///
/// **A read that could not be answered throws; an empty answer means the
/// server said "nothing".** A transport failure (no route, timeout), a 5xx,
/// a refused token or a response that does not parse propagates to the
/// caller, which shows an error with Retry (`appRetryPolicy` decides
/// whether riverpod asks again first). `null` / `[]` / `0` are returned
/// only for a confirmed absence: a 404 for the item asked about, a library
/// with no such entries, an id that cannot name anything on this backend.
///
/// A failure swallowed into an empty list would render a server that is
/// down as "this album has no tracks", "no playlists", "no results" — never
/// as an error, never retried.
///
/// The exceptions are deliberate and stay best-effort: *enrichment* that
/// decorates an answer already in hand (an artist's album count, a genre's
/// or playlist's composite cover, the album a track's details fall back
/// to) keeps the answer when the extra request fails. Writes
/// ([addToPlaylist], [removeFromPlaylist], …) always throw on failure;
/// playback reporting is fire-and-forget. [fetchArtworkBytes] has its own
/// contract, documented there.
abstract class MusicService {
  String get name;
  bool get isAuthenticated;

  /// What this library can do. Read it instead of testing what the
  /// service *is* (see [ServiceCapabilities]).
  ServiceCapabilities get capabilities;

  Future<void> connect({
    required String name,
    required String url,
    required String username,
    required String password,
  });

  Future<void> logout();

  /// Lists every library available on the server — music, movies, TV,
  /// photos, etc. The UI renders non-music entries dimmed so the user
  /// sees the full server but can only pick a music library.
  ///
  /// Implementations not backed by a remote index (local, samba) should
  /// return an empty list — the picker won't open for those types.
  Future<List<MusicLibrary>> fetchLibraries();

  /// Sets the music library to use for all subsequent read operations
  /// (getAlbums, getArtists, etc.). When null, the implementation may
  /// fall back to auto-detecting the first music library on the server.
  void setLibraryId(String? libraryId);

  // Library Counts

  /// Albums, artists and songs of the library in use, counted at once:
  /// one query on the indexed backends, three counts on Plex and Jellyfin
  /// (Jellyfin's one-request `/Items/Counts` spans every library).
  Future<LibraryCounts> getCounts();

  Future<int> getAlbumsCount();
  Future<int> getArtistsCount();
  Future<int> getSongsCount();
  Future<int> getPlaylistsCount();
  Future<int> getGenresCount();

  // Library Fetching
  //
  // [sortBy] null is the backend's natural order for the list (by name;
  // an artist's albums by year). A field the list cannot be
  // ordered by here ([ServiceCapabilities.sorts]) is answered by name.
  // [SortField.random] is a seeded order: the pages of one list, asked for
  // from `startIndex` 0 on, do not repeat or skip items.
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  });

  /// A page of artists. With [enrich] (the default) each carries its album
  /// count ([MediaEntity.childCount]); on Plex that is one request per
  /// artist, since its listing omits it. Pass `false` where no album count
  /// is drawn.
  Future<List<MediaEntity>> getArtists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
    bool enrich = true,
  });

  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  });

  /// A page of playlists. [favoritesOnly] keeps only the ones marked
  /// favourite — applied by the backend *before* it fetches each
  /// playlist's composite cover, which is one request per playlist on Plex
  /// and Jellyfin. Filtering afterwards would pay for the covers of every
  /// playlist in the library to show the few favourite ones.
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  });

  /// A page of the library's genres.
  ///
  /// With [enrich] (the default) each genre carries its album count and a
  /// composite cover, which on Plex and Jellyfin costs one more request per
  /// genre. Callers that only need id and name — the Home genre rows, the
  /// For You library probe — pass `false`: Home asks for them on launch, and
  /// the extra requests would be for fields nobody reads.
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  });

  // Details
  Future<TrackDetails> fetchTrackDetails(String trackId);
  Future<MediaEntity?> getItem(String itemId);
  Future<List<MediaEntity>> getAlbumTracks(String albumId);
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  });
  Future<List<MediaEntity>> getArtistTracks(String artistId);
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  });

  /// Tracks carrying [genreId], in **one** request.
  ///
  /// Exists because the alternative — [getGenreAlbums] followed by
  /// [getAlbumTracks] per album — costs one round trip per album: dozens of
  /// requests to fill a single genre mix of the For You feed.
  ///
  /// Both remote backends can answer this directly (Plex with a `genre`
  /// filter on a track-type query, Jellyfin with `genreIds` +
  /// `includeItemTypes=Audio`), and the Drift-backed ones have the
  /// `local_track_genres` join table for exactly this.
  ///
  /// Implementations that genuinely cannot narrow by genre must return an
  /// empty list rather than the whole section. On Plex and Jellyfin a
  /// filter the server doesn't recognise comes back as the *unfiltered*
  /// result set, so "everything" would render as "this genre contains your
  /// entire library" — a silent widening, not a visible error.
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  });
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId);
  Future<MediaEntity> createPlaylist(String name, {List<String>? itemIds});

  /// Adds [itemIds] at the end, in order. Throws a `PartlyAdded` when only the
  /// first of them went in.
  Future<void> addToPlaylist(String playlistId, List<String> itemIds);

  /// Removes [entries] — tracks as listed by [getPlaylistTracks] — from
  /// [playlistId]. Each is named by its [MediaEntity.playlistItemId], so a
  /// track that is in the playlist twice loses only the copy chosen; an
  /// entity without one (from anywhere else) removes the track's entries.
  Future<void> removeFromPlaylist(String playlistId, List<MediaEntity> entries);

  /// Moves [entry] (as listed by [getPlaylistTracks]) in [playlistId] to
  /// [newIndex] — its index once moved, counted in the playlist as it is
  /// now. [after] is the entry it lands after (null: the top); Plex places
  /// an entry after another, Jellyfin at an index. Both name the *entry*
  /// ([MediaEntity.playlistItemId]), not the track, so a move costs one
  /// request; an entity without one is looked up first. Throws when the
  /// server refuses, or where [ServiceCapabilities.playlistReorder] is
  /// false.
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  });
  Future<void> deletePlaylist(String playlistId);
  Future<void> renamePlaylist(String playlistId, String newName);

  /// A radio — tracks that go with [seed] — of at most [limit] songs.
  ///
  /// [seed] is a song, an album, an artist, a genre or a playlist; any
  /// other kind answers `[]`. The seed song itself may or may not be in
  /// the answer (Jellyfin puts it first, the others leave it out): a caller
  /// that wants it first puts it there. Each backend says how it builds
  /// one — Jellyfin asks the server's instant mix, Plex its sonic
  /// neighbours (with a bounded fallback without sonic analysis), the
  /// indexed backends mix by shared genres and artists locally.
  ///
  /// Read-error contract as everywhere ([MusicService]): a server that
  /// cannot be reached throws; `[]` means "nothing goes with this".
  /// Throws [UnsupportedError] where [ServiceCapabilities.radio] is false.
  Future<List<MediaEntity>> getRadio(MediaEntity seed, {int limit = 50});

  // Search

  /// Songs, albums, artists and playlists matching [query], a few of each
  /// (about ten), best first. A whole list of one kind is the list method
  /// with `searchTerm:` ([getSongs], [getAlbums], …), which pages.
  Future<SearchResults> search(String query);

  // Actions
  Future<void> toggleFavorite(String itemId, bool isFavorite);

  /// Fetches the raw bytes of the artwork (JPEG/PNG/etc) for [itemId].
  ///
  /// Implementations:
  /// - **Plex / Jellyfin**: HTTP GET on the server's artwork endpoint.
  /// - **SMB / Local**: extract embedded artwork from the audio file's
  ///   binary tags (M4A ilst, MP3 ID3v2, FLAC/Vorbis comments) — falling
  ///   back to a sibling folder image (`cover.jpg`) when indexed.
  ///
  /// Returns null when no artwork is available (not in tags, network
  /// failed, item missing, etc.). Callers — typically
  /// `ArtworkCacheService.getOrFetch` — should treat null as "show
  /// placeholder, optionally retry later".
  ///
  /// [albumId] is an optional fallback hint: if the item itself has no
  /// artwork, implementations may try the album's artwork as a substitute.
  /// Useful for tracks (whose covers are typically the album cover) — for
  /// SMB/Local this is automatic via `findTrackFor`; for Plex/Jellyfin
  /// the fallback fires an extra HTTP GET on the album's endpoint.
  ///
  /// [version] is the server's stamp for [itemId]'s cover
  /// (`SingleArtworkRef.version`: Jellyfin's image tag, Plex's versioned
  /// thumb path) when the caller has one. Backends that can put it on the
  /// request do — a versioned URL lets the server and any proxy cache it
  /// for good — and the others ignore it.
  Future<Uint8List?> fetchArtworkBytes(
    String itemId, {
    String? albumId,
    String? version,
  });

  /// The URL (or file path) mpv opens for [itemId].
  ///
  /// [streamKey] is [MediaEntity.streamKey] when the caller has the entity:
  /// with it a backend that would otherwise look the file up per track
  /// (Plex) builds the URL locally. Backends that don't need it ignore it.
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  });

  /// Returns a direct (non-HLS) URL suitable for offline download, together
  /// with the file extension the server will produce (e.g. 'mp3', 'aac',
  /// 'm4a', 'ogg').  The extension is empty when the service cannot determine
  /// it ahead of time (e.g. direct original-quality download); in that case
  /// the caller should fall back to the track's container/codec metadata.
  Future<(String url, String extension)> getDownloadUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
  });
  Future<String?> getLyrics(String itemId);

  // Playback reporting. [duration] is the track's length when known
  // (Plex's timeline wants it; the others ignore it).
  Future<void> reportPlaybackStart(
    String itemId, {
    String? playSessionId,
    Duration? duration,
  });
  Future<void> reportPlaybackProgress(
    String itemId, {
    required Duration position,
    required bool isPaused,
    required int volume,
    String? playSessionId,
    Duration? duration,
  });
  Future<void> reportPlaybackStopped(
    String itemId, {
    required Duration position,
    String? playSessionId,
    Duration? duration,
  });
}

/// The library was read, and has no track under this id any more: its file was
/// moved or deleted. Never thrown for a library that could not be read.
class TrackGone implements Exception {
  const TrackGone(this.itemId);

  final String itemId;

  @override
  String toString() => 'Track not found: $itemId';
}
