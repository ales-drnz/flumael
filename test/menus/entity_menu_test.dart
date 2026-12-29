import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/playlist_groups.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pin_store.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_button.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/collection/collection_file.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/sheets/cover_wall.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/artist_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';

/// The entity menu: one set of actions for every kind, each of which does
/// something, says so, and says so when it fails.
///
/// "Play next", "Add to queue", "Add to playlist" and "Download" are there for
/// every kind that has tracks; a genre's Play reads its tracks and not every
/// album; "Rename playlist" works wherever the playlist is; "Delete playlist"
/// asks first, and hides nothing when the server refuses.

class _Music extends FakeMusicService {
  bool downloads = true;

  @override
  ServiceCapabilities get capabilities =>
      ServiceCapabilities(downloads: downloads, radio: supportsRadio);

  final genreTracksCalls = <String>[];
  final genreAlbumsCalls = <String>[];
  final renameCalls = <(String, String)>[];
  final deleteCalls = <String>[];
  final artists = <MediaEntity>[];

  @override
  Future<List<MediaEntity>> getArtists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool isFavorite = false,
    PlayedFilter played = PlayedFilter.any,
    bool enrich = true,
  }) async => [
    for (final a in artists)
      if (a.name.toLowerCase().contains(searchTerm!.toLowerCase())) a,
  ];
  final created = <(String, List<String>?)>[];
  Object? deleteError;
  Object? genreError;
  final added = <(String, List<String>)>[];
  Completer<void>? addGate;
  Object? addError;

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async => const [
    MediaEntity(id: 'p9', name: 'Evening', type: MediaItemType.playlist),
  ];

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async => [
    _song('t1'),
    _song('t2'),
  ];

  @override
  Future<MediaEntity> createPlaylist(
    String name, {
    List<String>? itemIds,
  }) async {
    created.add((name, itemIds));
    return MediaEntity(id: 'new', name: name, type: MediaItemType.playlist);
  }

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {
    await addGate?.future;
    if (addError case final error?) throw error;
    added.add((playlistId, itemIds));
  }

  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) async {
    genreTracksCalls.add(genreId);
    if (genreError != null) throw genreError!;
    return [_song('g1'), _song('g2')];
  }

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async {
    genreAlbumsCalls.add(genreId);
    return const [];
  }

  @override
  Future<void> renamePlaylist(String playlistId, String newName) async {
    renameCalls.add((playlistId, newName));
  }

  @override
  Future<void> deletePlaylist(String playlistId) async {
    deleteCalls.add(playlistId);
    if (deleteError != null) throw deleteError!;
  }
}

class _Player extends PlayerController {
  final played = <List<String>>[];
  final queued = <String>[];

  @override
  Stream<PlaybackSnapshot> build() => const Stream.empty();

  @override
  Future<void> playAlbum(
    List<MediaEntity> tracks, {
    int? initialIndex,
    bool own = false,
    QueueSource? from,
    int? ask,
  }) {
    played.add([for (final t in tracks) t.id]);
    return Future.value();
  }

  // The menu queues a whole list in one call, never track by track.
  @override
  Future<void> addAllToQueue(List<MediaEntity> tracks, {bool own = false}) {
    queued.addAll([for (final t in tracks) t.id]);
    return Future.value();
  }
}

class _InRoom extends RoomGuest {
  @override
  RoomGuestState? build() => const RoomGuestState(
    phase: RoomGuestPhase.joined,
    address: RoomAddress('127.0.0.1', 1),
  );
}

class _Downloads extends DownloadService {
  final cancelled = <String>[];

  @override
  DownloadState build() => DownloadState(progress: {});

  void show(DownloadState next) => state = next;

  bool? _follows;

  @override
  bool? followsSync(String id) => _follows;

  @override
  Future<void> setFollows(String id, {required bool follows}) async =>
      _follows = follows;

  @override
  Future<List<String>> followedPlaylists() async => const [];

  @override
  void cancelBatch([String? batchId]) => cancelled.add(batchId!);

  @override
  bool isTrackDownloadedSync(String itemId) => false;

  @override
  bool isAlbumDownloadedSync(String albumId) => false;
}

