// "Listen from": a tile for each music library, one tap to listen from
// another, and what the page says of the server in use.

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/known_libraries.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/library/providers/downloads_providers.dart';
import 'package:flumael/views/settings/pages/servers/server_settings_page.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'server_fakes.dart';

const _share = MusicServer(
  id: 'share',
  name: 'Living room',
  url: 'nas.lan/Music',
  type: 'samba',
);
const _plex = MusicServer(
  id: 'plex',
  name: 'Attic',
  url: 'http://plex.lan:32400',
  type: 'plex',
);

class _Servers extends FakeServers {
  _Servers(this.first, {List<MusicServer> servers = const [_share, _plex]})
    : super(servers);

  final MusicServer? first;

  MusicServiceControllerState _using(MusicServer? server) =>
      MusicServiceControllerState(servers: saved, currentServer: server);

  @override
  Future<MusicServiceControllerState> build() async => _using(first);

  @override
  Future<void> connectToServer(MusicServer server) async {
    used.add(server.id);
    state = AsyncData(_using(server));
  }

  @override
  Future<void> useLibrary(MusicServer server, String libraryId) async {
    chosen.add(libraryId);
    used.add(server.id);
    state = AsyncData(_using(server.copyWith(libraryId: libraryId)));
  }
}

class _Known extends KnownLibraries {
  @override
  Map<String, List<KnownLibrary>> build() => const {
    'plex': [
      KnownLibrary(id: '1', name: 'Records'),
      KnownLibrary(id: '2', name: 'Vinyl'),
    ],
  };

  @override
  Future<void> look() async {}
}

Future<(ProviderContainer, _Servers)> _pump(
  WidgetTester tester, {
  MusicServer? active = _share,
  List<MusicServer> servers = const [_share, _plex],
  Set<String> away = const {},
  int downloads = 0,
  Size size = const Size(393, 1000),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = _Servers(active, servers: servers);
  final container = ProviderContainer.test(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      musicServiceControllerProvider.overrideWith(() => controller),
      knownLibrariesProvider.overrideWith(_Known.new),
      serverPingProvider.overrideWith((ref, s) async => !away.contains(s.id)),
      downloadedTracksProvider.overrideWith(
        (ref) => [
          for (var i = 0; i < downloads; i++)
            MediaEntity(id: 's$i', name: 'Song $i', type: MediaItemType.song),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const ServerSettingsPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (container, controller);
}

SourceTile _tile(WidgetTester tester, String name) =>
    tester.widget<SourceTile>(find.widgetWithText(SourceTile, name));

late SharedPreferences prefs;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets('a tile for each library, and a tap listens from it', (
    tester,
  ) async {
    final (_, controller) = await _pump(tester);
    expect(find.text('Listen from'), findsOneWidget);
    expect(find.byType(SourceTile), findsNWidgets(3));
    expect(_tile(tester, 'Living room').inUse, isTrue);
    expect(find.text('In use'), findsOneWidget);
    final place = tester.getTopLeft(find.widgetWithText(SourceTile, 'Vinyl'));

    await tester.tap(find.text('Vinyl'));
    await tester.pumpAndSettle();
    // Server and library in one step, and nothing changes place.
    expect(controller.used, ['plex']);
    expect(controller.chosen, ['2']);
    expect(_tile(tester, 'Vinyl').inUse, isTrue);
    expect(_tile(tester, 'Records').inUse, isFalse);
    expect(_tile(tester, 'Living room').inUse, isFalse);
    expect(find.text('In use'), findsOneWidget);
    expect(tester.getTopLeft(find.widgetWithText(SourceTile, 'Vinyl')), place);
    expect(find.text('Answering'), findsOneWidget);
  });

  testWidgets('with no library chosen the first is played', (tester) async {
    await _pump(tester, active: _plex);
    expect(_tile(tester, 'Records').inUse, isTrue);
    expect(_tile(tester, 'Vinyl').inUse, isFalse);
  });

  testWidgets('the row of a folder says how far its reading is', (
    tester,
  ) async {
    final (container, _) = await _pump(tester);
    final indexing = container.read(localIndexingProvider.notifier);
    expect(find.text('Update'), findsOneWidget);

    indexing.startIndexing('share');
    await tester.pumpAndSettle();
    expect(find.text('Looking for files…'), findsOneWidget);
    expect(find.text('Update'), findsNothing);

    indexing.updateProgress(scanned: 1250, total: 5000);
    await tester.pumpAndSettle();
    expect(find.text('1,250 of 5,000 songs'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(_tile(tester, 'Living room').read, 0.25);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    indexing.finishIndexing('share');
    await tester.pumpAndSettle();
    expect(find.text('Read today'), findsOneWidget);
    expect(find.text('Update'), findsOneWidget);
    expect(_tile(tester, 'Living room').read, isNull);
  });

  testWidgets("another server's reading does not show on this one", (
    tester,
  ) async {
    final (container, _) = await _pump(tester);
    container.read(localIndexingProvider.notifier)
      ..startIndexing('other')
      ..updateProgress(scanned: 1, total: 2);
    await tester.pumpAndSettle();
    expect(find.text('Stop'), findsNothing);
    expect(_tile(tester, 'Living room').read, isNull);
  });

  testWidgets('one in use that is away is said first, with what is left', (
    tester,
  ) async {
    await _pump(
      tester,
      active: _plex,
      away: {'plex'},
      downloads: 148,
      size: const Size(393, 1400),
    );
    expect(find.text('Attic is not answering'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('New address'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(find.text('148 songs, always here'), findsOneWidget);
    expect(top('Living room'), greaterThan(top('Meanwhile, listen from')));
    expect(top('Records'), greaterThan(top('Living room')));
    expect(find.text('In use'), findsNothing);
    expect(find.text('Not answering'), findsNWidgets(3));
  });

  testWidgets('one alone takes the whole width', (tester) async {
    await _pump(tester, servers: const [_share]);
    expect(tester.getSize(find.byType(SourceTile)).width, 353);
  });

  testWidgets('no server in use: one of them is chosen', (tester) async {
    final (_, controller) = await _pump(tester, active: null);
    expect(find.text('No music in use. Choose one here.'), findsOneWidget);
    await tester.tap(find.widgetWithText(SourceTile, 'Living room'));
    await tester.pumpAndSettle();
    expect(controller.used, ['share']);
  });

  testWidgets('"Add" asks where the music is', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Where is your music?'), findsOneWidget);
    expect(find.text('Jellyfin'), findsOneWidget);
  });

  for (final width in [340.0, 393.0, 700.0, 1100.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('$width wide, text at $scale: nothing overflows', (
        tester,
      ) async {
        for (final away in [
          <String>{},
          {'share'},
        ]) {
          await _pump(
            tester,
            away: away,
            downloads: 3,
            size: Size(width, 1600),
            scale: scale,
          );
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
