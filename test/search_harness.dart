// The search as the shell shows it, for the search suites: the real bar
// (whose field it is) above a page under the real [SearchOver].

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/widgets/shell_bar.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/navigation/widgets/sidebar.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/home/providers/home_providers.dart';
import 'package:flumael/views/search/catalogue_providers.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flumael/views/search/recent_searches.dart';
import 'package:flumael/views/search/search_over.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/memory_database.dart';
import 'helpers/recording_player.dart';

/// The library being browsed.
final _browsed = NotifierProvider<_Browsed, (String?, MusicService)>(
  () => throw UnimplementedError(),
);

class _Browsed extends Notifier<(String?, MusicService)> {
  _Browsed(this._first);
  final MusicService _first;

  @override
  (String?, MusicService) build() => (null, _first);

  set library((String?, MusicService) next) => state = next;
}

/// What a pumped search did: the pages it opened, the queues it played.
class SearchRig {
  SearchRig(this.container, this.opened, this.plays);

  final ProviderContainer container;
  final List<Widget> opened;
  final List<(List<String>, int?)> plays;

  /// Browses [service] instead, as entering or leaving a room does.
  void browse(String id, MusicService service) =>
      container.read(_browsed.notifier).library = (id, service);

  GlobalSearch get search => container.read(globalSearchProvider.notifier);
}

Future<SearchRig> pumpSearch(
  WidgetTester tester, {
  MusicService? service,
  List<String> recent = const [],
  List<MediaEntity> played = const [],
  List<MediaEntity> arrivals = const [],
  List<MediaEntity> genres = const [],
  List<MediaEntity> artists = const [],
  List<Suggestions> nearby = const [],
  bool collecting = false,

  /// The user's own server: what is found is remembered for one alone.
  String? own,
  Widget page = const SizedBox(),
  double width = 900,
  double textScale = 1,
  Widget? side,
}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({RecentSearches.prefsKey: recent});
  final prefs = await SharedPreferences.getInstance();
  final library = service ?? NullMusicService();
  final opened = <Widget>[];
  final plays = <(List<String>, int?)>[];
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
      _browsed.overrideWith(() => _Browsed(library)),
      musicServiceProvider.overrideWith((ref) => ref.watch(_browsed).$2),
      catalogueServiceProvider.overrideWith((ref) => ref.watch(_browsed).$2),
      ownMusicServiceProvider.overrideWithValue(library),
      currentServerIdProvider.overrideWith((ref) => ref.watch(_browsed).$1),
      ownServerIdProvider.overrideWithValue(own),
      currentTrackProvider.overrideWith(
        (ref) => Stream<PlayableTrack?>.value(null),
      ),
      playerControllerProvider.overrideWith(() => RecordingPlayer(plays)),
      recentlyPlayedSongsProvider.overrideWith((ref, limit) async => played),
      catalogueGenresProvider.overrideWith((ref) async => genres),
      arrivalsProvider.overrideWith((ref) async => arrivals),
      if (artists.isNotEmpty)
        catalogueArtistsProvider.overrideWith((ref) async => artists),
      if (nearby.isNotEmpty) nearbyProvider.overrideWith((ref) async => nearby),
      if (collecting) collectingProvider.overrideWithValue(true),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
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
          open: opened.add,
          child: Scaffold(
            body: Column(
              children: [
                if (side != null)
                  SizedBox(width: Sidebar.width, height: 700, child: side),
                Expanded(
                  child: PageBar(
                    builder: (context) => side != null
                        ? const SizedBox(height: 24)
                        : ShellBar(
                            profile: false,
                            onProfile: () {},
                            section: ShellSection.home,
                            settings: false,
                            canPop: false,
                            onBack: () {},
                            onSettings: () {},
                          ),
                    child: SearchOver(field: side == null, child: page),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return SearchRig(container, opened, plays);
}
