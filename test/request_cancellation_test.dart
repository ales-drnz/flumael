// Requests the UI no longer wants are cancelled on the wire: a page of a list
// left or re-sorted, a search the user typed past, a detail page closed. A
// cancelled request is not a failure: no error state, no report, no retry.

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_music_service.dart';
import 'package:flumael/infrastructure/servers/plex/plex_music_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/views/search/search_results_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hanging_http_client.dart';

const _sections = '''
{"MediaContainer":{"size":1,"Directory":[
  {"key":"3","type":"artist","title":"Music","agent":"","scanner":"","language":"en"}
]}}''';

const _oneAlbum = '''
{"MediaContainer":{"size":1,"totalSize":1,"Metadata":[
  {"ratingKey":"a1","type":"album","title":"One"}
]}}''';

PlexMusicService _plex(HangingHttpClient http) {
  http.answer ??= (uri) => uri.path == '/library/sections' ? _sections : null;
  final client = PlexClient(
    credentials: const PlexCredentials(
      clientIdentifier: 'test-client',
      product: 'Flumael',
      version: '0.0.0-test',
      device: 'test',
      deviceName: 'test',
      platform: 'test',
    ),
    httpClient: http,
  );
  client.setToken('token');
  client.connect('http://plex.test:32400');
  return PlexMusicService(client);
}

const _views = '''
{"Items":[{"Id":"music-view","Name":"Music","CollectionType":"music"}],
 "TotalRecordCount":1}''';

JellyfinMusicService _jellyfin(HangingHttpClient http) {
  // The music library lookup the lists and the search make first.
  http.answer ??= (uri) => uri.path == '/UserViews' ? _views : null;
  final client = JellyfinClient(
    credentials: const JellyfinCredentials(
      client: 'Flumael',
      device: 'test',
      deviceId: 'test-device',
      version: '0.0.0-test',
    ),
    baseUrl: 'http://jellyfin.test:8096',
    httpClient: http,
  );
  client.setSession(token: 'token', userId: 'user-1');
  return JellyfinMusicService(client);
}

/// Lets the request reach the fake client (the services await a lookup and
/// the clients build the request asynchronously first).
Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// [_settle] for a widget test: the fake clock's microtasks run on pump,
/// and an answered response is read in real time (the clients' body
/// reading does not advance on the fake clock).
Future<void> _pumps(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
  }
}

