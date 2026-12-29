// Room mode as the guest sees it: the top bar's library switch, Home on
// the host's library, an album of the host's, the menu of its items, and
// what a tap does — an intent to the host, never playback of its own.
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/widgets/room_library_switch.dart';
import 'package:flumael/navigation/widgets/shell_bar.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/navigation/widgets/sidebar.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/room/room_library_service.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_button.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/home/home_screen.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/room/room_listener.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';
import '../helpers/memory_database.dart';
import 'room_fakes.dart';

MediaEntity _song(String id, {String album = 'al1'}) => MediaEntity(
  id: id,
  name: 'Song $id',
  type: MediaItemType.song,
  albumId: album,
  album: 'Brand New Eyes',
  artistId: 'ar1',
  artist: 'Paramore',
);

const _hostAlbum = MediaEntity(
  id: 'al1',
  name: 'Brand New Eyes',
  type: MediaItemType.album,
  artist: 'Paramore',
  artistId: 'ar1',
  productionYear: 2009,
);

/// Filip's library, as the room gives it to the guest.
class _HostLib extends RoomLibraryService {
  _HostLib()
    : super(
        client: () => null,
        serverId: fakeRoomServerId,
        hostName: () => 'Filip',
      );

  final calls = <String>[];

  /// What the host answers for its songs.
  static List<MediaEntity> hostSongs = [_song('s1').copyWith(playCount: 40)];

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
    calls.add('albums $sortBy');
    return isFavorite ? const [] : const [_hostAlbum];
  }

  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) async => const [
    MediaEntity(id: 'g1', name: 'Rock', type: MediaItemType.genre),
  ];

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
    calls.add('songs $sortBy $played');
    return hostSongs;
  }

  @override
  Future<MediaEntity?> getItem(String itemId) async => _hostAlbum;

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async => [
    _song('t1'),
    _song('t2'),
    _song('t3'),
  ];
}

class _Own extends NullMusicService {
  @override
  String get name => 'Casa';

  // The own library can build a radio; the host's items still offer none.
  @override
  ServiceCapabilities get capabilities =>
      const ServiceCapabilities(radio: true);
}

class _Controller extends MusicServiceController {
  @override
  Future<MusicServiceControllerState> build() async =>
      const MusicServiceControllerState(
        servers: [
          MusicServer(id: 'own', name: 'Casa', url: 'http://x', type: 'plex'),
        ],
        currentServer: MusicServer(
          id: 'own',
          name: 'Casa',
          url: 'http://x',
          type: 'plex',
        ),
      );

  @override
  bool get isAuthenticated => true;
}

/// The real player controller's routing, with no engine under it.
class _Player extends PlayerController {
  @override
  Stream<PlaybackSnapshot> build() =>
      Stream<PlaybackSnapshot>.value(const PlaybackSnapshot());
}

class _Downloads extends DownloadService {
  @override
  DownloadState build() => DownloadState(progress: {});
  @override
  bool isTrackDownloadedSync(String itemId) => false;
  @override
  bool isAlbumDownloadedSync(String albumId) => false;
}

