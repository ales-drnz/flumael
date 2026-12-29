// An open album or playlist page follows live library changes:
// a batch naming the album/playlist or one of its tracks reads the list
// again and swaps it in place — the old rows stay until the new ones are
// there, no loading shape — and a batch naming something else asks for nothing.
import 'dart:async';

import 'package:flumael/infrastructure/domain/library_changes.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/controllers/paged_data_controller.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/playlist_page.dart';
import 'package:flumael/views/library/providers/playlist_entity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';
import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';
import '../helpers/recording_player.dart';

const _album = MediaEntity(
  id: 'al1',
  name: 'Glass',
  type: MediaItemType.album,
  artist: 'Neon Harbour',
);

const _playlist = MediaEntity(
  id: 'pl1',
  name: 'Evening',
  type: MediaItemType.playlist,
);

MediaEntity _track(String id, String name, int n) => MediaEntity(
  id: id,
  name: name,
  type: MediaItemType.song,
  artist: 'Neon Harbour',
  album: 'Glass',
  albumId: 'al1',
  indexNumber: n,
);

/// The server's track list, which a test changes behind the page's back,
/// and how often it was asked for.
class _Server {
  List<MediaEntity> tracks = [
    _track('t1', 'Harbour Lights', 1),
    _track('t2', 'Low Tide', 2),
  ];
  int reads = 0;

  /// While set, a read waits for it.
  Completer<void>? gate;

  Future<List<MediaEntity>> read() async {
    reads++;
    final g = gate;
    if (g != null) await g.future;
    return tracks;
  }
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Server server,
  Widget screen,
) async {
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentServerIdProvider.overrideWithValue(null),
        ownServerIdProvider.overrideWithValue(null),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        musicServiceProvider.overrideWithValue(FakeMusicService()),
        catalogueServiceProvider.overrideWithValue(FakeMusicService()),
        playerControllerProvider.overrideWith(RecordingPlayer.new),
        currentTrackProvider.overrideWith(
          (ref) => Stream<PlayableTrack?>.value(null),
        ),
        friendsControllerProvider.overrideWith(FakeFriends.new),
        itemEntityProvider.overrideWith((ref, id) async => _album),
        albumTracksProvider.overrideWith((ref, id) => server.read()),
        playlistEntityProvider.overrideWith((ref, id) async => _playlist),
        playlistTracksProvider.overrideWith((ref, id) => server.read()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return ProviderScope.containerOf(tester.element(find.byWidget(screen)));
}

void _publish(ProviderContainer c, LibraryChange change) =>
    c.read(libraryLiveChangesProvider.notifier).publish(change);

void main() {
  final pages = <String, Widget>{
    'album': const AlbumPage(id: 'al1', album: _album),
    'playlist': const PlaylistPage(id: 'pl1', playlist: _playlist),
  };
  final ownIds = {'album': 'al1', 'playlist': 'pl1'};

  for (final MapEntry(key: kind, value: screen) in pages.entries) {
    group('the $kind page', () {
      testWidgets('a change to one of its tracks swaps the list in place', (
        tester,
      ) async {
        final server = _Server();
        final c = await _pump(tester, server, screen);
        expect(find.text('Low Tide'), findsOneWidget);
        expect(server.reads, 1);

        // Renamed on another device; the answer is held back.
        server.tracks = [
          _track('t1', 'Harbour Lights', 1),
          _track('t2', 'Low Tide (Live)', 2),
        ];
        server.gate = Completer<void>();
        _publish(c, const LibraryChange(updated: {'t2'}));
        await tester.pump();
        expect(server.reads, 2);

        // While it is asked for, the old rows stay — no loading shape.
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Low Tide'), findsOneWidget);
        expect(find.text('Harbour Lights'), findsOneWidget);
        expect(find.byType(LoadingRows), findsNothing);

        server.gate!.complete();
        await tester.pump();
        await tester.pump();
        expect(find.text('Low Tide (Live)'), findsOneWidget);
        expect(find.text('Low Tide'), findsNothing);
        expect(find.text('Harbour Lights'), findsOneWidget);
        expect(find.byType(LoadingRows), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a change to the $kind itself reads its tracks again', (
        tester,
      ) async {
        final server = _Server();
        final c = await _pump(tester, server, screen);
        server.tracks = [_track('t1', 'Harbour Lights', 1)];
        _publish(c, LibraryChange(updated: {ownIds[kind]!}));
        await tester.pump();
        await tester.pump();
        expect(server.reads, 2);
        expect(find.text('Low Tide'), findsNothing);
        expect(find.text('Harbour Lights'), findsOneWidget);
      });

      testWidgets('a change to something else asks for nothing', (
        tester,
      ) async {
        final server = _Server();
        final c = await _pump(tester, server, screen);
        _publish(
          c,
          const LibraryChange(
            updated: {'other'},
            userData: {'t9'},
            listsChanged: true,
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(server.reads, 1);
      });
    });
  }

  group('PagedDataController.replaceItems', () {
    testWidgets('puts the list on screen as one page, and overtakes a fetch '
        'in flight', (tester) async {
      final fetch = Completer<List<int>>();
      final updates = <List<int>>[];
      final pager = PagedDataController<int>(
        fetchPage: (_) => fetch.future,
        onItemsUpdated: updates.add,
      );
      pager.raw.fetchNextPage();
      expect(pager.raw.value.isLoading, isTrue);

      pager.replaceItems([4, 5, 6]);
      expect(pager.raw.value.items, [4, 5, 6]);
      expect(pager.raw.value.isLoading, isFalse);
      expect(pager.raw.value.hasNextPage, isFalse);
      expect(pager.isLastPage, isTrue);
      expect(updates.last, [4, 5, 6]);

      // The overtaken page lands nowhere.
      fetch.complete([1, 2]);
      await tester.pump();
      expect(pager.raw.value.items, [4, 5, 6]);
      expect(updates, hasLength(1));
      pager.dispose();
    });
  });
}