/// A library whose songs are files.
class _Filed extends _Music implements TrackPaths {
  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async => [
    _song('t1'),
    _song('gone'),
  ];

  @override
  Future<Map<String, String>> pathsOf(Iterable<String> trackIds) async => {
    for (final id in trackIds)
      if (id != 'gone') id: '/music/$id.mp3',
  };
}

class _Files implements CollectionFiles {
  final saved = <(String, String)>[];

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    saved.add((name, utf8.decode(bytes)));
    return true;
  }

  @override
  Future<Uint8List?> open() async => null;
}

MediaEntity _song(String id) => MediaEntity(
  id: id,
  name: 'Song $id',
  type: MediaItemType.song,
  albumId: 'al1',
  album: 'The Album',
  artistId: 'ar1',
  artist: 'The Artist',
);

const _album = MediaEntity(
  id: 'al1',
  name: 'The Album',
  type: MediaItemType.album,
  artistId: 'ar1',
  artist: 'The Artist',
);

const _playlist = MediaEntity(
  id: 'p1',
  name: 'Mix',
  type: MediaItemType.playlist,
  childCount: 12,
);

const _genre = MediaEntity(id: 'ge1', name: 'Jazz', type: MediaItemType.genre);

/// A Library that is only on screen.
class _Chosen extends CollectionController {
  _Chosen({required this.on});

  final bool on;

  @override
  Collection build() => Collection(on: on);

  @override
  Future<void> add(MediaEntity piece) async => state = state.adding(piece);

  @override
  Future<void> remove(MediaEntity piece) async => state = state.removing(piece);

  @override
  Future<void> put(Collection collection) async => state = collection;
}

