// Home on fake lists, for the Home suites.

import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/shown_pins.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/home/home_screen.dart';
import 'package:flumael/views/home/providers/home_providers.dart';
import 'package:flumael/views/home/providers/home_taste.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';
import '../helpers/memory_database.dart';
import '../helpers/recording_player.dart';
import '../settings/server_fakes.dart';

const _long = ', a very long title (Deluxe Edition)';

MediaEntity homeAlbum(int i, {bool favourite = false, bool long = false}) =>
    MediaEntity(
      id: '${favourite ? 'fa' : 'al'}$i',
      name: '${favourite ? 'Fav' : 'Album'} $i${long ? _long : ''}',
      type: MediaItemType.album,
      artist: 'Artist${long ? _long : ''}',
      isFavorite: favourite,
    );

MediaEntity homeSong(int i, {String? albumId}) => MediaEntity(
  id: 'so$i',
  name: 'Song $i',
  type: MediaItemType.song,
  artist: 'Artist',
  album: albumId == null ? null : 'Record $albumId',
  albumId: albumId,
  playCount: 20 - i,
);

MediaEntity homeArtist(int i) => MediaEntity(
  id: 'ar$i',
  name: 'Singer $i',
  type: MediaItemType.artist,
  isFavorite: true,
);

MediaEntity homeGenre(int i) =>
    MediaEntity(id: 'ge$i', name: 'Genre $i', type: MediaItemType.genre);

ForYouFeed homeFeed(int n) => ForYouFeed(
  serverId: 'test',
  day: 0,
  listens: 0,
  mixes: [
    for (var i = 0; i < n; i++)
      ForYouMixResult(
        id: 'mix$i',
        kind: MixKind.dailyMix,
        title: 'Mix $i',
        artists: const ['Artist A', 'Artist B'],
        tracks: [for (var j = 0; j < 6; j++) homeSong(j)],
        coverAlbumIds: const ['al0', 'al1', 'al2'],
      ),
  ],
);

/// What each of Home's lists answers; a null one fails with [failure].
class HomeData {
  List<MediaEntity>? recent = [for (var i = 0; i < 21; i++) homeAlbum(i)];
  List<MediaEntity>? genres = [for (var i = 0; i < 5; i++) homeGenre(i)];
  List<MediaEntity>? played = [
    for (var i = 0; i < 4; i++) homeSong(i, albumId: 'r$i'),
  ];
  List<MediaEntity> mostPlayed = const [];
  List<MediaEntity> favouriteAlbums = const [];
  List<MediaEntity> favouriteArtists = const [];
  int mixes = 0;

  /// What Home suggests beside something.
  List<Suggestions> because = const [];
  bool friends = false;
  bool server = true;
  Object failure = StateError('server down');

  /// The track in the player, and whether it plays.
  MediaEntity? current;
  bool playing = true;

  /// What the server has in the albums.
  MusicService? service;

  /// Holds the mixes back, with none kept from before.
  Completer<void>? mixesGate;

  /// What is pinned; null: nothing is asked.
  List<MediaEntity>? pins;

  /// Whether the window has the sidebar.
  bool sidebar = false;

  /// The server the covers are asked of.
  String? serverId;

  /// The user's own server, which has the covers of the mixes.
  String? ownServerId;

  /// Holds "Most played" back.
  Completer<void>? playedGate;

  /// Holds "Recently added" back.
  Completer<void>? recentGate;

  /// The listening the genres are ordered by.
  Future<TasteProfile> taste = Future.value(TasteProfile.empty);

  List<MediaEntity> _answer(List<MediaEntity>? v) => v ?? (throw failure);
}

/// What a pumped Home did: the pages it opened, the queues it played.
class HomeRig {
  final opened = <Widget>[];

  /// The covers they were opened from.
  final from = <CoverStart>[];
  final plays = <(List<String>, int?)>[];

  /// The transport's: 'play', 'pause'.
  final transport = <String>[];
}

