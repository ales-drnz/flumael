// What the Settings pages do, rather than how they look:
//
// - Lowering the download limit below what is in use deletes songs at once
//   (`AutoSaveGb`), so it asks first, with the amount, and a cancel
//   changes nothing.
// - A Home section dragged down lands where it was dropped: the list gives
//   `onReorderItem` the index after removal, and `reorderSections` takes it
//   before.

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/device_space.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/room/room_library_service.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/settings/pages/home/home_settings_page.dart';
import 'package:flumael/views/settings/pages/playback/playback_page.dart';
import 'package:flumael/views/settings/pages/servers/server_detail_page.dart';
import 'package:flumael/views/settings/pages/storage/storage_page.dart';
import 'package:flumael/views/settings/pages/storage/widgets/erase_all_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';
import '../helpers/hidden_controls.dart';
import '../helpers/memory_database.dart';
import '../helpers/real_fonts.dart';

const _server = MusicServer(
  id: 'plex',
  name: 'Casa',
  url: 'http://example.invalid',
  type: 'plex',
);

class _Controller extends MusicServiceController {
  @override
  Future<MusicServiceControllerState> build() async =>
      const MusicServiceControllerState(servers: [_server]);
}

/// The server is in use.
class _InUse extends MusicServiceController {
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

  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  /// What the app saved by itself, over a limit of 2 GB.
  int automatic = 952 * 1024 * 1024;

  @override
  Future<int> autoSaveOver(int gb) async => automatic;
}

