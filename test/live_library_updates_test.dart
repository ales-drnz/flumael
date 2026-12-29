// Live library updates: while Plex or Jellyfin is the library in use, the app
// follows the server's notification socket, so a change made on another device
// shows without a refresh. Changes are batched for about a second, the socket
// reconnects with a backoff and closes on a switch, and nothing runs in room
// mode.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/library_changes.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_music_service.dart';
import 'package:flumael/infrastructure/servers/plex/plex_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/library_change_feed.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/library_cache.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/views/home/providers/home_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<PlexEvent> _plex(String type, String key, Map<String, Object?> entry) =>
    PlexEvent.fromFrame(type, {
      key: [entry],
    });

/// A library that says when it changes, and how often it was listened to.
class _LiveService implements MusicService, LiveLibrary {
  _LiveService({this.authenticated = true});

  final bool authenticated;
  final sources = <StreamController<LibraryChange>>[];
  int cancels = 0;
  final itemReads = <String, int>{};

  StreamController<LibraryChange> get source => sources.last;

  @override
  Stream<LibraryChange> libraryChanges() {
    final c = StreamController<LibraryChange>(onCancel: () => cancels++);
    sources.add(c);
    return c.stream;
  }

  @override
  bool get isAuthenticated => authenticated;

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    itemReads.update(itemId, (n) => n + 1, ifAbsent: () => 1);
    return MediaEntity(id: itemId, name: itemId, type: MediaItemType.album);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A library that is not live (a listening room's, an indexed one).
class _StillService implements MusicService {
  @override
  bool get isAuthenticated => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _serviceSlot = NotifierProvider<_Slot, MusicService>(
  () => _Slot(_StillService()),
);

class _Slot extends Notifier<MusicService> {
  _Slot(this.initial);

  final MusicService initial;

  @override
  MusicService build() => initial;

  void set(MusicService s) => state = s;
}

/// Closes [feed] inside a widget test's fake time (its timers must be
/// gone before the test ends).
Future<void> _close(WidgetTester tester, LibraryChangeFeed feed) async {
  unawaited(feed.close());
  await tester.pump();
}

void main() {
  group('Plex events', () {
    const ready = {
      'itemID': '101',
      'parentItemID': '10',
      'rootItemID': '1',
      'sectionID': '3',
      'type': 10,
      'state': 5,
      'updatedAt': 1760000000,
    };

    LibraryChange? of(List<PlexEvent> events) =>
        PlexMusicService.libraryChangeOf(events.single, section: '3');

    test('an item ready: it, its album and artist; not the lists', () {
      expect(
        of(_plex('timeline', 'TimelineEntry', ready)),
        const LibraryChange(updated: {'101', '10', '1'}),
      );
    });

    test('another section is ignored', () {
      expect(
        of(_plex('timeline', 'TimelineEntry', {...ready, 'sectionID': '4'})),
        isNull,
      );
    });

    test('an item deleted: gone, and the lists', () {
      expect(
        of(
          _plex('timeline', 'TimelineEntry', {
            'itemID': '101',
            'sectionID': '3',
            'state': 9,
            'metadataState': 'deleted',
          }),
        ),
        const LibraryChange(removed: {'101'}, listsChanged: true),
      );
    });

    test('items still processing say nothing yet', () {
      expect(
        of(_plex('timeline', 'TimelineEntry', {...ready, 'state': 4})),
        isNull,
      );
    });

    test('a scan of the section ending: the lists', () {
      Map<String, Object?> scan(String event, String section) => {
        'event': event,
        'uuid': 'u1',
        'Activity': {
          'uuid': 'u1',
          'type': 'library.update.section',
          'title': 'Scanning Music',
          'Context': {'librarySectionID': section},
        },
      };
      expect(
        of(_plex('activity', 'ActivityNotification', scan('ended', '3'))),
        const LibraryChange(listsChanged: true),
      );
      expect(
        of(_plex('activity', 'ActivityNotification', scan('started', '3'))),
        isNull,
      );
      expect(
        of(_plex('activity', 'ActivityNotification', scan('ended', '4'))),
        isNull,
      );
    });

    test('a play stopped: that item\'s play state', () {
      expect(
        of(
          _plex('playing', 'PlaySessionStateNotification', {
            'sessionKey': '1',
            'ratingKey': '101',
            'state': 'stopped',
            'viewOffset': 1000,
          }),
        ),
        const LibraryChange(userData: {'101'}),
      );
      expect(
        of(
          _plex('playing', 'PlaySessionStateNotification', {
            'sessionKey': '1',
            'ratingKey': '101',
            'state': 'playing',
          }),
        ),
        isNull,
      );
    });
  });

  group('Jellyfin events', () {
    JellyfinEvent frame(String type, Object data) =>
        JellyfinEvent.fromFrame({'MessageType': type, 'Data': data});

    final userData = frame('UserDataChanged', {
      'UserId': 'user-1',
      'UserDataList': [
        {'ItemId': 'a', 'IsFavorite': true, 'PlayCount': 3, 'Played': true},
        {'ItemId': 'b', 'IsFavorite': false, 'PlayCount': 0, 'Played': false},
      ],
    });

    test('this user\'s data: play state and the favourite flags', () {
      expect(
        JellyfinMusicService.libraryChangeOf(userData, userId: 'user-1'),
        const LibraryChange(
          userData: {'a', 'b'},
          favourites: {'a': true, 'b': false},
        ),
      );
    });

    test('another user\'s data is ignored', () {
      expect(
        JellyfinMusicService.libraryChangeOf(userData, userId: 'user-2'),
        isNull,
      );
    });

    test('updated items are read again; added or removed ones, the lists', () {
      expect(
        JellyfinMusicService.libraryChangeOf(
          frame('LibraryChanged', {
            'ItemsUpdated': ['x'],
          }),
        ),
        const LibraryChange(updated: {'x'}),
      );
      expect(
        JellyfinMusicService.libraryChangeOf(
          frame('LibraryChanged', {
            'ItemsAdded': ['n'],
            'ItemsRemoved': ['r'],
          }),
        ),
        const LibraryChange(removed: {'r'}, listsChanged: true),
      );
      expect(
        JellyfinMusicService.libraryChangeOf(frame('KeepAlive', {})),
        isNull,
      );
    });
  });

  group('LibraryChangeFeed', () {
    testWidgets('changes within a second go out as one', (tester) async {
      final service = _LiveService();
      final feed = LibraryChangeFeed(service.libraryChanges)..start();
      final out = <LibraryChange>[];
      feed.changes.listen(out.add);

      service.source.add(const LibraryChange(updated: {'a'}));
      await tester.pump(const Duration(milliseconds: 300));
      service.source.add(const LibraryChange(updated: {'b'}));
      service.source.add(const LibraryChange(listsChanged: true));
      await tester.pump(const Duration(milliseconds: 600));
      expect(out, isEmpty);
      await tester.pump(const Duration(milliseconds: 150));
      expect(out, [
        const LibraryChange(updated: {'a', 'b'}, listsChanged: true),
      ]);
      await _close(tester, feed);
    });

    testWidgets('a dropped socket is reopened, backing off', (tester) async {
      final service = _LiveService();
      final errors = <Object>[];
      final feed = LibraryChangeFeed(
        service.libraryChanges,
        onError: (e, _) => errors.add(e),
      )..start();
      expect(feed.connections, 1);

      service.source.addError(const SocketException('gone'));
      await tester.pump();
      expect(errors, hasLength(1));
      await tester.pump(const Duration(milliseconds: 999));
      expect(feed.connections, 1);
      await tester.pump(const Duration(milliseconds: 1));
      expect(feed.connections, 2);

      // Again at once: twice the wait.
      unawaited(service.source.close());
      await tester.pump(const Duration(milliseconds: 1999));
      expect(feed.connections, 2);
      await tester.pump(const Duration(milliseconds: 1));
      expect(feed.connections, 3);

      // Up for a while: the next drop waits the shortest again.
      await tester.pump(const Duration(seconds: 31));
      unawaited(service.source.close());
      await tester.pump(const Duration(seconds: 1));
      expect(feed.connections, 4);
      await _close(tester, feed);
    });

    testWidgets('what was missed while it was down is read again, once', (
      tester,
    ) async {
      const again = LibraryChange(listsChanged: true);
      final service = _LiveService();
      final out = <LibraryChange>[];
      final feed = LibraryChangeFeed(service.libraryChanges)..start();
      feed.changes.listen(out.add);

      // The first connection has nothing to make up for.
      service.source.add(const LibraryChange());
      await tester.pump(const Duration(seconds: 40));
      expect(out, isEmpty);

      // Down, and a first try that fails: nothing is read yet.
      service.source.addError(const SocketException('gone'));
      await tester.pump(const Duration(seconds: 1));
      service.source.addError(const SocketException('still gone'));
      await tester.pump(const Duration(seconds: 2));
      expect(feed.connections, 3);
      await tester.pump(const Duration(seconds: 2));
      expect(out, isEmpty);

      service.source.add(const LibraryChange());
      service.source.add(const LibraryChange(updated: {'a'}));
      await tester.pump(const Duration(seconds: 2));
      expect(out, [
        const LibraryChange(updated: {'a'}, listsChanged: true),
      ]);

      // Closed every minute by something on the way: every five at most.
      out.clear();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 58));
        unawaited(service.source.close());
        await tester.pump(const Duration(seconds: 1));
        service.source.add(const LibraryChange());
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pump(const Duration(seconds: 2));
      expect(out, [again, again]);
      await _close(tester, feed);
    });

    testWidgets('close cancels the socket and any reconnect', (tester) async {
      final service = _LiveService();
      final feed = LibraryChangeFeed(service.libraryChanges)..start();
      service.source.add(const LibraryChange(updated: {'a'}));
      await _close(tester, feed);
      expect(service.cancels, 1);
      await tester.pump(const Duration(minutes: 2));
      expect(feed.connections, 1);
    });
  });

  group('on a real socket', () {
    late HttpServer server;
    late List<String> frames;
    HttpOverrides? overrides;

    setUp(() async {
      // The test binding installs HttpOverrides that answer every dart:io
      // request 400. dart_plex 0.3.2 opens its socket through an
      // HttpClient of its own (to bound the handshake), which would get
      // one of those: these tests talk to a real server on localhost.
      overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      frames = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        if (WebSocketTransformer.isUpgradeRequest(request)) {
          final socket = await WebSocketTransformer.upgrade(request);
          for (final f in frames) {
            socket.add(f);
          }
          return;
        }
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path == '/library/sections') {
          request.response.write(
            '{"MediaContainer":{"size":1,"Directory":[{"key":"3",'
            '"type":"artist","title":"Music"}]}}',
          );
        }
        await request.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
      HttpOverrides.global = overrides;
    });

    String base() => 'http://127.0.0.1:${server.port}';

    test('Plex: a timeline frame of the section in use', () async {
      frames.add(
        jsonEncode({
          'NotificationContainer': {
            'type': 'timeline',
            'size': 1,
            'TimelineEntry': [
              {'itemID': '7', 'sectionID': '3', 'state': 9},
            ],
          },
        }),
      );
      final client = PlexClient(
        credentials: const PlexCredentials(
          clientIdentifier: 'test-client',
          product: 'Flumael',
          version: '0.0.0-test',
          device: 'test',
          deviceName: 'test',
          platform: 'test',
        ),
        // The test binding answers every dart:io HTTP request 400; the
        // socket is a real one all the same.
        httpClient: MockClient(
          (request) async => http.Response(
            '{"MediaContainer":{"size":1,"Directory":[{"key":"3",'
            '"type":"artist","title":"Music"}]}}',
            200,
            headers: const {'content-type': 'application/json'},
          ),
        ),
      );
      client.setToken('token');
      client.connect(base());
      final change = await PlexMusicService(client)
          .libraryChanges()
          .firstWhere((c) => !c.isEmpty)
          .timeout(const Duration(seconds: 5));
      expect(change, const LibraryChange(removed: {'7'}, listsChanged: true));
      client.close();
    });

    test('Jellyfin: user data of this user', () async {
      frames.add(
        jsonEncode({
          'MessageType': 'UserDataChanged',
          'Data': {
            'UserId': 'user-1',
            'UserDataList': [
              {'ItemId': 'a', 'IsFavorite': true},
            ],
          },
        }),
      );
      final client = JellyfinClient(
        credentials: const JellyfinCredentials(
          client: 'Flumael',
          device: 'test',
          deviceId: 'test-device',
          version: '0.0.0-test',
        ),
        baseUrl: base(),
      );
      client.setSession(token: 'token', userId: 'user-1');
      final change = await JellyfinMusicService(client)
          .libraryChanges()
          .firstWhere((c) => !c.isEmpty)
          .timeout(const Duration(seconds: 5));
      expect(
        change,
        const LibraryChange(userData: {'a'}, favourites: {'a': true}),
      );
      client.close();
    });
  });

