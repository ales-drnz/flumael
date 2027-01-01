import 'dart:async';
import 'dart:convert';

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/plex_link.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/settings_pages.dart';
import 'package:flumael/shared/providers/language_controller.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/taste_answers_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/widgets/collection/collection_file.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/welcome/welcome_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_permissions.dart';
import '../helpers/memory_database.dart';
import '../settings/server_fakes.dart';

/// A library of [artistCount] artists with [each] albums apiece, tagged by
/// turns with [genreNames]. It writes down what it was asked.
class SetupLibrary extends NullMusicService {
  SetupLibrary({
    this.artistCount = 60,
    this.each = 2,
    this.genreNames = const ['Folk', 'Jazz', 'Rock', 'Ambient', 'Soul', 'Pop'],
    this.nameOf = _name,
    this.libraries = const [],
  });

  int artistCount;

  /// Its songs were heard for years.
  bool heard = false;
  final int each;
  final List<String> genreNames;
  final String Function(int) nameOf;
  final List<MusicLibrary> libraries;

  static String _name(int i) => 'Artist $i';

  /// Nothing is answered.
  bool dead = false;

  /// Only the search fails.
  bool deaf = false;
  Duration delay = Duration.zero;

  final asked = <String>[];

  List<MediaEntity> get albums => [
    for (var k = 0; k < each; k++)
      for (var i = 0; i < artistCount; i++)
        MediaEntity(
          id: 'album-$i-$k',
          name: 'Record $i.$k',
          type: MediaItemType.album,
          artist: nameOf(i),
          artistId: 'artist-$i',
          genres: [
            if (genreNames.isNotEmpty) genreNames[i % genreNames.length],
          ],
        ),
  ];

  List<MediaEntity> get artists => [
    for (var i = 0; i < artistCount; i++)
      MediaEntity(id: 'artist-$i', name: nameOf(i), type: MediaItemType.artist),
  ];

  Future<T> _answer<T>(String what, T Function() value) async {
    asked.add(what);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (dead) throw TimeoutException('no answer');
    return value();
  }

  @override
  Future<List<MusicLibrary>> fetchLibraries() async => libraries;

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool enrich = true,
  }) => _answer(
    'genres',
    () => [
      for (final g in genreNames)
        MediaEntity(id: 'genre-$g', name: g, type: MediaItemType.genre),
    ],
  );

  @override
  Future<List<MediaEntity>> getAlbums({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) => _answer(
    'albums',
    () => isFavorite ? const [] : albums.take(limit).toList(),
  );

  @override
  Future<List<MediaEntity>> getSongs({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
  }) => _answer(
    'songs',
    () => [
      for (final (i, a) in albums.take(heard ? limit : 0).indexed)
        MediaEntity(
          id: 'song-$i',
          name: 'Song $i',
          type: MediaItemType.song,
          artist: a.artist,
          artistId: a.artistId,
          albumId: a.id,
          genres: a.genres,
          playCount: 40,
        ),
    ],
  );

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
    PlayedFilter played = PlayedFilter.any,
  }) => _answer(
    genreId,
    () => [
      for (final a in albums)
        if (a.genres.contains(genreId.substring(6))) a,
    ],
  );

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) => _answer(
    artistId,
    () => [
      for (final a in albums)
        if (a.artistId == artistId) a,
    ],
  );

  @override
  Future<SearchResults> search(String query, {int limit = 20}) async {
    if (deaf) throw TimeoutException('no answer');
    return _answer(
      'search $query',
      () => SearchResults(
        artists: [
          for (final a in artists)
            if (a.name.toLowerCase().contains(query.toLowerCase())) a,
        ],
      ),
    );
  }
}

class SetupPlexServer implements PlexLinkServer {
  SetupPlexServer(
    this.name, {
    this.owned = true,
    this.localAddresses = const [],
    this.isElsewhere = false,
  });

  @override
  final String name;
  @override
  final bool owned;
  @override
  final List<String> localAddresses;
  @override
  final bool isElsewhere;
  @override
  String get id => name;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A Plex account whose code is typed when the test says so.
class SetupLink implements PlexLink {
  SetupLink(this.found);

  final List<PlexLinkServer> found;
  final codes = ['K7RM', 'P2XD', 'W9HN'];
  int given = 0;
  bool closed = false;

  /// Each time the server was reached, and whether from elsewhere.
  final reached = <bool>[];
  Object? refuse;
  Completer<void> typed = Completer();
  final _closed = Completer<void>();

  /// The code was not typed in time.
  void expire() => (typed..completeError(const PlexCodeExpired()));

  @override
  Future<String> code() async {
    if (refuse case final error?) throw error;
    typed = Completer();
    return codes[given++];
  }

  @override
  Future<List<PlexLinkServer>> servers() async {
    await Future.any([typed.future, _closed.future]);
    if (closed) throw const PlexLinkClosed();
    return found;
  }

  @override
  Future<({String url, String token})> reach(
    PlexLinkServer server, {
    bool elsewhere = false,
  }) async {
    if (refuse case final error?) throw error;
    reached.add(elsewhere);
    return (url: 'https://${server.name}.lan', token: 'token');
  }