late RoomModeGuest _guest;
late ProviderContainer _container;

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  RoomGuestState? guest,
  Size size = const Size(390, 1000),
  bool withBar = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  _guest = RoomModeGuest(guest, _HostLib());
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        friendsControllerProvider.overrideWith(FakeFriends.new),
        roomGuestProvider.overrideWith(() => _guest),
        musicServiceControllerProvider.overrideWith(_Controller.new),
        ownMusicServiceProvider.overrideWithValue(_Own()),
        playerControllerProvider.overrideWith(_Player.new),
        currentTrackProvider.overrideWith(
          (ref) => Stream<PlayableTrack?>.value(null),
        ),
        downloadServiceProvider.overrideWith(_Downloads.new),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Consumer(
          builder: (context, ref, _) {
            _container = ProviderScope.containerOf(context);
            return RoomListener(
              child: Scaffold(
                body: size.width >= 1040
                    ? Row(
                        children: [
                          SizedBox(
                            width: Sidebar.width,
                            child: Sidebar(
                              branch: ShellSection.home.branch,
                              canPop: false,
                              item: null,
                              onBack: () {},
                              onBranch: (_) {},
                              onLibrary: (_) {},
                              onPin: (_, _) {},
                            ),
                          ),
                          Expanded(child: page),
                        ],
                      )
                    : Column(
                        children: [
                          if (withBar)
                            ShellBar(
                              profile: false,
                              onProfile: () {},
                              section: ShellSection.home,
                              settings: false,
                              canPop: false,
                              onBack: () {},
                              onSettings: () {},
                            ),
                          Expanded(child: page),
                        ],
                      ),
              ),
            );
          },
        ),
      ),
    ),
  );
  // Kept alive the way the shell keeps them (the controller loads once).
  _container.listen(currentServerIdProvider, (_, _) {});
  _container.listen(musicServiceProvider, (_, _) {});
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('the top bar', () {
    testWidgets('on a phone: the picture of the host alone', (tester) async {
      await _pump(tester, const SizedBox(), guest: fakeGuestState());
      expect(find.byType(RoomLibrarySwitch), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RoomLibrarySwitch),
          matching: find.byType(RoomAvatar),
        ),
        findsOneWidget,
      );
      expect(find.text("Filip's library"), findsNothing);
      expect(
        find.bySemanticsLabel("Filip's library, Change library"),
        findsOne,
      );
    });

    testWidgets('wide: the library named; the menu switches to one\'s own', (
      tester,
    ) async {
      await _pump(
        tester,
        const SizedBox(),
        guest: fakeGuestState(),
        size: const Size(1280, 800),
      );
      expect(find.text("Filip's library"), findsOneWidget);
      expect(find.text("Search Filip's music"), findsOneWidget);
      // One's own pins would not open on the host's server.
      expect(find.text('Pinned'), findsNothing);
      await tester.tap(find.byType(RoomLibrarySwitch));
      await _settle(tester);
      expect(
        find.text('Songs you choose are added to the room'),
        findsOneWidget,
      );
      expect(
        find.text('If you play from it, you leave the room'),
        findsOneWidget,
      );
      await tester.tap(find.text('My library'));
      await _settle(tester);
      expect(_container.read(roomLibrarySourceProvider), LibrarySource.own);
      expect(_container.read(currentServerIdProvider), 'own');
      expect(find.text('My library'), findsOneWidget);
      expect(find.text("Search Filip's music"), findsNothing);
      expect(find.text('Search'), findsOneWidget);
      expect(find.text('Pinned'), findsOneWidget);
    });

    testWidgets('folded, it is the picture alone, as wide as the dock', (
      tester,
    ) async {
      await _pump(
        tester,
        const Center(child: RoomLibrarySwitch.alone()),
        guest: fakeGuestState(),
      );
      // Under the bar, which has it too.
      final alone = find.byType(DockAlone).last;
      expect(tester.getSize(alone), const Size.square(DockPill.height));
      expect(
        tester.getRect(
          find.descendant(of: alone, matching: find.byType(RoomAvatar)),
        ),
        tester.getRect(alone),
      );
      await tester.tap(alone);
      await _settle(tester);
      expect(find.text('My library'), findsOneWidget);
    });

    testWidgets('no switch outside a room, or with an older host', (
      tester,
    ) async {
      // The bar's own profile picture is one too.
      final switchAvatar = find.descendant(
        of: find.byType(RoomLibrarySwitch),
        matching: find.byType(RoomAvatar),
      );
      await _pump(tester, const SizedBox(), size: const Size(1280, 800));
      expect(switchAvatar, findsNothing);
      _guest.value = fakeGuestState(caps: null);
      await _settle(tester);
      expect(switchAvatar, findsNothing);
      expect(find.text('Search'), findsOneWidget);
    });
  });

  testWidgets('Home is the host library: its sections only, and says so', (
    tester,
  ) async {
    await _pump(
      tester,
      const HomeScreen(),
      guest: fakeGuestState(),
      size: const Size(390, 2400),
      withBar: false,
    );
    expect(find.text("You're browsing Filip's library"), findsOneWidget);
    expect(find.text('Recently added'), findsOneWidget);
    expect(find.text('Genres'), findsOneWidget);
    expect(find.text("Filip's most played"), findsOneWidget);
    for (final gone in [
      'For You',
      'Recently played',
      'Most played',
      'Favourite albums',
      'Favourite artists',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    // The host's list is just a list: no "All", no Play for all of it.
    final header = tester.widget<SectionHeader>(
      find.ancestor(
        of: find.text("Filip's most played"),
        matching: find.byType(SectionHeader),
      ),
    );
    expect(header.action, isNull);
  });

  group('the host\'s most played', () {
    tearDown(() => _HostLib.hostSongs = [_song('s1').copyWith(playCount: 40)]);

    testWidgets('only songs with plays', (tester) async {
      _HostLib.hostSongs = [
        _song('s1').copyWith(playCount: 40),
        _song('s2').copyWith(playCount: 0),
        _song('s3'),
      ];
      await _pump(
        tester,
        const HomeScreen(),
        guest: fakeGuestState(),
        size: const Size(390, 2400),
        withBar: false,
      );
      expect(find.text("Filip's most played"), findsOneWidget);
      expect(find.text('Song s1'), findsOneWidget);
      expect(find.text('Song s2'), findsNothing);
      expect(find.text('Song s3'), findsNothing);
      // Asked for played songs, by play count.
      expect(
        (_guest.service as _HostLib).calls,
        contains('songs ${SortField.playCount} ${PlayedFilter.played}'),
      );
    });

    testWidgets('nothing played: the section is not there', (tester) async {
      _HostLib.hostSongs = [_song('s2').copyWith(playCount: 0), _song('s3')];
      await _pump(
        tester,
        const HomeScreen(),
        guest: fakeGuestState(),
        size: const Size(390, 2400),
        withBar: false,
      );
      expect(find.text('Recently added'), findsOneWidget);
      expect(find.text("Filip's most played"), findsNothing);
      expect(find.text('Song s2'), findsNothing);
    });
  });

  group('an album of the host', () {
    Future<void> open(WidgetTester tester, RoomPermissions p) => _pump(
      tester,
      const AlbumPage(id: 'al1', album: _hostAlbum),
      guest: fakeGuestState(permissions: p),
      size: const Size(1280, 1000),
    );

    testWidgets('adds to the room or plays next; no heart, no download', (
      tester,
    ) async {
      await open(tester, RoomPermissions.canAdd);
      expect(find.text('Add to the room'), findsOneWidget);
      expect(find.byTooltip('Play next'), findsOneWidget);
      expect(find.text('Play'), findsNothing);
      expect(find.byTooltip('Shuffle'), findsNothing);
      expect(find.byTooltip('Download'), findsNothing);
      for (final gone in [
        AppIcons.download,
        AppIcons.favorite,
        AppIcons.favorite_line,
      ]) {
        expect(
          find.descendant(
            of: find.byType(AlbumPage),
            matching: find.byIcon(gone),
          ),
          findsNothing,
          reason: '$gone',
        );
      }

      await tester.tap(find.text('Add to the room'));
      await _settle(tester);
      expect(_guest.sent.single, isA<RoomAdd>());
      expect((_guest.sent.single as RoomAdd).itemIds, ['t1', 't2', 't3']);
      expect(find.text('3 songs added to the room'), findsOneWidget);

      await tester.tap(find.byTooltip('Play next'));
      await _settle(tester);
      expect(_guest.sent.last, isA<RoomAddNext>());
    });

    testWidgets('a tap on a row adds that one track, never plays here', (
      tester,
    ) async {
      await open(tester, RoomPermissions.canAdd);
      await tester.tap(find.text('Song t2'));
      await _settle(tester);
      expect(_guest.sent, hasLength(1));
      expect((_guest.sent.single as RoomAdd).itemIds, ['t2']);
      expect(_guest.left, 0);
    });

    testWidgets('without the add permission the host is asked, nothing sent', (
      tester,
    ) async {
      await open(tester, RoomPermissions.listenOnly);
      await tester.tap(find.text('Song t2'));
      await _settle(tester);
      expect(_guest.sent, isEmpty);
      expect(find.text('Ask Filip'), findsOneWidget);
    });
  });

  group('a swiped row of the host', () {
    Future<double> swipe(
      WidgetTester tester,
      RoomPermissions p,
      double dx,
    ) async {
      await _pump(
        tester,
        const AlbumPage(id: 'al1', album: _hostAlbum),
        guest: fakeGuestState(permissions: p),
      );
      final row = find.text('Song t2');
      final home = tester.getTopLeft(row).dx;
      final finger = await tester.startGesture(tester.getCenter(row));
      await finger.moveBy(Offset(dx / 2, 0));
      await finger.moveBy(Offset(dx / 2, 0));
      await tester.pump();
      final went = tester.getTopLeft(row).dx - home;
      await finger.up();
      await _settle(tester);
      return went;
    }

    testWidgets('to the right goes to the room, which says so once', (
      tester,
    ) async {
      expect(await swipe(tester, RoomPermissions.canAdd, 200), greaterThan(70));
      expect((_guest.sent.single as RoomAdd).itemIds, ['t2']);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('stays where it is without the permission to add', (
      tester,
    ) async {
      expect(await swipe(tester, RoomPermissions.listenOnly, 200), 0);
      expect(_guest.sent, isEmpty);
    });

    testWidgets('never becomes a favourite', (tester) async {
      expect(await swipe(tester, RoomPermissions.canAdd, -200), 0);
      expect(_guest.sent, isEmpty);
    });
  });

  group('the menu of a host item', () {
    Future<void> menu(WidgetTester tester, RoomPermissions p) async {
      await _pump(
        tester,
        Center(child: EntityMenuButton(entity: _song('t1'))),
        guest: fakeGuestState(permissions: p),
        size: const Size(900, 900),
        withBar: false,
      );
      await tester.tap(find.byType(EntityMenuButton));
      await _settle(tester);
    }

    testWidgets('room actions; "Play now" only with the controls', (
      tester,
    ) async {
      await menu(tester, RoomPermissions.canAdd);
      for (final label in [
        "Add to the room's queue",
        'Play next',
        'Go to artist',
        'Go to album',
        'View details',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Play now'), findsNothing);
      for (final gone in [
        'Add to favourites',
        'Add to playlist',
        'Download',
        'Add to queue',
        'Start radio',
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
    });

    testWidgets('with the controls, "Play now" plays it in the room', (
      tester,
    ) async {
      await menu(tester, RoomPermissions.all);
      await tester.tap(find.text('Play now'));
      await _settle(tester);
      expect(_guest.sent.single, isA<RoomPlayNow>());
      expect((_guest.sent.single as RoomPlayNow).itemIds, ['t1']);
    });

    testWidgets('listen only: adding is shown, greyed', (tester) async {
      await menu(tester, RoomPermissions.listenOnly);
      final add = tester.widget<MenuItemButton>(
        find.ancestor(
          of: find.text("Add to the room's queue"),
          matching: find.byType(MenuItemButton),
        ),
      );
      expect(add.onPressed, isNull);
    });
  });

  testWidgets('the names of what plays open the host\'s pages, and only while '
      'its library is the one browsed', (tester) async {
    const host = fakeRoomServerId;
    PlayableTrack of(String serverId) => PlayableTrack(
      track: const MediaEntity(
        id: 't1',
        name: 'Song',
        type: MediaItemType.song,
        artist: 'Paramore',
        artistId: 'ar1',
      ),
      mediaId: 'x',
      playSessionId: 'k',
      playbackSource: 'Streaming',
      room: RoomTrackRef(serverId: serverId, key: 'k'),
    );
    await _pump(
      tester,
      Column(
        children: [
          TrackByline(track: of(host), style: const TextStyle()),
          TrackByline(track: of('another'), style: const TextStyle()),
        ],
      ),
      guest: fakeGuestState(),
    );
    List<bool> open() => [
      for (final l in tester.widgetList<TextLink>(find.byType(TextLink)))
        l.onTap != null,
    ];
    expect(open(), [true, false]);
    _container.read(roomLibraryModeProvider.notifier).select(LibrarySource.own);
    await _settle(tester);
    expect(open(), [false, false]);
  });

  group('one\'s own music while a guest', () {
    Future<void> playOwn(WidgetTester tester) async {
      await _pump(
        tester,
        Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => ref
                .read(playerControllerProvider.notifier)
                .playAlbum([_song('mine').copyWith(name: 'Onde')]),
            child: const Text('play mine'),
          ),
        ),
        guest: fakeGuestState(),
        withBar: false,
      );
      // "My library" picked: what is played now is the user's own.
      _container
          .read(roomLibraryModeProvider.notifier)
          .select(LibrarySource.own);
      await _settle(tester);
      await tester.tap(find.text('play mine'));
      await _settle(tester);
    }

    testWidgets('asks "Leave the room?" first, and Stay stays', (tester) async {
      await playOwn(tester);
      expect(find.text('Leave the room?'), findsOneWidget);
      expect(
        find.textContaining("Filip can't play your songs. To listen to “Onde”"),
        findsOneWidget,
      );
      await tester.tap(find.text('Stay'));
      await _settle(tester);
      expect(_guest.left, 0);
      expect(_guest.sent, isEmpty);
      expect(_container.read(roomGuestProvider), isNotNull);
    });
  });
}
