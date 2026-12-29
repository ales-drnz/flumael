import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_library_host.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/player/room/room_library_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The host's own library: 300 albums, songs, two genres, two playlists.
/// Logs every call, so a test can tell a cache hit from a request.
class _HostLibrary extends NullMusicService {
  final calls = <String>[];
  final pages = <({int start, int limit, String? q, PlayedFilter played})>[];

  static MediaEntity album(int i) => MediaEntity(
    id: 'al$i',
    name: 'Album $i',
    type: MediaItemType.album,
    artist: 'Artist',
  );

  static MediaEntity song(String id, {String album = 'al0'}) => MediaEntity(
    id: id,
    name: 'Song $id',
    type: MediaItemType.song,
    albumId: album,
    artistId: 'ar1',
  );

  static const playlist = MediaEntity(
    id: 'pl1',
    name: 'Mine',
    type: MediaItemType.playlist,
  );

  @override
  String get name => 'Plex';

  @override
  Future<int> getAlbumsCount() async {
    calls.add('albumsCount');
    return 300;
  }

  @override
  Future<int> getArtistsCount() async => 7;
  @override
  Future<int> getSongsCount() async => 4000;
  @override
  Future<int> getGenresCount() async => 2;
  @override
  Future<int> getPlaylistsCount() async => 2;

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async {
    calls.add('albums');
    pages.add((start: startIndex, limit: limit, q: searchTerm, played: played));
    return [
      for (var i = startIndex; i < startIndex + limit && i < 300; i++) album(i),
    ];
  }

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) async {
    calls.add('songs');
    return [song('s1'), song('s2')];
  }

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async {
    calls.add('playlists');
    return const [playlist];
  }

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async {
    calls.add('playlistTracks');
    return [song('s9')];
  }

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    calls.add('item $itemId');
    if (itemId == 'pl1') return playlist;
    if (itemId.startsWith('al')) return album(0);
    return song(itemId);
  }

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async {
    calls.add('albumTracks $albumId');
    return [song('t1', album: albumId), song('t2', album: albumId)];
  }

  @override
  Future<SearchResults> search(String query) async {
    calls.add('search $query');
    return SearchResults(
      songs: [song('s1')],
      albums: [album(1)],
      playlists: const [playlist],
    );
  }

  @override
  Future<String?> getLyrics(String itemId) async => 'la la';
}

class _Delegate implements RoomHostDelegate {
  _Delegate(this.library);
  final RoomLibraryHost library;

  @override
  Future<RoomAdmission> admit(RoomJoinRequest request) async =>
      const RoomAdmit(RoomPermissions.canAdd);

  @override
  void onIntent(String memberId, RoomIntent intent) {}

  @override
  Future<Object?> onRequest(
    String memberId,
    String op,
    Map<String, dynamic> args,
  ) {
    if (RoomLibraryHost.handles(op)) {
      return library.handle(memberId, op, args);
    }
    if (op == 'lyrics') return Future.value('la la');
    throw ArgumentError('unknown request $op');
  }

  @override
  Future<RoomAudio?> openAudio(String itemId) async => null;

  @override
  Future<Uint8List?> artwork(String itemId, String? albumId) async =>
      itemId == 'al0' ? Uint8List.fromList([0xFF, 0xD8, 1, 2, 3]) : null;

  @override
  void onMembersChanged() {}
}

