// A configurable `MusicService` stand-in for tests that need the interface
// satisfied but only care about two or three of its ~50 methods.
//
// What it does not stub falls to `noSuchMethod`, which throws. An explicit stub
// per method would be 250 lines of `async => []` that silently answers a call
// the test never meant to make. Throwing names the method instead, so "the
// pipeline reached for `getAlbumTracks`" shows up as a failure message rather
// than as an empty list the assertions absorb.
//
// Everything configurable is a callback rather than a value, because the
// interesting cases in this codebase are *behavioural*: return null (confirmed
// no artwork) vs. throw `ArtworkTransientException` (don't poison the negative
// cache) vs. resolve slowly (single-flight dedup). A field of type
// `Uint8List?` can only express the first.

import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

/// Answers `fetchArtworkBytes`. Return null for confirmed-no-artwork, throw
/// [ArtworkTransientException] for a transient failure, or return bytes.
typedef ArtworkResponder = FutureOr<Uint8List?> Function(String itemId);

/// Answers `getDownloadUrl` — `(url, extension)`, extension empty when the
/// service can't determine it ahead of time.
typedef DownloadUrlResponder =
    FutureOr<(String, String)> Function(String itemId);

class FakeMusicService implements MusicService, LargeCovers {
  FakeMusicService({
    ArtworkResponder? artworkProvider,
    DownloadUrlResponder? downloadUrlProvider,
    this.preScaled = false,
    this.name = 'Fake',
    this.isAuthenticated = true,
    Map<String, MediaEntity> items = const {},
    Map<String, List<MediaEntity>> albumTracks = const {},
  }) : artworkProvider = artworkProvider ?? _noArtwork,
       downloadUrlProvider = downloadUrlProvider ?? _noDownloadUrl,
       _items = items,
       _albumTracks = albumTracks;

  static FutureOr<Uint8List?> _noArtwork(String _) => null;
  static FutureOr<(String, String)> _noDownloadUrl(String _) => ('', '');

  final ArtworkResponder artworkProvider;
  final DownloadUrlResponder downloadUrlProvider;

  /// Mirrors `MusicService.deliversPreScaledArtwork` — true for Plex/Jellyfin
  /// (server-side transcode), false for SMB/Local (raw embedded bytes).
  final bool preScaled;

  @override
  final String name;

  @override
  final bool isAuthenticated;

  final Map<String, MediaEntity> _items;
  final Map<String, List<MediaEntity>> _albumTracks;

  // ─── Call log ────────────────────────────────────────────────────────────
  // Enough to assert "the cache hit short-circuited" without every test
  // re-deriving a counter inside its own closure.

  final List<String> artworkCalls = <String>[];

  /// The `version` passed with each [artworkCalls] entry, in step with it.
  final List<String?> artworkVersions = <String?>[];
  final List<String> largeCalls = <String>[];
  final List<String> downloadUrlCalls = <String>[];
  final List<String> getItemCalls = <String>[];
  final List<String> getAlbumTracksCalls = <String>[];

  @override
  Future<Uint8List?> fetchArtworkBytes(
    String itemId, {
    String? albumId,
    String? version,
  }) async {
    artworkCalls.add(itemId);
    artworkVersions.add(version);
    return artworkProvider(itemId);
  }

  /// What `fetchLargeArtwork` answers; none unless a test gives it.
  Uint8List? Function(String itemId)? largeProvider;

  @override
  Future<Uint8List?> fetchLargeArtwork(String itemId, {String? version}) async {
    largeCalls.add(itemId);
    return largeProvider?.call(itemId);
  }

  @override
  ServiceCapabilities get capabilities => ServiceCapabilities(
    preScaledArtwork: preScaled,
    radio: supportsRadio,
    loudnessOnItemOnly: loudnessOnItemOnly,
  );

  /// Off unless a test opts in: the server's loudness comes only with
  /// `getItem` (Plex).
  bool loudnessOnItemOnly = false;

  @override
  Future<(String url, String extension)> getDownloadUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
  }) async {
    downloadUrlCalls.add(itemId);
    return downloadUrlProvider(itemId);
  }

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    getItemCalls.add(itemId);
    return _items[itemId];
  }

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async {
    getAlbumTracksCalls.add(albumId);
    return _albumTracks[albumId] ?? const [];
  }

  /// Off unless a test opts in; the entity menu reads it to offer a radio
  /// (through [capabilities]).
  bool supportsRadio = false;

  /// Answers `getRadio`; unset, a radio is a bug in the test.
  FutureOr<List<MediaEntity>> Function(MediaEntity seed)? radio;
  final List<MediaEntity> radioCalls = <MediaEntity>[];

  @override
  Future<List<MediaEntity>> getRadio(MediaEntity seed, {int limit = 50}) async {
    radioCalls.add(seed);
    final answer = radio;
    if (answer == null) {
      throw UnimplementedError('getRadio on FakeMusicService');
    }
    return answer(seed);
  }

  @override
  void setLibraryId(String? libraryId) {}

  @override
  Future<void> logout() async {}

  /// Anything the test didn't opt into is a bug in the test, not a default to
  /// paper over. The member name is in the message so the failure points at
  /// the call site.
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} on FakeMusicService');
}
