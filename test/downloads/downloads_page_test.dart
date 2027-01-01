import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/library/pages/downloads_page.dart';
import 'package:flumael/views/library/widgets/selection_bar.dart';
import 'package:flumael/views/settings/pages/storage/providers/storage_picker_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_database.dart';
import '../helpers/real_fonts.dart';
import '../helpers/recording_player.dart';

/// The Downloads page finds everything on disk (albums, playlists, mixes,
/// single tracks, auto-downloads), shows what is running or queued and lets it
/// be stopped, and has a way on when it is empty.

const _server = MusicServer(
  id: 'srv1',
  name: 'Home',
  url: 'http://h',
  type: 'plex',
);

MediaEntity _song(String id, {String? albumId}) => MediaEntity(
  id: id,
  name: 'Song $id',
  type: MediaItemType.song,
  albumId: albumId,
);

const _album = MediaEntity(id: 'al1', name: 'Blue', type: MediaItemType.album);
const _playlist = MediaEntity(
  id: 'pl1',
  name: 'Evening',
  type: MediaItemType.playlist,
);

class _Controller extends MusicServiceController {
  @override
  Future<MusicServiceControllerState> build() async =>
      const MusicServiceControllerState(
        servers: [_server],
        currentServer: _server,
      );
}

class _Cache extends CacheController {
  @override
  void build() {}
}

class _Downloads extends DownloadService {
  _Downloads({
    this.snapshots = const [],
    this.tracks = const [],
    this.batches = const {},
    this.names = const {},
    this.wait,
  });

  final DownloadWait? wait;

  final List<AlbumSnapshot> snapshots;
  final List<MediaEntity> tracks;
  final Map<String, Set<String>> batches;
  final Map<String, String> names;
  final canceled = <String?>[];
  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  var canceledAll = 0;

  @override
  DownloadState build() => DownloadState(
    progress: {
      for (final ids in batches.values)
        for (final id in ids) id: 0.0,
    },
    batches: batches,
    batchNames: names,
    waiting: wait,
    fullyDownloadedIds: {for (final t in tracks) t.id},
  );

  @override
  Future<List<AlbumSnapshot>> getAllAlbumSnapshots() async => snapshots;

  @override
  List<MediaEntity> downloadedTracksSync() => tracks;

  @override
  int downloadedBytesSync(Iterable<String> itemIds) => 0;

  @override
  bool isTrackDownloadedSync(String itemId) =>
      tracks.any((t) => t.id == itemId);

  @override
  void cancelBatch([String? batchId]) => canceled.add(batchId);

  final removed = <String>[];

  @override
  Future<void> deleteTracks(List<MediaEntity> tracks) async =>
      removed.addAll(tracks.map((t) => t.id));

  @override
  void cancelAllBatches() => canceledAll++;

  /// A batch starting, progressing or finishing while the page is open.
  void setBatches(
    Map<String, Set<String>> next, {
    Map<String, String> names = const {},
    double progress = 0,
  }) => state = state.copyWith(
    batches: next,
    batchNames: names,
    progress: {
      for (final ids in next.values)
        for (final id in ids) id: progress,
    },
  );
}

