import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/router.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/sharing_rules.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/widgets/album_tint_scope.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/shared/providers/app_notifications.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/utils/cover_color.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/welcome/welcome_gate.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../tool/showcase/showcase.dart';
import '../helpers/memory_database.dart';
import '../notifications/notifications_test.dart' show FakeBackend;
import 'first_run_library.dart';
import 'showcase_covers.dart';
import 'showcase_library.dart';
import 'showcase_people.dart';
import 'showcase_player.dart';

/// The desktop showcase window, as the README's recordings show it.
const Size desktopShowcaseSize = Size(1440, 900);

/// The app's language: the README's is English, the stores have both.
String get showcaseLocale => Platform.environment['SHOWCASE_LOCALE'] ?? 'en';

/// The app's own words in that language, for a scene to find its buttons by.
AppLocalizations get showcaseText =>
    lookupAppLocalizations(Locale(showcaseLocale));

/// The phone showcase screen.
const Size phoneShowcaseSize = Size(412, 915);

/// The app's fonts and the Material icons, which `flutter test` replaces
/// with boxes.
Future<void> loadShowcaseFonts() async {
  final flutter =
      Platform.environment['FLUTTER_ROOT'] ??
      Platform.resolvedExecutable.split('/bin/cache/').first;
  for (final (family, files) in [
    (
      'GoogleSansFlex',
      [
        for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
          'assets/fonts/GoogleSansFlex-$w.ttf',
      ],
    ),
    (
      'GoogleSansFlexDisplay',
      [
        for (final w in ['SemiBold', 'Bold'])
          'assets/fonts/GoogleSansFlexDisplay-$w.ttf',
      ],
    ),
    (
      'MaterialIcons',
      ['$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'],
    ),
    ('CustomIcons', ['assets/icons/CustomIcons.ttf']),
    ('AppIcons', ['assets/icons/AppIcons.ttf']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(File(f).readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  }
}

/// What a scene may steer in the app it pumped.
class ShowcaseApp {
  const ShowcaseApp(this.router);

  final GoRouter router;
}

/// Pumps the whole app as `main` builds it — its shell, router and themes
/// — over the invented library, [player] and people, inside [scene]'s
/// stage, at [size]. [bars] is what a touch device's system keeps for itself.
/// With a [firstRun] it is the first launch: no server, and no friends.
Future<ShowcaseApp> pumpShowcaseApp(
  WidgetTester tester,
  ShowcasePlayer player, {
  required Scene scene,
  Size size = desktopShowcaseSize,
  bool dark = false,
  bool hosting = false,
  String? location,
  EdgeInsets? bars,
  FirstRun? firstRun,
  double textScale = 1,
  bool still = false,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: still);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  if (scene.touch) {
    // A phone or a tablet, whose keys are the volume.
    OpenPlayer.showsVolume = false;
    addTearDown(() => OpenPlayer.showsVolume = true);
    final room = bars ?? const EdgeInsets.only(top: 36, bottom: 20);
    final insets = FakeViewPadding(top: room.top, bottom: room.bottom);
    tester.view
      ..padding = insets
      ..viewPadding = insets;
  }
  addTearDown(tester.view.reset);
  // Shorter than what the unmount below pumps, so its timers have fired.
  coverColorGrace = const Duration(seconds: 1);
  addTearDown(() => coverColorGrace = const Duration(minutes: 2));

  final covers = <String, Uint8List>{};
  final colours = <String, Color>{};
  final portraits = <Uint8List>[];
  await tester.runAsync(() async {
    for (final (i, a) in albums.indexed) {
      final bytes = covers[a.id] = await coverOf(i);
      if (await coverColorOf(bytes) case final colour?) {
        colours[a.id] = colour;
      }
    }
    for (final (i, a) in artists.indexed) {
      covers[a.id] = await portraitOf(i + 3);
    }
    if (firstRun != null) {
      await FirstRunLibrary.pictures(covers);
      for (final a in FirstRunLibrary.albums) {
        if (await coverColorOf(covers[a.id]!) case final colour?) {
          colours[a.id] = colour;
        }
      }
    }
    for (final face in peopleFaces) {
      portraits.add(await portraitOf(face));
    }
  });
  // A playlist or a genre borrows one of the last albums' covers.
  String pictureOf(ArtworkRef ref) {
    final id = switch (ref) {
      SingleArtworkRef(:final itemId) => itemId,
      CompositeArtworkRef(:final compositeId) => compositeId,
    };
    return covers.containsKey(id)
        ? id
        : 'album${albums.length - 1 - id.codeUnits.last % 7}';
  }

  final library = ShowcaseLibrary(covers);
  final friends = showcaseFriends(
    covers,
    portraits,
    inMyRoom: hosting ? player.track : null,
  );
  SharedPreferences.setMockInitialValues({
    // Else the name is the machine's account.
    'room_settings': '{"name":"$me"}',
    'room_avatar_color': 4,
    WelcomeGate.prefKey: firstRun == null,
    SharingRules.prefKey: true,
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
      notificationBackendProvider.overrideWithValue(FakeBackend()),
      if (firstRun != null)
        ...firstRun.overrides(covers)
      else ...[
        friendsControllerProvider.overrideWith(() => friends),
        musicServiceControllerProvider.overrideWith(() => _Servers(library)),
        musicServiceProvider.overrideWithValue(library),
        catalogueServiceProvider.overrideWithValue(library),
        ownMusicServiceProvider.overrideWithValue(library),
        serverPingProvider.overrideWith((ref, server) async => true),
        isAuthenticatedProvider.overrideWithValue(true),
        forYouFeedProvider.overrideWith((ref) async => showcaseFeed()),
        pinsProvider.overrideWith(_Pins.new),
      ],
      if (hosting) roomHostProvider.overrideWith(ShowcaseRoom.new),
      downloadServiceProvider.overrideWith(_Downloads.new),
      cacheControllerProvider.overrideWith(_Cache.new),
      artworkPathProvider.overrideWith(
        (ref, r) async => 'showcase/${pictureOf(r)}',
      ),
      artworkBytesProvider.overrideWith((ref, r) async => covers[pictureOf(r)]),
      coverColorProvider.overrideWith(
        (ref, r) async => r == null ? null : colours[pictureOf(r)],
      ),
      ...player.overrides,
    ],
  );
  addTearDown(container.dispose);
  final router = container.read(routerProvider);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: ShowcaseStage(
        scene: scene,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          routerConfig: router,
          locale: Locale(showcaseLocale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AlbumTintScope(child: child!),
        ),
      ),
    ),
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
  await _warmUp(tester, scene);
  if (location != null) {
    router.go(location);
    await _warmUp(tester, scene);
  }
  scene.onFrame = (_, step) => player.advance(step);
  return ShowcaseApp(router);
}

/// Lets the pages land, their lists load and their covers decode, before
/// anything is captured. Not pumpAndSettle: a playing track never settles.
Future<void> _warmUp(WidgetTester tester, Scene scene) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    await scene.settleImages();
  }
  await tester.pump(const Duration(milliseconds: 500));
}

class _Servers extends MusicServiceController {
  _Servers(this._library);

  final MusicService _library;

  @override
  Future<MusicServiceControllerState> build() async =>
      const MusicServiceControllerState(
        servers: [showcaseServer],
        currentServer: showcaseServer,
      );
  @override
  MusicService? get service => _library;
  @override
  bool get isAuthenticated => true;
}

class _Pins extends PinsController {
  @override
  List<MediaEntity>? build() => pinned;
}

class _Downloads extends DownloadService {
  @override
  DownloadState build() => DownloadState(
    progress: {},
    fullyDownloadedIds: {for (final t in tracksOf(albums[4])) t.id},
  );
  @override
  Map<String, dynamic>? getDownloadInfo(String itemId) => null;
  @override
  Future<List<AlbumSnapshot>> getAllAlbumSnapshots() async => const [];
  @override
  Future<AlbumSnapshot?> getAlbumSnapshot(String albumId) async => null;
  @override
  bool isTrackDownloadedSync(String itemId) =>
      state.fullyDownloadedIds.contains(itemId);
}

class _Cache extends CacheController {
  @override
  void build() {}
}