  group('liveLibraryUpdatesProvider', () {
    Future<ProviderContainer> container(MusicService service) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          _serviceSlot.overrideWith(() => _Slot(service)),
          musicServiceProvider.overrideWith((ref) => ref.watch(_serviceSlot)),
          catalogueServiceProvider.overrideWith(
            (ref) => ref.watch(_serviceSlot),
          ),
        ],
      );
      c.listen(liveLibraryUpdatesProvider, (_, _) {});
      return c;
    }

    testWidgets('a change reaches what shows it, a second later', (
      tester,
    ) async {
      final service = _LiveService();
      final c = await container(service);
      c.listen(serverItemProvider('42'), (_, _) {});
      await tester.pump();
      expect(service.itemReads['42'], 1);

      service.source.add(const LibraryChange(updated: {'42'}));
      await tester.pump(const Duration(milliseconds: 500));
      expect(service.itemReads['42'], 1);
      await tester.pump(const Duration(milliseconds: 600));
      expect(service.itemReads['42'], 2);
      expect(c.read(libraryLiveRevisionProvider), 0);
      // The batch goes to the open pages that hold a list of their own.
      expect(
        c.read(libraryLiveChangesProvider)?.change,
        const LibraryChange(updated: {'42'}),
      );
      final first = c.read(libraryLiveChangesProvider)!.sequence;

      service.source.add(const LibraryChange(listsChanged: true));
      await tester.pump(const Duration(seconds: 2));
      expect(c.read(libraryLiveRevisionProvider), 1);
      expect(c.read(libraryLiveChangesProvider)!.sequence, first + 1);
      // Only what the change named was read again.
      expect(service.itemReads['42'], 2);
      c.dispose();
      await tester.pump();
    });

    testWidgets('a favourite removed elsewhere is no longer one here', (
      tester,
    ) async {
      final service = _LiveService();
      final c = await container(service);
      const album = MediaEntity(id: 'x', name: 'X', type: MediaItemType.album);
      c.read(favoritesRepositoryProvider.notifier).setFavorite(album, true);
      expect(c.read(favoritesRepositoryProvider).effectiveFavorite('x'), true);

      service.source.add(
        const LibraryChange(userData: {'x'}, favourites: {'x': false}),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(c.read(favoritesRepositoryProvider).effectiveFavorite('x'), false);
      c.dispose();
      await tester.pump();
    });

    testWidgets('a switch closes the socket; a room library opens none', (
      tester,
    ) async {
      final first = _LiveService();
      final c = await container(first);
      await tester.pump(const Duration(milliseconds: 10));
      expect(first.sources, hasLength(1));

      final second = _LiveService();
      c.read(_serviceSlot.notifier).set(second);
      await tester.pump(const Duration(milliseconds: 10));
      expect(first.cancels, 1);
      expect(second.sources, hasLength(1));

      // Room mode: the library browsed is the host's, which is not live.
      c.read(_serviceSlot.notifier).set(_StillService());
      await tester.pump(const Duration(milliseconds: 10));
      expect(second.cancels, 1);

      // Disconnected: nothing either.
      final loggedOut = _LiveService(authenticated: false);
      c.read(_serviceSlot.notifier).set(loggedOut);
      await tester.pump(const Duration(milliseconds: 10));
      expect(loggedOut.sources, isEmpty);
      c.dispose();
      await tester.pump();
    });
  });

  group('what was chosen for the Library changes', () {
    Future<(ProviderContainer, _Lists)> container({bool on = true}) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final lists = _Lists([]);
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          collectionProvider.overrideWith(() => _Chosen(on)),
          musicServiceProvider.overrideWith((ref) {
            // Another service each time, as in the app.
            ref.watch(collectionProvider.select((c) => c.on));
            return _Lists(lists.asked);
          }),
          catalogueServiceProvider.overrideWithValue(lists),
        ],
      );
      addTearDown(c.dispose);
      c
        ..listen(collectionListsProvider, (_, _) {})
        ..listen(recentlyAddedAlbumsProvider(), (_, _) {})
        ..listen(genreListProvider(), (_, _) {})
        ..listen(mostPlayedSongsProvider(), (_, _) {})
        ..listen(favoriteAlbumsProvider(), (_, _) {})
        ..listen(favoriteArtistsProvider(), (_, _) {})
        ..listen(recentlyPlayedSongsProvider(), (_, _) {});
      await pumpEventQueue();
      lists.asked.clear();
      return (c, lists);
    }

    test('only the lists made of it are read again', () async {
      final (c, lists) = await container();
      c.read(libraryScreenCacheProvider).set('albums', const []);
      c.read(collectionRevisionProvider.notifier).bump();
      await pumpEventQueue();
      expect(lists.asked..sort(), ['albums', 'genres', 'songs playCount']);
      expect(c.read(libraryScreenCacheProvider).get('albums'), isNull);
    });

    test('nothing, while the Library shows everything', () async {
      final (c, lists) = await container(on: false);
      c.read(collectionRevisionProvider.notifier).bump();
      await pumpEventQueue();
      expect(lists.asked, isEmpty);
    });

    test('turned on or off, every list of the Library is read again', () async {
      final (c, lists) = await container(on: false);
      for (final on in [true, false]) {
        await c.read(collectionProvider.notifier).turn(on: on);
        await pumpEventQueue();
        expect(lists.asked..sort(), [
          'albums',
          'favourite albums',
          'favourite artists',
          'genres',
          'songs playCount',
        ]);
        lists.asked.clear();
      }
    });
  });
}

class _Chosen extends CollectionController {
  _Chosen(this.on);

  final bool on;

  @override
  Collection build() => Collection(on: on);

  @override
  Future<void> turn({required bool on}) async => state = state.copyWith(on: on);
}

/// Says which lists it was asked for.
class _Lists extends NullMusicService {
  _Lists(this.asked);

  final List<String> asked;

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
    asked.add(isFavorite ? 'favourite albums' : 'albums');
    return const [];
  }

  @override
  Future<List<MediaEntity>> getArtists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
    bool enrich = true,
  }) async {
    asked.add('favourite artists');
    return const [];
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
    asked.add('songs ${sortBy?.name}');
    return const [];
  }

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async {
    asked.add('genres');
    return const [];
  }
}