/// The engine, as far as the Playback page needs it: settings it applies.
class _Playback implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _HostLibrary extends NullMusicService implements RoomLibraryService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Favourites extends NullMusicService {
  bool away = false;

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
    if (away) throw Exception('HTTP 500');
    return const [
      MediaEntity(id: 'mine', name: 'Mine', type: MediaItemType.song),
    ];
  }
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  Widget page, {
  List<Override> overrides = const [],
  Size size = const Size(900, 1600),
  MusicServiceController Function() controller = _Controller.new,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_save_gb': 8});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      musicServiceControllerProvider.overrideWith(controller),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: page,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(loadRealFonts);

  group('Storage', () {
    const gb = 1024 * 1024 * 1024;
    late _Cache cache;

    List<Override> overridesFor({int freeGb = 612}) {
      cache = _Cache();
      return [
        cacheControllerProvider.overrideWith(() => cache),
        playbackServiceProvider.overrideWithValue(_Playback()),
        friendsControllerProvider.overrideWith(FakeFriends.new),
        listensHereProvider.overrideWith((_) async => 1284),
        storageUsageProvider.overrideWith(
          (ref) => const StorageUsage(
            servers: [
              ServerUsage(
                serverId: 'plex',
                asked: (bytes: 3 * gb, count: 500),
                automatic: (bytes: gb, count: 90),
                covers: (bytes: 77 * 1024 * 1024, count: 900),
              ),
            ],
          ),
        ),
        deviceSpaceReaderProvider.overrideWithValue(
          () async => DeviceSpace(free: freeGb * gb, total: 1000 * gb),
        ),
      ];
    }

    Future<void> choose(WidgetTester tester, String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    testWidgets('says what is used and what is left', (tester) async {
      for (final size in const [Size(900, 1600), Size(360, 1600)]) {
        await _pump(
          tester,
          const StoragePage(),
          overrides: overridesFor(),
          size: size,
        );
        expect(tester.takeException(), isNull);
        // The whole on top, and in what erasing everything takes away.
        expect(find.text('4.08 GB'), findsNWidgets(2));
        expect(find.text('used by Flumael, 612 GB free'), findsOneWidget);
        expect(find.text('500 songs'), findsOneWidget);
        // In the figures under the bar, and in its row.
        expect(find.text('77.0 MB'), findsNWidgets(2));
      }
    });

    testWidgets('says in figures what erasing everything takes away', (
      tester,
    ) async {
      for (final (size, lines) in const [
        (Size(900, 1600), 1),
        (Size(360, 1600), 2),
      ]) {
        await _pump(
          tester,
          const StoragePage(),
          overrides: overridesFor(),
          size: size,
        );
        expect(tester.takeException(), isNull);
        final words = ['server', 'saved', 'plays', 'friends'];
        final tops = {
          for (final word in words) tester.getTopLeft(find.text(word)).dy,
        };
        expect(tops, hasLength(lines));
        expect(find.text('1,284'), findsOneWidget);
      }
    });

    testWidgets('less than what is here asks first; cancel keeps it', (
      tester,
    ) async {
      final c = await _pump(
        tester,
        const StoragePage(),
        overrides: overridesFor(),
      );
      await choose(tester, '2 GB');
      expect(find.text('Keep 2 GB at most?'), findsOneWidget);
      await choose(tester, 'Cancel');
      expect(c.read(autoSaveGbProvider), 8);
    });

    testWidgets('a yes lowers it, down to nothing', (tester) async {
      final c = await _pump(
        tester,
        const StoragePage(),
        overrides: overridesFor(),
      );
      await choose(tester, 'No');
      expect(find.text('Stop saving the songs you play?'), findsOneWidget);
      await choose(tester, 'Delete');
      expect(c.read(autoSaveGbProvider), 0);
    });

    testWidgets('what deletes nothing asks nothing', (tester) async {
      final overrides = overridesFor();
      cache.automatic = 0;
      final c = await _pump(tester, const StoragePage(), overrides: overrides);
      await choose(tester, '32 GB');
      expect(find.byType(FlumaelSheetBody), findsNothing);
      expect(c.read(autoSaveGbProvider), 32);
    });
  });

  testWidgets('a Home section dragged down lands where it was dropped', (
    tester,
  ) async {
    final c = await _pump(tester, const HomeSettingsPage());
    final before = c.read(homeSettingsControllerProvider).sections;
    final moved = before.first;

    // Row pitch, measured rather than assumed.
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final first = tester.getCenter(find.text(before[0].label(l10n)));
    final second = tester.getCenter(find.text(before[1].label(l10n)));
    final pitch = second.dy - first.dy;

    final handle = find.byIcon(AppIcons.drag_indicator).first;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 50));
    // Two rows down: over the third row's lower half.
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, pitch * 2.2 / 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    final after = c.read(homeSettingsControllerProvider).sections;
    expect(after.indexOf(moved), 2);
    expect(after.sublist(0, 2), before.sublist(1, 3));
  });

  for (final (inUse, host) in [(true, false), (false, false), (true, true)]) {
    testWidgets('the mixes are recalibrated under the history, '
        '${host ? 'not from a host\'s library' : 'in use: $inUse'}', (
      tester,
    ) async {
      await _pump(
        tester,
        const HomeSettingsPage(),
        overrides: [
          ownServerIdProvider.overrideWithValue(inUse ? 'plex' : null),
          localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
          activeRoomLibraryProvider.overrideWithValue(
            host
                ? RoomBrowse(
                    serverId: 'room',
                    service: _HostLibrary(),
                    hostName: 'Ada',
                    hostColor: 0,
                    playlists: false,
                  )
                : null,
          ),
        ],
      );
      expect(find.text('Clear history'), findsOneWidget);
      final button = find.widgetWithText(FlumaelButton, 'Recalibrate');
      expect(button, inUse && !host ? findsOneWidget : findsNothing);
      if (!inUse || host) return;
      expect(
        tester.widget<FlumaelButton>(button).style,
        FlumaelButtonStyle.soft,
      );
    });
  }

  group('screen reader', () {
    // A semanticLabel equal to the title would replace the whole card: the
    // summary (how one is listening, how many effects are on) and the consequence of
    // removing a server would never be read.
    testWidgets('an entry card reads its summary with its title', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const PlaybackPage(),
        overrides: [playbackServiceProvider.overrideWithValue(_Playback())],
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final card = find.semantics.byLabel(
        RegExp('^${RegExp.escape(l10n.settingsEffectsCardTitle)}'),
      );
      expect(card, findsOne);
      expect(card.evaluate().single.label, contains(l10n.situationAsRecorded));
      expect(labelledPressablesHidingControls(tester), isEmpty);
      handle.dispose();
    });

    testWidgets('"Remove this server" says what it deletes', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const ServerDetailPage(serverId: 'plex'),
        overrides: [serverPingProvider.overrideWith((ref, _) async => true)],
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.semantics.byLabel(l10n.settingsServerRemoveTitle), findsOne);
      // What goes with it, in figures (nothing downloaded here: 0 MB).
      expect(
        find.semantics.byLabel(l10n.settingsServerRemoveNote('0 MB', '0 MB')),
        findsOne,
      );
      handle.dispose();
    });

    for (final inUse in [true, false]) {
      testWidgets('a server ${inUse ? '' : 'not '}in use: one line, then its '
          'choices', (tester) async {
        await _pump(
          tester,
          const ServerDetailPage(serverId: 'plex'),
          controller: inUse ? _InUse.new : _Controller.new,
          overrides: [
            serverPingProvider.overrideWith((ref, _) async => true),
            ownServerIdProvider.overrideWithValue('plex'),
            ownMusicServiceProvider.overrideWithValue(_Favourites()),
            localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
          ],
        );
        final l10n = await AppLocalizations.delegate.load(const Locale('en'));
        final said = inUse ? 'In use' : 'Not in use';
        expect(find.text('$said, answering, example.invalid'), findsOneWidget);
        // Beside the name, on the page's edge.
        final use = find.widgetWithText(FlumaelButton, l10n.settingsServersUse);
        if (inUse) {
          expect(use, findsNothing);
        } else {
          final name = tester.getRect(find.text('Casa').first);
          expect(tester.getRect(use).center.dy, closeTo(name.center.dy, 1));
          final page = tester.getRect(find.byType(RowGroup).first);
          expect(tester.getRect(use).right, page.right);
        }
        // The full red is for the question.
        for (final b in tester.widgetList<FlumaelButton>(
          find.byType(FlumaelButton),
        )) {
          expect(b.style, isNot(FlumaelButtonStyle.dangerFilled));
        }
      });
    }

    testWidgets('the favourites stay here only once it is said from where they '
        'start', (tester) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final service = _Favourites();
      final c = await _pump(
        tester,
        const ServerDetailPage(serverId: 'plex'),
        controller: _InUse.new,
        overrides: [
          serverPingProvider.overrideWith((ref, _) async => true),
          ownServerIdProvider.overrideWithValue('plex'),
          ownMusicServiceProvider.overrideWithValue(service),
          localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        ],
      );
      Future<void> press(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        // The database answers outside the test's own clock.
        await tester.runAsync(pumpEventQueue);
        await tester.pumpAndSettle();
      }

      await tester.scrollUntilVisible(
        find.text(l10n.favouritesOnDevice),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await press(l10n.favouritesOnDevice);
      expect(c.read(favouritesOnDeviceProvider), isFalse);
      // Both ways side by side or one over the other, the server's comes first.
      for (final (width, stacked) in [(500.0, false), (320.0, true)]) {
        tester.view.physicalSize = Size(width, 2400);
        await tester.pumpAndSettle();
        final server = tester.getRect(
          find.widgetWithText(FlumaelButton, l10n.favouritesFromServer),
        );
        final nothing = tester.getRect(
          find.widgetWithText(FlumaelButton, l10n.favouritesFromNothing),
        );
        expect(server.top < nothing.top, stacked, reason: '$width');
        if (!stacked) expect(server.left, lessThan(nothing.left));
        final words = tester.getRect(find.text(l10n.favouritesStart));
        expect(server.left, lessThanOrEqualTo(words.left), reason: '$width');
      }
      // A copy that fails is told, and the server's stay.
      service.away = true;
      await press(l10n.favouritesFromServer);
      expect(find.text(l10n.favouritesCopyFailed), findsOne);
      expect(c.read(favouritesOnDeviceProvider), isFalse);
      service.away = false;
      await press(l10n.commonTryAgain);
      expect(c.read(favouritesOnDeviceProvider), isTrue);
      expect(find.text(l10n.favouritesStart), findsNothing);
      // They are read when first asked for.
      c.read(favoritesRepositoryProvider);
      await tester.runAsync(pumpEventQueue);
      expect(
        c.read(favoritesRepositoryProvider).effectiveFavorite('mine'),
        isTrue,
      );

      // Back, and here again: nothing is asked a second time.
      await press(l10n.favouritesOnServer);
      expect(c.read(favouritesOnDeviceProvider), isFalse);
      await press(l10n.favouritesOnDevice);
      expect(c.read(favouritesOnDeviceProvider), isTrue);
    });
  });
}