void main() {
  late _Music music;
  late _Player player;
  late _Files files;
  late List<Widget> opened;
  late ProviderContainer container;

  setUp(() {
    music = _Music();
    player = _Player();
    files = _Files();
    opened = [];
  });

  Future<void> pump(
    WidgetTester tester,
    MediaEntity entity, {
    String? currentPageId,
    bool? collecting,
    bool inRoom = false,
    LocalMusicDatabase? pins,
  }) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          if (collecting != null) ...[
            localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
            ownServerIdProvider.overrideWithValue('s'),
            collectionProvider.overrideWith(() => _Chosen(on: collecting)),
          ],
          if (pins != null) ...[
            localMusicDatabaseProvider.overrideWithValue(pins),
            ownServerIdProvider.overrideWithValue('s'),
          ],
          if (inRoom) roomGuestProvider.overrideWith(_InRoom.new),
          collectionFilesProvider.overrideWithValue(files),
          musicServiceProvider.overrideWithValue(music),
          catalogueServiceProvider.overrideWithValue(music),
          ownMusicServiceProvider.overrideWithValue(music),
          playerControllerProvider.overrideWith(() => player),
          downloadServiceProvider.overrideWith(_Downloads.new),
          isAuthenticatedProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PageOpener(
              open: opened.add,
              child: Center(
                child: Consumer(
                  builder: (context, ref, _) {
                    container = ProviderScope.containerOf(context);
                    return EntityMenuButton(
                      entity: entity,
                      currentPageId: currentPageId,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (pins != null) {
      // The shell keeps them read.
      container.listen(pinsProvider, (_, _) {});
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byType(EntityMenuButton));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('what is queued is said, but not in a room, which answers by '
      'itself and may refuse', (tester) async {
    await pump(tester, _song('t1'));
    await choose(tester, 'Add to queue');
    expect(find.text('Added to the queue'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    player = _Player();
    await pump(tester, _song('t1'), inRoom: true);
    await choose(tester, 'Add to queue');
    expect(player.queued, ['t1']);
    expect(find.text('Added to the queue'), findsNothing);
  });

  group('the artists of a song', () {
    MediaEntity artist(String id, String name) =>
        MediaEntity(id: id, name: name, type: MediaItemType.artist);
    final duet = _song('t1').copyWith(
      artist: 'Ada, Bea, Cleo',
      artistId: 'ada',
      artistNames: ['Ada', 'Bea', 'Cleo'],
    );

    testWidgets('are each opened, those the catalogue has', (tester) async {
      // Only the very name counts.
      music.artists.addAll([
        artist('beatrix', 'Beatrix'),
        artist('bea', 'Bea'),
      ]);
      await pump(tester, duet);
      await choose(tester, 'Go to artist');
      expect(find.text('Ada'), findsOneWidget);
      expect(find.text('Cleo'), findsNothing);
      await choose(tester, 'Bea');
      expect((opened.single as ArtistPage).artist?.id, 'bea');
    });

    testWidgets('one alone is opened at once', (tester) async {
      await pump(tester, _song('t1'));
      await choose(tester, 'Go to artist');
      expect((opened.single as ArtistPage).artist?.id, 'ar1');
    });
  });

  group('the Library', () {
    testWidgets('in, out, and back with the message', (tester) async {
      await pump(tester, _album, collecting: true);
      expect(find.text('Remove from Library'), findsNothing);
      await choose(tester, 'Add to Library');
      expect(container.read(collectionProvider).holds(_album), isTrue);
      expect(find.text('The Album is in your Library'), findsOneWidget);
      await tester.tap(find.byType(EntityMenuButton));
      await tester.pumpAndSettle();
      expect(find.text('Add to Library'), findsNothing);
      await choose(tester, 'Remove from Library');
      expect(container.read(collectionProvider).holds(_album), isFalse);
      await choose(tester, 'Undo');
      expect(container.read(collectionProvider).holds(_album), isTrue);
    });

    testWidgets('a song out of its album leaves the rest', (tester) async {
      await pump(tester, _song('t1'), collecting: true);
      await container.read(collectionProvider.notifier).add(_album);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(EntityMenuButton));
      await tester.pumpAndSettle();
      await choose(tester, 'Remove from Library');
      final now = container.read(collectionProvider);
      expect(now.holds(_song('t1')), isFalse);
      expect(now.holds(_song('t2')), isTrue);
    });

    testWidgets('no word of it when it shows everything', (tester) async {
      await pump(tester, _album, collecting: false);
      expect(find.text('Add to Library'), findsNothing);
      expect(find.text('Remove from Library'), findsNothing);
    });

    testWidgets('nor on a playlist, which is always there', (tester) async {
      await pump(tester, _playlist, collecting: true);
      expect(find.text('Add to Library'), findsNothing);
      expect(find.text('Remove from Library'), findsNothing);
    });
  });

  group('"Add to playlist" in a window', () {
    Future<TestGesture> hover(WidgetTester tester) async {
      await pump(tester, _song('t9'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Add to playlist')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      return mouse;
    }

    testWidgets('shows the playlists beside it, and one press adds', (
      tester,
    ) async {
      final mouse = await hover(tester);
      expect(find.text('Evening'), findsOneWidget);
      // The two panels do not cover each other.
      final row = tester.getRect(find.text('Add to playlist'));
      final list = tester.getRect(find.text('Evening'));
      expect(list.left >= row.right || list.right <= row.left, isTrue);
      await mouse.moveTo(tester.getCenter(find.text('Evening')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Evening'), findsOneWidget);
      await tester.tap(find.text('Evening'));
      await tester.pumpAndSettle();
      expect(music.added.single.$1, 'p9');
      expect(music.added.single.$2, ['t9']);
      expect(find.text('Add to playlist'), findsNothing);
    });

    testWidgets('and first of all a new one, with the track in it', (
      tester,
    ) async {
      final mouse = await hover(tester);
      final create = find.text('Create playlist');
      expect(
        tester.getTopLeft(create).dy,
        lessThan(tester.getTopLeft(find.text('Evening')).dy),
      );
      await mouse.moveTo(tester.getCenter(create));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(create);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'Trip');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(music.created.single.$1, 'Trip');
      expect(music.created.single.$2, ['t9']);
    });

    testWidgets('they go when the pointer does', (tester) async {
      final mouse = await hover(tester);
      await mouse.moveTo(tester.getCenter(find.text('Play next')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Evening'), findsNothing);
      expect(find.text('Play next'), findsOneWidget);
    });

    testWidgets('a press opens the wall, where several are chosen', (
      tester,
    ) async {
      await pump(tester, _song('t9'));
      await choose(tester, 'Add to playlist');
      expect(find.byType(CoverWall), findsOneWidget);
      await tester.tap(find.text('Evening'));
      await tester.pumpAndSettle();
      expect(music.added, isEmpty);
      await choose(tester, 'Add');
      expect(music.added.single.$1, 'p9');
      expect(music.added.single.$2, ['t9']);
      expect(find.byType(CoverWall), findsNothing);
    });
  });

  testWidgets('an album offers what a track offers: queue, playlist, '
      'download, and the way to its artist', (tester) async {
    await pump(tester, _album);
    for (final label in [
      'Play album',
      'Shuffle',
      'Play next',
      'Add to queue',
      'Open album',
      'Go to artist',
      'Add to favourites',
      'Add to playlist',
      'Download',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('what is on this device already offers no download', (
    tester,
  ) async {
    music.downloads = false;
    await pump(tester, _album);
    expect(find.text('Download'), findsNothing);
    expect(find.text('Add to playlist'), findsOneWidget);
  });

  testWidgets('a playlist is saved as a file where its songs have paths', (
    tester,
  ) async {
    await pump(tester, _playlist);
    expect(find.text('Export playlist'), findsNothing);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    music = _Filed();
    await pump(tester, _playlist);
    await choose(tester, 'Export playlist');
    final (name, text) = files.saved.single;
    expect(name, 'Mix.m3u8');
    expect(text, '#EXTM3U\n#EXTINF:-1,The Artist - Song t1\n/music/t1.mp3\n');
  });

  testWidgets('and one that is a file is not renamed or deleted', (
    tester,
  ) async {
    await pump(tester, _playlist.copyWith(id: M3u.idOf('x'), smart: true));
    expect(find.text('Rename playlist'), findsNothing);
    expect(find.text('Delete playlist'), findsNothing);
  });

  testWidgets('a downloaded playlist can be kept up to date', (tester) async {
    await pump(tester, _playlist);
    expect(find.text('Keep up to date'), findsNothing);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    final downloads =
        container.read(downloadServiceProvider.notifier) as _Downloads
          .._follows = true;

    Finder ticked() => find.descendant(
      of: find.widgetWithText(AppMenuItem, 'Keep up to date'),
      matching: find.byIcon(AppIcons.check),
    );
    await tester.tap(find.byType(EntityMenuButton));
    await tester.pumpAndSettle();
    expect(ticked(), findsOneWidget);
    await choose(tester, 'Keep up to date');
    expect(downloads._follows, isFalse);

    await tester.tap(find.byType(EntityMenuButton));
    await tester.pumpAndSettle();
    expect(ticked(), findsNothing);
    await choose(tester, 'Keep up to date');
    expect(downloads._follows, isTrue);
  });

  testWidgets('a download on its way says how far it is, and can be stopped', (
    tester,
  ) async {
    await pump(tester, _album);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    final downloads =
        container.read(downloadServiceProvider.notifier) as _Downloads;
    DownloadState at(Set<String> here) => DownloadState(
      progress: const {},
      batches: const {
        'al1': {'t1', 't2', 't3'},
      },
      fullyDownloadedIds: here,
    );
    downloads.show(at(const {}));
    await tester.tap(find.byType(EntityMenuButton));
    await tester.pumpAndSettle();
    expect(find.text('Cancel download'), findsOneWidget);
    expect(find.text('Downloading 1 of 3 songs'), findsOneWidget);
    // The menu stays open, and follows it.
    downloads.show(at(const {'t1'}));
    await tester.pump();
    expect(find.text('Downloading 2 of 3 songs'), findsOneWidget);
    await choose(tester, 'Cancel download');
    expect(downloads.cancelled, ['al1']);
  });

  testWidgets('the ⋯ of the album page does not offer to open the album', (
    tester,
  ) async {
    await pump(tester, _album, currentPageId: _album.id);
    expect(find.text('Open album'), findsNothing);
    expect(find.text('Go to artist'), findsOneWidget);
  });

  testWidgets('every row but a destructive one is in the one ink', (
    tester,
  ) async {
    await pump(tester, _playlist);
    final ink = FlumaelTokens.of(
      tester.element(find.text('Play playlist')),
    ).ink;
    for (final label in [
      'Play playlist',
      'Add to favourites',
      'Rename playlist',
    ]) {
      expect(
        tester.widget<Text>(find.text(label)).style?.color,
        ink,
        reason: label,
      );
    }
  });

  testWidgets('Go to album opens the album in the section the user is in', (
    tester,
  ) async {
    await pump(tester, _song('s1'));
    await choose(tester, 'Go to album');
    expect(opened, hasLength(1));
    expect(opened.single, isA<AlbumPage>());
    expect((opened.single as AlbumPage).id, 'al1');
  });

  testWidgets('Add to queue queues and says so', (tester) async {
    await pump(tester, _song('s1'));
    await choose(tester, 'Add to queue');
    expect(player.queued, ['s1']);
    expect(find.text('Added to the queue'), findsOneWidget);
  });

  testWidgets('a genre plays from one query, not an album walk', (
    tester,
  ) async {
    await pump(tester, _genre);
    await choose(tester, 'Play genre');
    expect(music.genreTracksCalls, ['ge1']);
    expect(music.genreAlbumsCalls, isEmpty);
    expect(player.played, [
      ['g1', 'g2'],
    ]);
  });

  testWidgets('a failed Play is said, not swallowed', (tester) async {
    music.genreError = StateError('server down');
    await pump(tester, _genre);
    await choose(tester, 'Play genre');
    expect(find.text("The genre didn't start"), findsOneWidget);
    // Why, in words: the exception itself is only copied.
    expect(find.textContaining('server down'), findsNothing);
    expect(player.played, isEmpty);
  });

  testWidgets('with no connection it says that, and Try again plays', (
    tester,
  ) async {
    music.genreError = const SocketException('errno = 111');
    await pump(tester, _genre);
    await choose(tester, 'Play genre');
    expect(
      find.text('No connection. Check your network and try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('errno'), findsNothing);
    music.genreError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(player.played, [
      ['g1', 'g2'],
    ]);
  });

  testWidgets('Rename works from a surface with no rename of its own', (
    tester,
  ) async {
    await pump(tester, _playlist);
    await choose(tester, 'Rename playlist');
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Evening');
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(music.renameCalls, [('p1', 'Evening')]);
  });

  testWidgets('Delete asks first and names the track count', (tester) async {
    await pump(tester, _playlist);
    await choose(tester, 'Delete playlist');
    // The sheet's title is in the display face, upper case.
    expect(
      find.textContaining(RegExp('Delete “Mix”', caseSensitive: false)),
      findsOneWidget,
    );
    expect(find.text('12 songs'), findsOneWidget);
    expect(music.deleteCalls, isEmpty);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(music.deleteCalls, isEmpty);
    expect(container.read(deletedEntityIdsProvider), isEmpty);
  });

  testWidgets('a delete the server refuses brings the playlist back and '
      'says why', (tester) async {
    music.deleteError = StateError('forbidden');
    await pump(tester, _playlist);
    await choose(tester, 'Delete playlist');
    await tester.tap(find.text('Delete playlist'));
    await tester.pumpAndSettle();

    expect(music.deleteCalls, ['p1']);
    expect(container.read(deletedEntityIdsProvider), isNot(contains('p1')));
    expect(find.text("The playlist wasn't deleted"), findsOneWidget);
  });

  testWidgets(
    'an album and a playlist are pinned and unpinned, no other kind',
    (tester) async {
      final db = memoryDatabase();
      Future<List<String>> kept() async => [
        for (final p in await PinStore(db, 's').load()) p.id,
      ];
      await pump(tester, _playlist, pins: db);
      await choose(tester, 'Pin');
      expect(await kept(), [favouriteSongsId, 'p1']);

      await tester.tap(find.byType(EntityMenuButton));
      await tester.pumpAndSettle();
      expect(find.text('Pin'), findsNothing);
      await choose(tester, 'Unpin');
      expect(await kept(), [favouriteSongsId]);

      await tester.pumpWidget(const SizedBox());
      await pump(tester, _song('t1'), pins: db);
      expect(find.text('Pin'), findsNothing);
    },
  );

  testWidgets('a deleted playlist is pinned no more', (tester) async {
    final db = memoryDatabase();
    await PinStore(db, 's').edit((_) => [_playlist]);
    await pump(tester, _playlist, pins: db);
    await choose(tester, 'Delete playlist');
    await tester.tap(find.text('Delete playlist'));
    await tester.pumpAndSettle();
    expect(await PinStore(db, 's').load(), isEmpty);
  });

  testWidgets('a confirmed delete hides the playlist', (tester) async {
    await pump(tester, _playlist);
    await choose(tester, 'Delete playlist');
    await tester.tap(find.text('Delete playlist'));
    await tester.pumpAndSettle();
    expect(music.deleteCalls, ['p1']);
    expect(container.read(deletedEntityIdsProvider), contains('p1'));
  });

  testWidgets('Add to playlist confirms even when the server answers after '
      'the sheet has closed — and adds every track of an album', (
    tester,
  ) async {
    music.addGate = Completer<void>();
    await pump(tester, _album);
    await choose(tester, 'Add to playlist');
    await tester.tap(find.text('Evening'));
    await tester.pumpAndSettle();
    await choose(tester, 'Add');
    expect(find.text('Evening'), findsNothing, reason: 'sheet closed');

    music.addGate!.complete();
    await tester.pumpAndSettle();
    expect(music.added, hasLength(1));
    expect(music.added.single.$1, 'p9');
    expect(music.added.single.$2, ['t1', 't2']);
    expect(find.text('2 songs added to “Evening”'), findsOneWidget);
  });

  testWidgets('songs that went in only in part are counted', (tester) async {
    music.addError = const PartlyAdded(1, 2, SocketException('gone'));
    await pump(tester, _album);
    await choose(tester, 'Add to playlist');
    await tester.tap(find.text('Evening'));
    await tester.pumpAndSettle();
    await choose(tester, 'Add');
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 songs were added to “Evening”'), findsOneWidget);

    // Tried again, only what is left is sent.
    music.addError = null;
    await choose(tester, 'Try again');
    await tester.pumpAndSettle();
    expect(music.added.single.$1, 'p9');
    expect(music.added.single.$2, ['t2']);
    expect(find.text('2 songs added to “Evening”'), findsOneWidget);
  });

  group('Start radio', () {
    testWidgets('is not offered where the library has no radio', (
      tester,
    ) async {
      await pump(tester, _album);
      expect(find.text('Start radio'), findsNothing);
    });

    for (final entity in [_song('s1'), _album, _playlist, _genre]) {
      testWidgets('is offered for a ${entity.type.name}', (tester) async {
        music.supportsRadio = true;
        await pump(tester, entity);
        expect(find.text('Start radio'), findsOneWidget);
      });
    }

    testWidgets('a song radio plays the seed first, then the mix, once', (
      tester,
    ) async {
      music
        ..supportsRadio = true
        ..radio = (seed) => [_song('r1'), _song('s1'), _song('r2')];
      await pump(tester, _song('s1'));
      await choose(tester, 'Start radio');
      expect(music.radioCalls.single.id, 's1');
      expect(player.played, [
        ['s1', 'r1', 'r2'],
      ]);
    });

    testWidgets('an album radio plays the mix as it came', (tester) async {
      music
        ..supportsRadio = true
        ..radio = (seed) => [_song('r1'), _song('r2')];
      await pump(tester, _album);
      await choose(tester, 'Start radio');
      expect(music.radioCalls.single.type, MediaItemType.album);
      expect(player.played, [
        ['r1', 'r2'],
      ]);
    });

    testWidgets('an empty radio plays nothing and says so', (tester) async {
      music
        ..supportsRadio = true
        ..radio = (seed) => const [];
      await pump(tester, _genre);
      await choose(tester, 'Start radio');
      expect(player.played, isEmpty);
      expect(
        find.textContaining('No songs found for this radio'),
        findsOneWidget,
      );
    });

    testWidgets('a failed radio is said, not swallowed', (tester) async {
      music
        ..supportsRadio = true
        ..radio = (seed) => throw StateError('server down');
      await pump(tester, _playlist);
      await choose(tester, 'Start radio');
      expect(player.played, isEmpty);
      expect(find.text("The radio didn't start"), findsOneWidget);
    });
  });
}