class _HomePlayer extends RecordingPlayer {
  _HomePlayer(this.rig, this.playing) : super(rig.plays);

  final HomeRig rig;
  final bool playing;

  @override
  Stream<PlaybackSnapshot> build() =>
      Stream.value(PlaybackSnapshot(playing: playing, playWhenReady: playing));

  @override
  void play() => rig.transport.add('play');

  @override
  void pause() => rig.transport.add('pause');
}

const _allSections = [
  'shortcuts',
  'friends',
  'recently_added',
  'for_you',
  'artists',
  'because',
  'most_played',
  'genres',
];

Future<HomeRig> pumpHome(
  WidgetTester tester,
  HomeData data, {
  required List<String> sections,
  double width = 390,
  double textScale = 1,
  FakeServers? controller,
  bool settle = true,
  bool pane = false,
}) async {
  tester.view.physicalSize = Size(width, 3400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'home_order': sections,
    'home_sections_disabled': [
      for (final id in _allSections)
        if (!sections.contains(id)) id,
    ],
  });
  final prefs = await SharedPreferences.getInstance();
  final rig = HomeRig();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      // Failures settle at once instead of being retried for seconds.
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        // No node opening a port inside a widget test.
        friendsControllerProvider.overrideWith(
          () => FakeFriends(
            FriendsState(
              loaded: true,
              data: FriendData(
                friends: [
                  if (data.friends) ...[
                    friend(1, 'Marco'),
                    friend(2, 'Giulia'),
                    friend(3, 'Sara'),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (controller != null) ...[
          musicServiceControllerProvider.overrideWith(() => controller),
          serverPingProvider.overrideWith((ref, _) async => true),
        ],
        isAuthenticatedProvider.overrideWithValue(data.server),
        currentServerIdProvider.overrideWithValue(data.serverId),
        ownServerIdProvider.overrideWithValue(data.ownServerId),
        if (data.pins case final pins?)
          shownPinsProvider.overrideWithValue(pins),
        currentTrackProvider.overrideWith(
          (ref) => Stream<PlayableTrack?>.value(switch (data.current) {
            null => null,
            final t => PlayableTrack(
              track: t,
              mediaId: t.id,
              playSessionId: 's',
              playbackSource: 'Streaming',
            ),
          }),
        ),
        playerControllerProvider.overrideWith(
          () => _HomePlayer(rig, data.playing),
        ),
        if (data.service case final service?) ...[
          musicServiceProvider.overrideWithValue(service),
          catalogueServiceProvider.overrideWithValue(service),
        ],
        recentlyAddedAlbumsProvider.overrideWith((ref, limit) async {
          await data.recentGate?.future;
          return data._answer(data.recent);
        }),
        genreListProvider.overrideWith(
          (ref, limit) async => data._answer(data.genres),
        ),
        recentlyPlayedSongsProvider.overrideWith(
          (ref, limit) async => data._answer(data.played),
        ),
        mostPlayedSongsProvider.overrideWith((ref, limit) async {
          await data.playedGate?.future;
          return data.mostPlayed;
        }),
        favoriteAlbumsProvider.overrideWith(
          (ref, limit) async => data.favouriteAlbums,
        ),
        favoriteArtistsProvider.overrideWith(
          (ref, limit) async => data.favouriteArtists,
        ),
        becauseProvider.overrideWith((ref) async => data.because),
        forYouFeedProvider.overrideWith((ref) async {
          await data.mixesGate?.future;
          return homeFeed(data.mixes);
        }),
        tasteProfileProvider.overrideWith((ref) => data.taste),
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
          openFrom: (page, from) {
            rig.opened.add(page);
            rig.from.add(from);
          },
          sidebar: data.sidebar,
          child: pane
              ? PageBar(
                  bare: true,
                  builder: (_) => const SizedBox(),
                  child: const HomeScreen(),
                )
              : const HomeScreen(),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }
  return rig;
}
