// A page or a widget of the Library on its own, for the Library suites.

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/library/widgets/selection_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';
import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';
import '../helpers/recording_player.dart';

/// The device's downloads, by hand.
class FakeDownloads extends DownloadService {
  FakeDownloads({this.here = const {}, this.progress = const {}});

  final Set<String> here;
  final Map<String, double> progress;

  @override
  DownloadState build() =>
      DownloadState(progress: progress, fullyDownloadedIds: here);

  @override
  bool isTrackDownloadedSync(String itemId) => here.contains(itemId);

  @override
  bool isAlbumDownloadedSync(String albumId) => false;
}

/// What a pumped page did: the pages it opened, the queues it played.
class LibraryRig {
  final opened = <Widget>[];
  final plays = <(List<String>, int?)>[];
}

Future<LibraryRig> pumpLibrary(
  WidgetTester tester,
  Widget child, {
  MusicService? service,
  List<Override> overrides = const [],
  Map<String, Object> prefs = const {},

  /// The user's own server, with what this device keeps of it.
  (String, LocalMusicDatabase)? own,
  FakeDownloads? downloads,
  RecordingPlayer? player,
  MediaEntity? playing,
  Size size = const Size(900, 1400),
  double textScale = 1,
  bool server = true,
  Duration? Function(int, Object)? retry,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final stored = await SharedPreferences.getInstance();
  final rig = LibraryRig();
  await tester.pumpWidget(
    ProviderScope(
      // A fresh scope per pump: overrides are read once per container.
      key: UniqueKey(),
      // A failure stays a failure: no retries behind the page's back.
      retry: retry ?? (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(stored),
        localMusicDatabaseProvider.overrideWithValue(
          own?.$2 ?? memoryDatabase(),
        ),
        isAuthenticatedProvider.overrideWithValue(server),
        currentServerIdProvider.overrideWithValue(null),
        ownServerIdProvider.overrideWithValue(own?.$1),
        musicServiceProvider.overrideWithValue(service ?? FakeMusicService()),
        catalogueServiceProvider.overrideWithValue(
          service ?? FakeMusicService(),
        ),
        playerControllerProvider.overrideWith(
          () => player ?? RecordingPlayer(rig.plays),
        ),
        currentTrackProvider.overrideWith(
          (ref) => Stream<PlayableTrack?>.value(
            playing == null
                ? null
                : PlayableTrack(
                    track: playing,
                    mediaId: 'file:///${playing.id}',
                    playSessionId: 's',
                    playbackSource: 'Streaming',
                  ),
          ),
        ),
        friendsControllerProvider.overrideWith(FakeFriends.new),
        downloadServiceProvider.overrideWith(
          () => downloads ?? FakeDownloads(),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: PageOpener(
          open: rig.opened.add,
          child: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                child,
                // As the shell has it.
                const Positioned(
                  left: SelectionBar.edge,
                  right: SelectionBar.edge,
                  bottom: SelectionBar.edge,
                  child: SelectionBar(hug: true),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await settle(tester);
  return rig;
}

/// A second of frames: a loading shape never settles by itself.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
