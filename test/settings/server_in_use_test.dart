// The server in use on its page: while its library is read again the library's
// slice is the one bar there is, and another server chosen changes place with
// it.

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/servers/providers/server_settings_providers.dart';
import 'package:flumael/views/settings/pages/servers/server_settings_page.dart';
import 'package:flumael/views/settings/pages/servers/widgets/server_swap.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
  _Servers() : super(const [_share, _plex]);

  MusicServiceControllerState _using(MusicServer server) =>
      MusicServiceControllerState(servers: saved, currentServer: server);

  @override
  Future<MusicServiceControllerState> build() async => _using(_share);

  @override
  Future<void> connectToServer(MusicServer server) async =>
      state = AsyncData(_using(server));
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  bool reduce = false,
}) async {
  tester.view.physicalSize = const Size(900, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer.test(
    overrides: [
      musicServiceControllerProvider.overrideWith(_Servers.new),
      serverPingProvider.overrideWith((ref, _) async => true),
      activeLibrariesProvider.overrideWith((ref) async => const []),
      activeLibraryCountsProvider.overrideWith(
        (ref) async => (albums: 12, artists: 7, songs: 140),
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
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: child!,
        ),
        home: const ServerSettingsPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('the library slice says how far its reading is', (tester) async {
    final container = await _pump(tester);
    final indexing = container.read(localIndexingProvider.notifier);
    final before = tester.getSize(find.byType(ServerSettingsPage));
    final other = tester.getTopLeft(find.text('Attic'));

    indexing.startIndexing('share');
    await tester.pumpAndSettle();
    expect(find.text('Looking for files…'), findsOneWidget);
    expect(find.text('Update'), findsNothing);

    indexing.updateProgress(scanned: 1250, total: 5000);
    await tester.pumpAndSettle();
    expect(find.text('1,250 of 5,000 songs read'), findsOneWidget);
    // One way to stop it, and the figures stay where they are.
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('140'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(tester.getTopLeft(find.text('Attic')), other);
    expect(tester.getSize(find.byType(ServerSettingsPage)), before);

    indexing.finishIndexing('share');
    await tester.pumpAndSettle();
    expect(find.text('Update'), findsOneWidget);
    expect(find.textContaining('Read today'), findsOneWidget);
  });

  testWidgets('another server\'s reading does not show on this one', (
    tester,
  ) async {
    final container = await _pump(tester);
    container.read(localIndexingProvider.notifier)
      ..startIndexing('other')
      ..updateProgress(scanned: 1, total: 2);
    await tester.pumpAndSettle();
    expect(find.text('Stop'), findsNothing);
  });

  double opacityOf(WidgetTester tester, String id) => tester
      .widget<Opacity>(
        find
            .descendant(
              of: find.byKey(ValueKey(id)).last,
              matching: find.byType(Opacity),
            )
            .first,
      )
      .opacity;

  testWidgets('the server chosen and the one in use change places', (
    tester,
  ) async {
    await _pump(tester);
    final top = tester.getCenter(find.text('Living room')).dy;
    final low = tester.getCenter(find.text('Attic')).dy;
    expect(low, greaterThan(top));

    await tester.tap(find.text('Use'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    // Each is drawn on its way, and its place is empty.
    expect(opacityOf(tester, 'plex'), 0);
    expect(opacityOf(tester, 'share'), 0);
    expect(find.text('Attic'), findsNWidgets(2));
    await tester.pump(const Duration(milliseconds: 90));
    final flying = tester.getCenter(find.text('Attic').last).dy;
    expect(flying, inExclusiveRange(top, low));

    await tester.pumpAndSettle();
    expect(find.text('Attic'), findsOneWidget);
    expect(opacityOf(tester, 'plex'), 1);
    expect(tester.getCenter(find.text('Attic')).dy, closeTo(top, 1));
    expect(tester.getCenter(find.text('Living room')).dy, greaterThan(top));
    expect(find.byType(ServerSwap), findsOneWidget);
  });

  testWidgets('with reduced motion they are there at once', (tester) async {
    await _pump(tester, reduce: true);
    final top = tester.getCenter(find.text('Living room')).dy;
    await tester.tap(find.text('Use'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Attic'), findsOneWidget);
    expect(tester.getCenter(find.text('Attic')).dy, closeTo(top, 1));
    await tester.pumpAndSettle();
  });
}