  @override
  void close() {
    closed = true;
    if (!_closed.isCompleted) _closed.complete();
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class SetupServers extends FakeServers {
  SetupServers(this.library, {List<PlexLinkServer>? plex, this.using})
    : link = SetupLink(plex ?? [SetupPlexServer('Casa')]),
      super(const []);

  final SetupLibrary library;

  /// The server that is there already.
  final MusicServer? using;
  final SetupLink link;
  final removed = <String>[];
  final passwords = <String>[];

  @override
  Future<MusicServiceControllerState> build() async =>
      MusicServiceControllerState(servers: [?using], currentServer: using);

  @override
  MusicService? get service =>
      state.value?.currentServer == null ? null : library;

  // ignore: riverpod_lint/avoid_public_notifier_properties -- a fake's own record
  MusicServiceControllerState? get shown => state.value;

  @override
  Future<PlexLink> linkPlex() async => link;

  @override
  Future<void> login({
    required String name,
    required String url,
    required String username,
    required String password,
    String type = 'jellyfin',
    dynamic indexingOptions,
    RequestScope? attempt,
  }) {
    passwords.add(password);
    return super.login(
      name: name,
      url: url,
      username: username,
      password: password,
      type: type,
      attempt: attempt,
    );
  }

  @override
  Future<void> addSignedIn({
    required String name,
    required String url,
    required String type,
    required String token,
  }) async {
    final server = MusicServer(id: 'new', name: name, url: url, type: type);
    state = AsyncData(
      MusicServiceControllerState(servers: [server], currentServer: server),
    );
  }

  @override
  Future<void> removeServer(String id) async {
    removed.add(id);
    state = const AsyncData(MusicServiceControllerState());
  }
}

class KeptAnswers extends TasteAnswersController {
  KeptAnswers([this.before = TasteAnswers.none]);

  final TasteAnswers before;
  final kept = <(String, TasteAnswers)>[];

  @override
  Future<TasteAnswers> build() async => before;

  @override
  Future<void> keep(String serverId, TasteAnswers answers) async =>
      kept.add((serverId, answers));
}

final Uint8List _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// The system's window for a file, which has [chosen] in it.
class FakeCollectionFiles implements CollectionFiles {
  Uint8List? chosen;

  @override
  Future<Uint8List?> open() async => chosen;

  @override
  Future<bool> save(String name, Uint8List bytes) async => true;
}

class Setup {
  Setup(this.tester, this.servers, this.answers, this.container, this.covers);

  final WidgetTester tester;
  final SetupServers servers;
  final KeptAnswers answers;
  final ProviderContainer container;

  /// The covers that were asked for.
  final List<String> covers;

  SetupLibrary get library => servers.library;
  List<(String, TasteAnswers)> get kept => answers.kept;

  Collection get collection => container.read(collectionProvider);

  bool get isHome => find.text('the app').evaluate().isNotEmpty;

  Future<void> settle([int ms = 1500]) async {
    for (var i = 0; i < ms ~/ 50; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(String words) async {
    await tester.ensureVisible(find.text(words).first);
    await tester.pump();
    await tester.tap(find.text(words).hitTestable().first);
    await settle(800);
  }

  /// Presses something by what it is called aloud.
  Future<void> press(String name) async {
    final f = find.bySemanticsLabel(
      RegExp('^${RegExp.escape(name)}(,.*|\n.*)?\$'),
    );
    await tester.ensureVisible(f.first);
    await tester.pump();
    await tester.tap(f.hitTestable().first);
    await settle(800);
  }

  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await settle(800);
  }

  /// Through the Plex code to the first question.
  Future<void> connect() async {
    await tap('Plex');
    servers.link.typed.complete();
    await settle(6000);
  }

  /// To the end of the test: whatever waits is over.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }
}

/// The first run in a window of [size], over a stand-in for the app; with
/// [again] its questions alone, opened from there as the settings do.
Future<Setup> pumpWelcome(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  SetupServers? servers,
  double textScale = 1,
  bool reduceMotion = false,
  bool dark = false,
  bool reachable = true,
  String language = 'en',
  Future<Uint8List?> Function(String id)? cover,
  FakeCollectionFiles? files,
  TasteAnswers before = TasteAnswers.none,
  bool again = false,
  FakePermissions? permissions,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'language': language});
  // The page of the code.
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/url_launcher'),
    (_) async => true,
  );
  final saved = await SharedPreferences.getInstance();
  final added = servers ?? SetupServers(SetupLibrary());
  final answers = KeptAnswers(before);
  final covers = <String>[];
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(saved),
      permissionBackendProvider.overrideWithValue(
        permissions ?? FakePermissions(),
      ),
      deviceNetworkProvider.overrideWithValue(const WifiOnly()),
      localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
      collectionFilesProvider.overrideWithValue(files ?? FakeCollectionFiles()),
      musicServiceControllerProvider.overrideWith(() => added),
      tasteAnswersControllerProvider.overrideWith(() => answers),
      serverPingProvider.overrideWith((ref, server) async => reachable),
      artworkBytesProvider.overrideWith((ref, art) async {
        final id = '$art';
        covers.add(id);
        return cover == null ? _pixel : await cover(id);
      }),
    ],
  );
  addTearDown(container.dispose);
  container.listen(tasteAnswersControllerProvider, (_, _) {});
  final router = GoRouter(
    initialLocation: again ? '/' : WelcomePage.location,
    routes: [
      GoRoute(
        path: WelcomePage.location,
        builder: (_, _) => const WelcomePage(),
      ),
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: Builder(
            builder: (context) => GestureDetector(
              onTap: () => askTasteAgain(
                Navigator.of(context, rootNavigator: true),
                ScaffoldMessenger.of(context),
              ),
              child: const Text('the app'),
            ),
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (context, ref, _) => RepaintBoundary(
          key: const Key('shot'),
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: dark
                ? ThemeMode.dark
                : ref.watch(themeControllerProvider).mode,
            locale: ref.watch(languageControllerProvider),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: reduceMotion,
              ),
              child: child!,
            ),
          ),
        ),
      ),
    ),
  );
  final setup = Setup(tester, added, answers, container, covers);
  await setup.settle(500);
  if (again) await setup.tap('the app');
  return setup;
}