void main() {
  late RoomIdentity hostId;
  late RoomIdentity guestId;
  late _HostLibrary lib;
  late RoomServer server;
  late RoomClient client;
  var share = const RoomLibraryShare();
  final remembered = <String>[];
  var now = 0;
  late RoomLibraryHost host;

  const profile = RoomProfile(name: 'Marco', color: 2, device: 'Mac');

  Future<void> open({int burst = 60, double refill = 15}) async {
    hostId = await RoomIdentity.ephemeral();
    guestId = await RoomIdentity.ephemeral();
    lib = _HostLibrary();
    host = RoomLibraryHost(
      service: () => lib,
      share: () => share,
      remember: (e) => remembered.addAll(e.map((x) => x.id)),
      // As `RoomHost` does: what a guest is shown, it may see the cover of.
      expose: (e) => server.exposeArt(e.map((x) => x.id)),
      libraryName: () => lib.name,
      burst: burst,
      refillPerSecond: refill,
      nowMs: () => now,
    );
    server = RoomServer(
      identity: hostId,
      delegate: _Delegate(host),
      host: RoomMember(
        id: hostId.id,
        name: 'Filip',
        color: 0,
        device: 'PC',
        isHost: true,
      ),
      name: 'Stanza di Filip',
      code: 'K7Q2M9',
    );
    server.setRoom(library: share);
    await server.start(port: 0);
    final outcome = await RoomClient.join(
      RoomAddress('127.0.0.1', server.port),
      identity: guestId,
      profile: profile,
    );
    client = (outcome as RoomJoined).client;
  }

  setUp(() {
    share = const RoomLibraryShare();
    remembered.clear();
    now = 0;
  });

  tearDown(() async {
    await client.leave();
    await server.close();
  });

  Future<RoomRequestError?> refusal(Future<Object?> f) async {
    try {
      await f;
      return null;
    } on RoomRequestFailed catch (e) {
      return e.error;
    }
  }

  group('host', () {
    test('caps says what is shared; the room state carries it', () async {
      share = const RoomLibraryShare(playlists: true);
      await open();
      final caps = RoomLibraryCaps.fromJson(
        await client.request(RoomLibraryOps.caps),
      );
      expect(caps, isNotNull);
      expect(caps!.version, roomLibraryVersion);
      expect(caps.share, share);
      expect(caps.libraryName, 'Plex');
      expect(client.state.library, share);

      // A change mid-room reaches the guest.
      final next = client.states.firstWhere((s) => s.library?.browse == false);
      server.setRoom(library: const RoomLibraryShare(browse: false));
      expect((await next).library!.browse, isFalse);
    });

    test('pages are cut to the maximum, and songs are remembered', () async {
      await open();
      final page = await client.request(RoomLibraryOps.albums, {
        'start': 10,
        'limit': 500,
        'played': 'unplayed',
      });
      expect((page! as List).length, roomLibraryMaxLimit);
      expect(lib.pages.single.start, 10);
      expect(lib.pages.single.limit, roomLibraryMaxLimit);
      expect(lib.pages.single.played, PlayedFilter.unplayed);

      await client.request(RoomLibraryOps.albumTracks, {'id': 'al3'});
      expect(remembered, ['t1', 't2']);
    });

    test('browsing off: every library request is denied but caps', () async {
      share = const RoomLibraryShare(browse: false);
      await open();
      for (final op in [
        RoomLibraryOps.albums,
        RoomLibraryOps.songs,
        RoomLibraryOps.counts,
        RoomLibraryOps.searchAll,
        RoomLibraryOps.albumTracks,
      ]) {
        expect(
          await refusal(client.request(op, {'id': 'al1', 'q': 'x'})),
          RoomRequestError.denied,
          reason: op,
        );
      }
      expect(lib.calls, isEmpty);
      final caps = RoomLibraryCaps.fromJson(
        await client.request(RoomLibraryOps.caps),
      );
      expect(caps!.share.browse, isFalse);
    });

    test(
      'playlists not shared: empty lists and counts, items refused',
      () async {
        await open();
        expect(await client.request(RoomLibraryOps.playlists), isEmpty);
        expect(
          (await client.request(RoomLibraryOps.counts) as Map)['playlists'],
          0,
        );
        expect(
          await refusal(
            client.request(RoomLibraryOps.playlistTracks, {'id': 'pl1'}),
          ),
          RoomRequestError.denied,
        );
        expect(
          await client.request(RoomLibraryOps.item, {'id': 'pl1'}),
          isNull,
        );
        final found =
            await client.request(RoomLibraryOps.searchAll, {'q': 'x'}) as Map;
        expect(found.keys, isNot(contains('playlists')));
        expect(found['songs'], hasLength(1));
        expect(lib.calls, isNot(contains('playlists')));
        expect(lib.calls, isNot(contains('playlistTracks')));
      },
    );

    test('playlists shared: they are there', () async {
      share = const RoomLibraryShare(playlists: true);
      await open();
      expect(await client.request(RoomLibraryOps.playlists), hasLength(1));
      expect(
        (await client.request(RoomLibraryOps.counts) as Map)['playlists'],
        2,
      );
      expect(
        await client.request(RoomLibraryOps.playlistTracks, {'id': 'pl1'}),
        hasLength(1),
      );
      final found =
          await client.request(RoomLibraryOps.searchAll, {'q': 'x'}) as Map;
      expect(found['playlists'], hasLength(1));
    });

    test('the same question twice costs the server one request', () async {
      await open();
      await client.request(RoomLibraryOps.albums, {'start': 0, 'limit': 20});
      await client.request(RoomLibraryOps.albums, {'limit': 20, 'start': 0});
      expect(lib.calls.where((c) => c == 'albums'), hasLength(1));
      expect(host.cacheHits, 1);
      // Past the TTL it asks again.
      now += 61000;
      await client.request(RoomLibraryOps.albums, {'start': 0, 'limit': 20});
      expect(lib.calls.where((c) => c == 'albums'), hasLength(2));
    });

    test('what it does not know of a question is not kept', () async {
      await open();
      await client.request(RoomLibraryOps.albums, {'limit': 20});
      await client.request(RoomLibraryOps.albums, {
        'limit': 20,
        'more': 'x' * 100000,
      });
      expect(host.cacheHits, 1);
      await client.request(RoomLibraryOps.albums, {'q': 'x' * 100000});
      expect(lib.pages.last.q, hasLength(200));
    });

    test('too fast: busy, until the bucket refills', () async {
      await open(burst: 3, refill: 1);
      for (var i = 0; i < 3; i++) {
        await client.request(RoomLibraryOps.songs, {'start': i});
      }
      expect(
        await refusal(client.request(RoomLibraryOps.songs, {'start': 9})),
        RoomRequestError.busy,
      );
      now += 1000;
      expect(
        await refusal(client.request(RoomLibraryOps.songs, {'start': 9})),
        isNull,
      );
    });

    test('an op nobody knows still fails', () async {
      await open();
      expect(
        await refusal(client.request('nonsense')),
        RoomRequestError.failed,
      );
    });

    test('play-next and play-now intents need add and control', () {
      expect(
        const RoomAddNext(['a']).allowedBy(RoomPermissions.canAdd),
        isTrue,
      );
      expect(
        const RoomAddNext(['a']).allowedBy(RoomPermissions.listenOnly),
        isFalse,
      );
      expect(
        const RoomPlayNow(['a']).allowedBy(RoomPermissions.canAdd),
        isFalse,
      );
      expect(const RoomPlayNow(['a']).allowedBy(RoomPermissions.all), isTrue);
      for (final i in [
        const RoomAddNext(['x', 'y']),
        const RoomPlayNow(['z']),
      ]) {
        final back = RoomIntent.fromJson(i.toJson());
        expect(back.runtimeType, i.runtimeType);
        expect(back!.toJson(), i.toJson());
      }
    });
  });

  group('RoomLibraryService', () {
    late RoomLibraryService service;

    Future<void> connect({int burst = 60, double refill = 15}) async {
      await open(burst: burst, refill: refill);
      service = RoomLibraryService(
        client: () => client,
        serverId: 'room-ns',
        hostName: () => 'Filip',
      );
    }

    test('reads the host library page by page', () async {
      await connect();
      final first = await service.getAlbums();
      final second = await service.getAlbums(startIndex: 50);
      expect(first.first.id, 'al0');
      expect(second.first.id, 'al50');
      expect(second, hasLength(50));
      expect(await service.getAlbumsCount(), 300);
      expect(await service.getSongsCount(), 4000);
      // One `counts` request for every count.
      expect(lib.calls.where((c) => c == 'albumsCount'), hasLength(1));
      expect(service.name, 'Filip');
      expect(service.capabilities.playlistReorder, isFalse);
      expect(service.capabilities.readOnly, isTrue);
    });

    test('items, album tracks, search and lyrics come from the host', () async {
      await connect();
      expect((await service.getItem('s5'))!.name, 'Song s5');
      final tracks = await service.getAlbumTracks('al7');
      expect(tracks.map((t) => t.id), ['t1', 't2']);
      expect(tracks.first.albumId, 'al7');
      final found = await service.search('par');
      expect(found.songs.single.id, 's1');
      expect(found.albums.single.id, 'al1');
      expect(await service.getLyrics('s1'), 'la la');
    });

    test('favourites are not the host\'s to show', () async {
      await connect();
      expect(await service.getAlbums(isFavorite: true), isEmpty);
      expect(lib.calls, isEmpty);
    });

    test('writes are refused', () async {
      await connect();
      await expectLater(
        service.toggleFavorite('s1', true),
        throwsUnsupportedError,
      );
      await expectLater(service.createPlaylist('x'), throwsUnsupportedError);
      await expectLater(
        service.addToPlaylist('pl1', ['s1']),
        throwsUnsupportedError,
      );
      await expectLater(service.deletePlaylist('pl1'), throwsUnsupportedError);
      await expectLater(
        service.renamePlaylist('pl1', 'y'),
        throwsUnsupportedError,
      );
      await expectLater(service.getStreamUrl('s1'), throwsUnsupportedError);
      await expectLater(service.getDownloadUrl('s1'), throwsUnsupportedError);
    });

    test('covers come from the host\'s /art, for what was shown', () async {
      await connect();
      expect(service.capabilities.preScaledArtwork, isTrue);
      // Never shown to this room: refused, and as a passing miss — not a
      // "no cover" the guest's cache would remember for a week.
      await expectLater(
        service.fetchArtworkBytes('al0'),
        throwsA(isA<ArtworkTransientException>()),
      );
      await service.getAlbums();
      final bytes = await service.fetchArtworkBytes('al0');
      expect(bytes, [0xFF, 0xD8, 1, 2, 3]);
      // Shown, and the host has no cover for it.
      expect(await service.fetchArtworkBytes('al9'), isNull);
    });

    test('a busy host is asked again a moment later', () async {
      await connect(burst: 1, refill: 0);
      await service.getSongs();
      final later = service.getSongs(startIndex: 1);
      // Refill while the service waits to retry.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      now += 10000;
      host.forget(guestId.id);
      expect(await later, hasLength(2));
    });

    test('a missing room is an error, not an empty library', () async {
      await connect();
      final orphan = RoomLibraryService(
        client: () => null,
        serverId: 'x',
        hostName: () => '',
      );
      await expectLater(orphan.getAlbums(), throwsA(isA<RoomRequestFailed>()));
    });
  });

  test('the server never closes a socket a request refused', () async {
    share = const RoomLibraryShare(browse: false);
    await open();
    await refusal(client.request(RoomLibraryOps.albums));
    // Still connected: another request is answered.
    expect(
      await client.request(RoomLibraryOps.caps),
      isA<Map<String, dynamic>>(),
    );
  });
}