void main() {
  setUp(ErrorReporter.resetForTest);

  group('a cancelled scope', () {
    test('aborts a Plex request in flight, and is not a failure', () async {
      final http = HangingHttpClient();
      final service = _plex(http);
      final scope = RequestScope();
      Object? error;
      final call = scope
          .run(() => service.getAlbums())
          .then<void>((_) {}, onError: (Object e) => error = e);
      await _settle();
      final page = http.pending.single;
      expect(page.url.path, '/library/sections/3/all');

      scope.cancel();
      await call;
      // dart_plex 0.4.0 shares a GET between its callers: the caller fails
      // at once, and the request goes once its last caller has left.
      await _settle();
      expect(page.aborted, isTrue);
      expect(error, isA<PlexException>());
      expect(isRequestCancelled(error!), isTrue);
      expect(isNetworkFailure(error!), isFalse);
      expect(appRetryPolicy(0, error!), isNull);
    });

    test('aborts every request of a Jellyfin search', () async {
      final http = HangingHttpClient();
      final service = _jellyfin(http);
      final scope = RequestScope();
      final call = scope.run(() => service.search('min'));
      call.ignore();
      await _settle();
      // Artists, albums, playlists and songs at once (after the library
      // lookup, answered).
      expect(http.pending, hasLength(4));

      scope.cancel();
      await _settle();
      expect(http.pending, isEmpty);
      expect(
        http.requests
            .where((r) => r.url.path != '/UserViews')
            .every((r) => r.aborted),
        isTrue,
      );
    });

    test('leaves calls outside it alone', () async {
      final http = HangingHttpClient();
      final service = _plex(http);
      final scope = RequestScope()..cancel();
      await expectLater(
        scope.run(() => service.getAlbums()),
        throwsA(predicate(isRequestCancelled)),
      );

      final call = service.getAlbums();
      await _settle();
      final page = http.pending.single;
      page.respond(_oneAlbum);
      expect((await call).single.id, 'a1');
      expect(page.aborted, isFalse);
    });

    test('a Jellyfin cancellation is not a failure either', () async {
      final http = HangingHttpClient();
      final service = _jellyfin(http);
      final scope = RequestScope();
      Object? error;
      final call = scope
          .run(() => service.getAlbums())
          .then<void>((_) {}, onError: (Object e) => error = e);
      await _settle();
      scope.cancel();
      await call;
      expect(error, isA<JellyfinException>());
      expect(isRequestCancelled(error!), isTrue);
      expect(appRetryPolicy(0, error!), isNull);
    });
  });

  group('PagedDataController', () {
    // A list already on screen (from the screen cache): no first fetch is
    // scheduled, and every fetch below is one the test starts.
    const shown = [
      MediaEntity(id: 'old', name: 'Old', type: MediaItemType.album),
    ];

    test('a refresh cancels the page of the list it replaced', () async {
      final http = HangingHttpClient();
      final service = _plex(http);
      final pager = PagedDataController<MediaEntity>(
        cachedItems: shown,
        fetchPage: (start) => service.getAlbums(startIndex: start),
      );
      addTearDown(pager.dispose);
      pager.refresh();
      await _settle();
      final first = http.pending.single;

      // The sort changed.
      pager.refresh();
      await _settle();
      expect(first.aborted, isTrue);
      final second = http.pending.single;
      expect(second, isNot(same(first)));

      second.respond(_oneAlbum);
      await _settle();
      expect(pager.raw.value.error, isNull);
      expect(pager.raw.value.items.single.id, 'a1');
      expect(ErrorReporter.recent, isEmpty);
    });

    test('dispose cancels the page in flight', () async {
      final http = HangingHttpClient();
      final service = _plex(http);
      final pager = PagedDataController<MediaEntity>(
        cachedItems: shown,
        fetchPage: (start) => service.getAlbums(startIndex: start),
      );
      pager.refresh();
      await _settle();
      final page = http.pending.single;

      pager.dispose();
      await _settle();
      expect(page.aborted, isTrue);
    });
  });

  group('detail providers', () {
    test('a closed page cancels its item and receives nothing', () async {
      final http = HangingHttpClient();
      final service = _plex(http);
      final container = ProviderContainer(
        overrides: [
          musicServiceProvider.overrideWithValue(service),
          catalogueServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      final seen = <AsyncValue<MediaEntity?>>[];
      final sub = container.listen(
        serverItemProvider('42'),
        (_, next) => seen.add(next),
      );
      await _settle();
      final item = http.pending.single;
      expect(item.url.path, '/library/metadata/42');

      sub.close();
      await container.pump();
      await _settle();
      expect(item.aborted, isTrue);
      expect(seen, isEmpty);
      expect(ErrorReporter.recent, isEmpty);
    });

    test("a provider read from a pager's fetch runs in its scope", () async {
      final http = HangingHttpClient();
      final service = _plex(http);
      final container = ProviderContainer(
        overrides: [
          musicServiceProvider.overrideWithValue(service),
          catalogueServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      final scope = RequestScope();
      final read = scope.run(
        () => container.read(albumTracksProvider('7').future),
      );
      read.ignore();
      await _settle();
      final tracks = http.pending.single;

      scope.cancel();
      await _settle();
      expect(tracks.aborted, isTrue);
    });

    test('a bare read (Play on a card) is never cancelled', () async {
      final http = HangingHttpClient();
      final service = _plex(http);
      final container = ProviderContainer(
        overrides: [
          musicServiceProvider.overrideWithValue(service),
          catalogueServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      final read = container.read(albumTracksProvider('7').future);
      await _settle();
      await container.pump();
      final tracks = http.pending.single;
      expect(tracks.aborted, isFalse);
      tracks.respond(
        '{"MediaContainer":{"size":1,"Metadata":['
        '{"ratingKey":"t1","type":"track","title":"T"}]}}',
      );
      expect((await read).single.id, 't1');
    });
  });

  group('global search', () {
    testWidgets('a newer query cancels the one it replaces, silently', (
      tester,
    ) async {
      final http = HangingHttpClient();
      final service = _jellyfin(http);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final query = ValueNotifier('min');
      addTearDown(query.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            musicServiceProvider.overrideWithValue(service),
            catalogueServiceProvider.overrideWithValue(service),
            ownMusicServiceProvider.overrideWithValue(service),
            currentServerIdProvider.overrideWithValue(null),
            ownServerIdProvider.overrideWithValue(null),
            currentTrackProvider.overrideWith(
              (ref) => Stream<PlayableTrack?>.value(null),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ValueListenableBuilder(
                valueListenable: query,
                builder: (_, q, _) => SearchResultsView(query: q),
              ),
            ),
          ),
        ),
      );
      await _pumps(tester);
      final first = http.pending.toList();
      // The four kinds, and the genre list (the music view answered first).
      expect(first, isNotEmpty);
      // Albums, playlists and songs from /Items, artists from /Artists.
      expect(first.where((r) => r.url.path.endsWith('/Items')), hasLength(3));
      expect(first.where((r) => r.url.path == '/Artists'), hasLength(1));

      query.value = 'minu';
      await tester.pump();
      // Typing alone cancels nothing: the debounce has not fired yet.
      expect(first.any((r) => r.aborted), isFalse);
      await tester.pump(const Duration(milliseconds: 300));
      await _pumps(tester);
      expect(first.every((r) => r.aborted), isTrue);
      final second = http.pending;
      expect(second.where((r) => r.url.path.endsWith('/Items')), hasLength(3));
      expect(
        second
            .where((r) => r.url.path.endsWith('/Items'))
            .every((r) => r.url.queryParameters['searchTerm'] == 'minu'),
        isTrue,
      );

      await tester.pump();
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.text(l10n.searchFailedTitle.toUpperCase()), findsNothing);
      expect(ErrorReporter.recent, isEmpty);

      // Closing the search cancels the rest.
      await tester.pumpWidget(const SizedBox());
      await _pumps(tester);
      expect(second.every((r) => r.aborted), isTrue);
    });
  });
}