void main() {
  setUpAll(loadRealFonts);

  late _Downloads downloads;
  late List<(List<String>, int?)> plays;

  Future<void> pump(
    WidgetTester tester,
    _Downloads d, {
    double width = 900,
    double textScale = 1,
    Map<String, Object> prefs = const {},
  }) async {
    downloads = d;
    plays = [];
    tester.view.physicalSize = Size(width, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(prefs);
    final stored = await SharedPreferences.getInstance();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Stack(
            children: [
              DownloadsPage(),
              // As the shell has it.
              Align(
                alignment: Alignment.bottomCenter,
                child: SelectionBar(hug: true),
              ),
            ],
          ),
        ),
        GoRoute(
          path: '/library',
          builder: (_, _) => const Text('LIBRARY PAGE'),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(stored),
          localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
          currentServerIdProvider.overrideWithValue(_server.id),
          ownServerIdProvider.overrideWithValue(_server.id),
          musicServiceControllerProvider.overrideWith(_Controller.new),
          downloadServiceProvider.overrideWith(() => d),
          cacheControllerProvider.overrideWith(_Cache.new),
          offlineSizesByServerProvider.overrideWith((ref) async => const []),
          currentTrackProvider.overrideWith(
            (ref) => Stream<PlayableTrack?>.value(null),
          ),
          playerControllerProvider.overrideWith(() => RecordingPlayer(plays)),
          artworkPathProvider.overrideWith((ref, r) async => null),
          artworkBytesProvider.overrideWith((ref, r) async => null),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).first);
    await tester.pumpAndSettle();
  }

  testWidgets('a single track with no downloaded album is under Songs', (
    tester,
  ) async {
    await pump(tester, _Downloads(tracks: [_song('solo'), _song('other')]));
    await tab(tester, 'Songs');
    await tester.tap(find.text('Song other'));
    await tester.pumpAndSettle();
    // By name, as the page's order says.
    expect(plays.single.$1, ['other', 'solo']);
    expect(plays.single.$2, 0);
  });

  testWidgets('the songs are searched by name, artist and album, and ordered', (
    tester,
  ) async {
    await pump(
      tester,
      _Downloads(
        tracks: [
          _song('a').copyWith(artist: 'Élan', productionYear: 2001),
          _song('b').copyWith(album: 'Harbour', productionYear: 1990),
          _song('c').copyWith(artist: 'elan', productionYear: 2020),
        ],
      ),
    );
    await tab(tester, 'Songs');
    await tester.enterText(find.byType(TextField), 'ELAN');
    await tester.pumpAndSettle();
    expect(find.text('Song b'), findsNothing);
    await tester.tap(find.text('Play'));
    expect(plays.single.$1, ['a', 'c']);

    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year').last);
    await tester.pumpAndSettle();
    plays.clear();
    await tester.tap(find.text('Play'));
    expect(plays.single.$1, ['c', 'a'], reason: 'the newest first');

    await tester.enterText(find.byType(TextField), 'nothing like it');
    await tester.pumpAndSettle();
    expect(find.text('No results for “nothing like it”'), findsOneWidget);
    // The field is still there to change the words in.
    expect(find.byType(TextField), findsOneWidget);
    await tab(tester, 'Albums');
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('songs are picked, queued, or taken off the device', (
    tester,
  ) async {
    await pump(
      tester,
      _Downloads(tracks: [_song('a'), _song('b'), _song('c')]),
      width: 1200,
    );
    await tab(tester, 'Songs');
    Future<void> pick(String name) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.tap(find.text(name));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    await pick('Song a');
    await pick('Song c');
    expect(plays, isEmpty);
    expect(find.text('2 songs'), findsOneWidget);
    expect(find.text('Add to queue'), findsOneWidget);
    // They are all here.
    expect(find.text('Download'), findsNothing);

    await tester.tap(find.text('Remove download'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('2 songs will be removed from this device.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();
    expect(downloads.removed, ['a', 'c']);

    await pick('Song b');
    await tab(tester, 'Albums');
    await tab(tester, 'Songs');
    expect(find.text('Add to queue'), findsNothing);
  });

  testWidgets('a downloaded playlist is under Playlists, not Albums', (
    tester,
  ) async {
    await pump(
      tester,
      _Downloads(
        snapshots: [
          AlbumSnapshot(
            album: _album,
            tracks: [_song('a', albumId: 'al1')],
          ),
          AlbumSnapshot(album: _playlist, tracks: [_song('b')]),
        ],
        tracks: [
          _song('a', albumId: 'al1'),
          _song('b'),
        ],
      ),
    );
    expect(find.text('Blue'), findsWidgets);
    expect(find.text('Evening'), findsNothing);
    await tab(tester, 'Playlists');
    expect(find.text('Evening'), findsWidgets);
    expect(find.text('Blue'), findsNothing);
  });

  testWidgets('the running download is a row, with how many wait after it', (
    tester,
  ) async {
    await pump(
      tester,
      _Downloads(
        batches: {
          'al1': {'x1', 'x2'},
          'pl1': {'y1'},
        },
        names: {'al1': 'Blue', 'pl1': 'Evening'},
      ),
    );
    expect(find.text('Blue'), findsOneWidget);
    expect(find.text('Downloading 1 of 2 songs'), findsOneWidget);
    expect(find.text('Evening'), findsNothing);
    expect(find.text('1 waiting'), findsOneWidget);

    await tester.tap(find.byTooltip('Stop Blue'));
    await tester.pumpAndSettle();
    expect(downloads.canceled, ['al1']);

    await tester.tap(find.text('Stop all'));
    await tester.pumpAndSettle();
    expect(downloads.canceledAll, 1);
  });

  testWidgets('a download that waits says for what', (tester) async {
    await pump(
      tester,
      _Downloads(
        batches: {
          'al1': {'x1', 'x2'},
        },
        names: {'al1': 'Blue'},
        wait: DownloadWait.wifi,
      ),
    );
    expect(find.text('Blue'), findsOneWidget);
    expect(find.text('Waiting for Wi-Fi'), findsOneWidget);
    expect(find.text('Downloading 1 of 2 songs'), findsNothing);
  });

  testWidgets('what is here is said by its size alone', (tester) async {
    await pump(tester, _Downloads());
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining(RegExp(r'^[^,]*, from Home$')), findsOneWidget);
    expect(find.textContaining(' of '), findsNothing);
  });

  testWidgets('an empty page leads to the Library', (tester) async {
    await pump(tester, _Downloads());
    expect(find.text('Browse the Library'), findsOneWidget);
    await tester.tap(find.text('Browse the Library'));
    await tester.pumpAndSettle();
    expect(find.text('LIBRARY PAGE'), findsOneWidget);
  });

  testWidgets('Play takes only what is on the device, in the order shown', (
    tester,
  ) async {
    const later = MediaEntity(
      id: 'al2',
      name: 'Red',
      type: MediaItemType.album,
    );
    await pump(
      tester,
      _Downloads(
        snapshots: [
          AlbumSnapshot(album: later, tracks: [_song('r1'), _song('r2')]),
          AlbumSnapshot(album: _album, tracks: [_song('b1')]),
        ],
        tracks: [_song('b1'), _song('r2')],
      ),
    );
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(plays.single.$1, ['b1', 'r2']);
  });

  for (final width in [390.0, 900.0]) {
    testWidgets('a download opens its space and closes it again, at $width', (
      tester,
    ) async {
      final d = _Downloads(
        snapshots: [
          AlbumSnapshot(
            album: _album,
            tracks: [_song('a', albumId: 'al1')],
          ),
        ],
        tracks: [_song('a', albumId: 'al1')],
      );
      await pump(tester, d, width: width);
      double tabs() => tester.getTopLeft(find.text('Songs')).dy;
      expect(find.text('Stop'), findsNothing);
      final idle = tabs();

      d.setBatches(
        {
          'pl1': {'y1', 'y2'},
        },
        names: {'pl1': 'Northbound'},
        progress: 0.4,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final halfway = tabs();
      await tester.pumpAndSettle();
      expect(find.text('Northbound'), findsOneWidget);
      expect(tabs(), greaterThan(idle));
      expect(halfway, inExclusiveRange(idle, tabs()), reason: 'it jumped');
      // One batch has its own Stop: there is no "all" to stop.
      expect(find.text('Stop all'), findsNothing);
      expect(find.textContaining('waiting'), findsNothing);

      d.setBatches(const {});
      await tester.pumpAndSettle();
      expect(find.text('Northbound'), findsNothing);
      expect(tabs(), idle);
    });
  }

  testWidgets('it fits a phone and a desktop, larger text too', (tester) async {
    for (final width in [360.0, 390.0, 1280.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        await pump(
          tester,
          _Downloads(
            snapshots: [
              AlbumSnapshot(album: _album, tracks: [_song('a')]),
            ],
            tracks: [_song('a')],
            batches: {
              'al9': {'x1', 'x2'},
              'pl1': {'y1'},
            },
            names: {
              'al9': 'Il lungo inverno che non finisce mai (Deluxe Edition)',
              'pl1': 'Evening',
            },
          ),
          width: width,
          textScale: scale,
        );
        expect(tester.takeException(), isNull, reason: '$width, $scale');
      }
    }
  });
}
