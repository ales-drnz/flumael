// The Library on disk: what was chosen, what follows from it, and the lists
// the screens read.

import 'dart:async';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/collection/collection_store.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'collection_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocalMusicDatabase db;
  late SharedPreferences prefs;
  late FakeServer server;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    server = FakeServer(
      artists: [artist('a', 'Alma'), artist('b', 'Bruno')],
      albums: [
        album('x', name: 'zeta', year: 2001, genres: ['Jazz']),
        album('y', name: 'Alba', year: 2010),
        album('z', name: 'Mare', by: 'b', year: 1999, genres: ['rock']),
      ],
      songs: [
        song('x1', name: 'Uno', plays: 3, genres: ['Jazz']),
        song('x2', name: 'due'),
        song('y1', name: '10', on: 'y'),
        song('z1', name: 'Tre', on: 'z', by: 'b', genres: ['Rock']),
        song('z2', name: 'Quattro', on: 'z', by: 'b'),
      ],
      genres: [
        const MediaEntity(id: 'g1', name: 'Jazz', type: MediaItemType.genre),
        const MediaEntity(id: 'g2', name: 'Rock', type: MediaItemType.genre),
        const MediaEntity(id: 'g3', name: 'Folk', type: MediaItemType.genre),
      ],
    );
  });
  tearDown(() => db.close());

  ProviderContainer open({
    String id = 's',
    Duration quiet = Duration.zero,
    Duration rest = Duration.zero,
  }) {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(db),
        ownServerIdProvider.overrideWithValue(id),
        ownMusicServiceProvider.overrideWithValue(server),
        activeRoomLibraryProvider.overrideWithValue(null),
        collectionProvider.overrideWith(
          () => CollectionController(quiet: quiet, rest: rest),
        ),
      ],
    );
    addTearDown(c.dispose);
    c.listen(collectionProvider, (_, _) {});
    return c;
  }

  Future<CollectionController> ready(ProviderContainer c) async {
    final controller = c.read(collectionProvider.notifier);
    await controller.whenLoaded();
    return controller;
  }

  List<String> ids(List<MediaEntity> l) => [for (final e in l) e.id];

  test('everything by default, only the chosen once asked for', () async {
    final c = open();
    final controller = await ready(c);
    expect(c.read(musicServiceProvider), same(server));
    expect(c.read(collectingProvider), isFalse);

    await controller.turn(on: true);
    expect(c.read(collectingProvider), isTrue);
    expect(await c.read(musicServiceProvider).getAlbums(), isEmpty);
    expect(c.read(catalogueServiceProvider), same(server));

    await controller.turn(on: false);
    expect(c.read(musicServiceProvider), same(server));
  });

  test('an artist brings albums and songs, and is one of the lists', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.add(artist('a', 'Alma'));
    await controller.fill();
    final library = c.read(musicServiceProvider);
    expect(ids(await library.getAlbums()), ['y', 'x'], reason: 'no case');
    expect(ids(await library.getSongs()), ['y1', 'x2', 'x1']);
    final artists = await library.getArtists();
    expect(ids(artists), ['a']);
    expect(artists.single.childCount, 2);
    final counts = await library.getCounts();
    expect([counts.albums, counts.artists, counts.songs], [2, 1, 3]);
  });

  test('a song alone: no album, its artist', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.add(song('z1', name: 'Tre', on: 'z', by: 'b'));
    await controller.fill();
    final library = c.read(musicServiceProvider);
    expect(ids(await library.getSongs()), ['z1']);
    expect(await library.getAlbums(), isEmpty);
    expect((await library.getArtists()).single.name, 'Artist b');
  });

  test('taking out leaves nothing behind, and the rest stays', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.add(artist('a', 'Alma'));
    await controller.add(album('z', by: 'b'));
    await controller.fill();
    await controller.remove(album('x'));
    final library = c.read(musicServiceProvider);
    expect(ids(await library.getAlbums()), ['y', 'z']);
    expect(ids(await library.getSongs()), ['y1', 'z2', 'z1']);

    await controller.add(album('x'));
    await controller.fill();
    expect((await library.getSongs()).length, 5);

    await controller.remove(artist('a', 'Alma'));
    expect(ids(await library.getAlbums()), ['z']);
    expect(ids(await library.getArtists()), ['b']);
  });

  test('it is all there at the next launch, without a request', () async {
    var c = open();
    var controller = await ready(c);
    await controller.turn(on: true);
    await controller.add(artist('a', 'Alma'));
    await controller.remove(song('x1'));
    await controller.setAside(album('q', by: 'b'));
    await controller.fill();
    c.dispose();
    server.asked.clear();
    server.away = const SocketException('away');

    c = open();
    controller = await ready(c);
    final now = c.read(collectionProvider);
    expect(now.on, isTrue);
    expect(ids(now.pieces), ['a']);
    expect(ids(now.excepted), ['x1']);
    expect(ids(now.setAside), ['q']);
    expect(ids(await c.read(musicServiceProvider).getSongs()), ['y1', 'x2']);
    await controller.fill();
    expect(server.asked, isEmpty);
  });

  test('a server that is away is asked again, not everything lost', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    server.away = const SocketException('away');
    await controller.add(album('x', name: 'zeta'));
    await controller.fill();
    final library = c.read(musicServiceProvider);
    expect(ids(await library.getAlbums()), ['x']);
    expect(await library.getSongs(), isEmpty);
    server.away = null;
    await controller.fill();
    expect(ids(await library.getSongs()), ['x2', 'x1']);
  });

  test('an artist who has a new album, and one that left', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.add(artist('a', 'Alma'));
    await controller.fill();
    server.albums = [album('y', name: 'Alba'), album('n', name: 'Nuovo')];
    server.songs = [song('n1', on: 'n'), song('y1', on: 'y')];
    await controller.serverChanged(const {}, lists: true);
    await controller.fill();
    final library = c.read(musicServiceProvider);
    expect(ids(await library.getAlbums()), ['y', 'n']);
    expect(ids(await library.getSongs())..sort(), ['n1', 'y1']);
  });

  test('a piece that is not on the server any more stays', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.add(artist('a', 'Alma'));
    await controller.fill();
    server.artists = [];
    server.albums = [];
    server.songs = [];
    await controller.serverChanged(const {}, lists: true);
    await controller.fill();
    expect((await c.read(musicServiceProvider).getAlbums()).length, 2);
  });

  test('a piece with another id on the server is found by name', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.add(artist('a', 'Alma'));
    await controller.fill();
    server.artists = [artist('a9', 'Alma')];
    server.albums = [album('x9', name: 'zeta', by: 'a9')];
    server.songs = [song('s9', on: 'x9', by: 'a9')];
    await controller.serverChanged(const {}, lists: true);
    await controller.fill();
    await controller.fill();
    final read = await CollectionStore(db, 's').load(on: true);
    expect(ids(read.pieces), ['a9']);
    final library = c.read(musicServiceProvider);
    expect(ids(await library.getSongs()), ['s9']);
    expect(ids(await library.getAlbums()), ['x9']);
    expect(ids(c.read(collectionProvider).pieces), ['a9']);
  });

  test('sorts, search, play state and chance', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.addAll([artist('a', 'Alma'), artist('b', 'Bruno')]);
    await controller.fill();
    final library = c.read(musicServiceProvider);
    expect(ids(await library.getAlbums(sortBy: SortField.year)), [
      'z',
      'x',
      'y',
    ]);
    expect(
      ids(
        await library.getAlbums(sortBy: SortField.playCount, descending: true),
      ).first,
      'x',
      reason: 'by its songs',
    );
    expect(ids(await library.getAlbums(played: PlayedFilter.played)), ['x']);
    expect(ids(await library.getSongs(searchTerm: 'u')), ['x2', 'z2', 'x1']);
    expect(await library.getSongs(searchTerm: '%'), isEmpty);
    final chance = [
      for (var i = 0; i < 5; i += 2)
        ...ids(
          await library.getSongs(
            startIndex: i,
            limit: 2,
            sortBy: SortField.random,
          ),
        ),
    ];
    expect(chance.toSet(), hasLength(5), reason: 'pages do not repeat');
  });

  test('its search answers with what is in, and nothing else', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.addAll([album('x', name: 'zeta')]);
    await controller.fill();
    final found = await c.read(musicServiceProvider).search('e');
    expect(ids(found.albums), ['x']);
    expect(ids(found.songs), ['x2']);
    final none = await c.read(musicServiceProvider).search('mare');
    expect(none.albums, isEmpty);
    expect(ids(await c.read(catalogueServiceProvider).getAlbums()), [
      'x',
      'y',
      'z',
    ]);
  });

  test('the genres are those of what is in', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.add(album('z', by: 'b', genres: ['rock']));
    await controller.fill();
    final library = c.read(musicServiceProvider);
    final genres = await library.getGenres();
    expect([for (final g in genres) g.name], ['Rock']);
    expect(genres.single.childCount, 1);
    expect(ids(await library.getGenreAlbums('g2')), ['z']);
    expect(await library.getGenreAlbums('g1'), isEmpty);
  });

  test('two servers never mix', () async {
    final one = open();
    final controller = await ready(one);
    await controller.turn(on: true);
    await controller.add(artist('a', 'Alma'));
    await controller.fill();
    one.dispose();
    final two = open(id: 'other');
    await ready(two);
    expect(two.read(collectionProvider).on, isFalse);
    expect(two.read(collectionProvider).isEmpty, isTrue);
    expect((await CollectionStore(db, 'other').counts()).albums, 0);
  });

  test('the lists are told of when they are ready', () async {
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    var told = 0;
    c.listen(collectionRevisionProvider, (_, _) => told++);
    await controller.add(album('x'));
    expect(told, 1);
    await controller.fill();
    expect(told, 2);
  });

  test('a whole import and its undo', () async {
    final c = open();
    final controller = await ready(c);
    await controller.add(album('x'));
    final before = c.read(collectionProvider);
    await controller.put(
      before
          .joining(Collection(pieces: [artist('b', 'Bruno')]))
          .copyWith(on: true),
    );
    await controller.fill();
    expect(ids(await c.read(musicServiceProvider).getAlbums()), ['z', 'x']);
    await controller.put(before);
    expect(c.read(collectionProvider).on, isFalse);
    expect(ids((await CollectionStore(db, 's').load(on: false)).pieces), ['x']);
  });

  test('reading a large artist asks a few things, not one a song', () async {
    server.songs = [for (var i = 0; i < 300; i++) song('k$i')];
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    server.asked.clear();
    await controller.add(artist('a', 'Alma'));
    await controller.fill();
    expect(server.asked, ['albums of a', 'songs of a']);
    unawaited(controller.fill());
  });

  group('a server that keeps changing', () {
    Future<CollectionController> filled(ProviderContainer c) async {
      final controller = await ready(c);
      await controller.turn(on: true);
      await controller.add(artist('a', 'Alma'));
      await controller.fill();
      server.asked.clear();
      return controller;
    }

    int reads() => server.asked.where((a) => a == 'albums of a').length;
    Future<void> pass(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));

    test('is read again once, when it is quiet', () async {
      final c = open(quiet: const Duration(milliseconds: 200));
      final controller = await filled(c);
      for (var i = 0; i < 4; i++) {
        await controller.serverChanged(const {}, lists: true);
        await pass(20);
      }
      expect(reads(), 0);
      await pass(500);
      expect(reads(), 1);
    });

    test('an artist just read rests, and is read after', () async {
      final c = open(rest: const Duration(seconds: 2));
      final controller = await filled(c);
      server.albums = [album('n', name: 'Nuovo')];
      server.songs = [song('n1', on: 'n')];
      await controller.serverChanged(const {}, lists: true);
      await pass(300);
      expect(reads(), 0);
      await pass(2500);
      expect(reads(), 1);
      expect(ids(await c.read(musicServiceProvider).getAlbums()), ['n']);
      await pass(2500);
      expect(reads(), 1, reason: 'the change is in it by now');
    });

    test('a walk that is over is not waited for', () async {
      final c = open(
        quiet: const Duration(minutes: 1),
        rest: const Duration(minutes: 1),
      );
      final controller = await filled(c);
      await controller.serverChanged(const {}, lists: true, settled: true);
      await pass(200);
      expect(reads(), 1);
    });
  });

  group('many pieces', () {
    late _Settles settles;
    setUp(() async {
      await db.close();
      settles = _Settles();
      db = LocalMusicDatabase.forTesting(
        NativeDatabase.memory().interceptWith(settles),
      );
      server
        ..albums = [for (var i = 0; i < 40; i++) album('l$i', by: 'b$i')]
        ..songs = [
          for (var i = 0; i < 40; i++) song('s$i', on: 'l$i', by: 'b$i'),
        ];
    });

    test('are put in order together, with their artists', () async {
      final c = open();
      final controller = await ready(c);
      await controller.turn(on: true);
      await controller.addAll(server.albums);
      settles.count = 0;
      await controller.fill();
      expect(settles.count, lessThan(10));
      final counts = await c.read(musicServiceProvider).getCounts();
      expect([counts.albums, counts.artists, counts.songs], [40, 40, 40]);
    });

    test('also when the server goes away halfway', () async {
      final c = open();
      final controller = await ready(c);
      await controller.turn(on: true);
      await controller.addAll([for (var i = 0; i < 40; i++) artist('b$i')]);
      settles.count = 0;
      server.awayAfter = 30;
      await controller.fill();
      expect(settles.count, greaterThan(0));
      expect(await c.read(musicServiceProvider).getAlbums(), isNotEmpty);
    });
  });

  test('what was taken out does not show while its artist is read', () async {
    final store = CollectionStore(db, 's');
    final none = await store.load(on: true);
    final now = none.adding(artist('a')).removing(album('x'));
    await store.write(none, now);
    final want = (await store.wanted(
      artistsBefore: DateTime(2000),
      albumsBefore: DateTime(2000),
    )).single;
    await store.fill(
      want,
      albums: [album('x'), album('y')],
      songs: [
        song('x1'),
        song('y1', on: 'y'),
      ],
    );
    final counts = await store.counts();
    expect([counts.albums, counts.songs], [1, 1]);
  });

  test('the genres are kept until something is written', () async {
    final store = CollectionStore(db, 's');
    final none = await store.load(on: true);
    final one = none.adding(album('x', genres: ['Jazz']));
    await store.write(none, one);
    final genres = await store.genres();
    expect(genres.keys, ['Jazz']);
    expect(await store.genres(), same(genres));
    // Another hand, as when a server is removed.
    await db.delete(db.collectionItems).go();
    expect(await store.genres(), isEmpty);
  });

  group('a server installed again', () {
    /// The days pass, and the app is opened again.
    Future<void> reopen(ProviderContainer c) async {
      c.dispose();
      await db.customStatement(
        'UPDATE collection_pieces SET filled_at = filled_at - 864000, '
        'added_at = added_at - 864000',
      );
      final next = open();
      final controller = await ready(next);
      // Each reading may leave another to do.
      for (var i = 0; i < 6; i++) {
        await controller.fill();
        await pumpEventQueue();
      }
    }

    Future<Collection> kept() => CollectionStore(db, 's').load(on: true);

    test('an old id that is another album now brings nothing of it', () async {
      final c = open();
      final controller = await ready(c);
      await controller.turn(on: true);
      await controller.add(server.albums.first);
      await controller.fill();
      server
        ..albums = [
          album('x', name: 'Polka hits', by: 'q'),
          album('x9', name: 'Zeta'),
        ]
        ..songs = [
          song('p1', name: 'Polka one', by: 'q'),
          song('x91', name: 'Uno', on: 'x9'),
        ];
      await reopen(c);
      final store = CollectionStore(db, 's');
      expect(ids((await kept()).pieces), ['x9']);
      expect(
        ids(await store.page(MediaItemType.song, startIndex: 0, limit: 9)),
        ['x91'],
      );
    });

    test('ids that change places lose no piece, a song and what was taken out '
        'go with them', () async {
      final c = open();
      final controller = await ready(c);
      await controller.turn(on: true);
      await controller.addAll([server.albums[0], server.albums[1]]);
      // A song of an album that is not in.
      await controller.add(server.songs[3]);
      await controller.fill();
      await controller.remove(server.songs[1]);
      await controller.fill();
      // zeta and Alba have each other's id, and so have the songs.
      server
        ..albums = [
          album('y', name: 'zeta'),
          album('x', name: 'Alba'),
          album('z7', name: 'Mare', by: 'b'),
        ]
        ..songs = [
          song('x2', name: 'Uno', on: 'y'),
          song('x1', name: 'due', on: 'y'),
          song('y9', name: '10'),
          song('z2', name: 'Tre', on: 'z7', by: 'b'),
        ];
      await reopen(c);
      final now = await kept();
      expect(
        {for (final p in now.pieces) p.id: p.name},
        {'y': 'zeta', 'x': 'Alba', 'z2': 'Tre'},
      );
      expect({for (final p in now.excepted) p.id: p.name}, {'x1': 'due'});
      final songs = await CollectionStore(
        db,
        's',
      ).page(MediaItemType.song, startIndex: 0, limit: 9);
      expect([for (final s in songs) s.name], ['10', 'Tre', 'Uno']);
    });

    test('a piece it no longer has gives up its id, and stays', () async {
      final c = open();
      final controller = await ready(c);
      await controller.turn(on: true);
      await controller.addAll([server.albums[0], server.albums[1]]);
      await controller.fill();
      server
        ..albums = [album('x', name: 'Alba')]
        ..songs = [song('n1', name: '10')];
      await reopen(c);
      final pieces = (await kept()).pieces;
      expect({for (final p in pieces) p.name}, {'zeta', 'Alba'});
      expect(pieces.firstWhere((p) => p.name == 'Alba').id, 'x');

      // Back on the server, it is found again.
      server.albums = [album('x', name: 'Alba'), album('k', name: 'zeta')];
      await db.customStatement('UPDATE collection_pieces SET filled_at = 0');
      final again = open();
      final next = await ready(again);
      await next.fill();
      await pumpEventQueue();
      expect({for (final p in (await kept()).pieces) p.id}, {'x', 'k'});
    });

    test('a corrected name is the same piece', () async {
      final c = open();
      final controller = await ready(c);
      await controller.turn(on: true);
      await controller.addAll([server.albums[0], artist('b', 'Bruno')]);
      await controller.fill();
      server
        ..albums = [
          album('x', name: 'Zeta, remastered'),
          album('z', name: 'Mare', by: 'b'),
        ]
        ..artists = [artist('b', 'Bruno Neri')];
      await reopen(c);
      expect(
        {for (final p in (await kept()).pieces) p.id: p.name},
        {'x': 'Zeta, remastered', 'b': 'Bruno Neri'},
      );
    });

    test('looks at three pieces a launch when nothing changed', () async {
      final c = open();
      final controller = await ready(c);
      await controller.turn(on: true);
      await controller.addAll([
        for (var i = 0; i < 9; i++) song('n$i', name: 'n$i'),
      ]);
      server.songs = [for (var i = 0; i < 9; i++) song('n$i', name: 'n$i')];
      await controller.fill();
      server.asked.clear();
      c.dispose();
      await db.customStatement(
        'UPDATE collection_pieces SET added_at = added_at - 200000',
      );
      final next = open();
      await (await ready(next)).fill();
      expect(server.asked, hasLength(3));
    });
  });

  test('one album the server cannot read leaves the others alone', () async {
    final broken = _Broken([
      for (var i = 0; i < 40; i++) album('al$i', by: 'z$i'),
    ]);
    server = broken;
    final c = open();
    final controller = await ready(c);
    await controller.turn(on: true);
    await controller.addAll(broken.albums);
    await controller.fill();
    Future<int> read() async => (await CollectionStore(db, 's').counts()).songs;
    expect(await read(), 39);
    expect(broken.failed, 2, reason: 'asked again once, after the others');

    // A server that fails on everything is left alone.
    broken
      ..failsOn = null
      ..failed = 0;
    await db.customStatement('UPDATE collection_pieces SET filled_at = NULL');
    await controller.fill();
    expect(broken.failed, lessThan(8));
  });

  for (final when in ['while they move', 'while they are read again']) {
    test('what is chosen $when is neither lost nor undone', () async {
      await db.close();
      final watch = _Watch();
      db = LocalMusicDatabase.forTesting(
        NativeDatabase.memory().interceptWith(watch),
      );
      final first = open();
      final controller = await ready(first);
      await controller.turn(on: true);
      await controller.addAll([server.albums[0], server.albums[1]]);
      await controller.fill();
      first.dispose();
      await db.customStatement(
        'UPDATE collection_pieces SET filled_at = filled_at - 864000, '
        'added_at = added_at - 864000',
      );
      final x = server.albums[0];
      final z = server.albums[2];
      server
        ..albums = [
          album('x9', name: 'zeta'),
          album('y9', name: 'Alba'),
          album('z', name: 'Mare', by: 'b'),
        ]
        ..songs = [];
      final c = open();
      final next = await ready(c);
      var chosen = 0;
      // The user's own, and no part of the transaction it falls into.
      final user = Zone.current;
      void choose() => user.run(() {
        chosen++;
        unawaited(next.add(z));
        unawaited(next.remove(x));
      });

      if (when == 'while they move') {
        watch.onMove = choose;
      } else {
        watch.onReadAgain = choose;
      }
      for (var i = 0; i < 4; i++) {
        await next.fill();
        await pumpEventQueue();
      }
      expect(chosen, 1);
      final kept = await CollectionStore(db, 's').load(on: true);
      expect(ids(c.read(collectionProvider).pieces)..sort(), ['y9', 'z']);
      expect(ids(kept.pieces)..sort(), ['y9', 'z']);
    });
  }

  test('a Library longer than SQLite takes values is drawn from at '
      'random', () async {
    const n = 33000;
    await db.customStatement(
      'WITH RECURSIVE i(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM i '
      'WHERE n < $n) INSERT INTO collection_items '
      '(server_id, item_id, kind, name, item_json, added_at) '
      "SELECT 's', 't' || n, 'song', 'Song ' || n, "
      "json_object('id', 't' || n, 'name', 'Song', 'type', 'song'), 0 FROM i",
    );
    final store = CollectionStore(db, 's');
    final all = {for (var i = 1; i <= n; i++) 't$i'};
    expect(await store.known(all), hasLength(n));
    final drawn = await store.page(
      MediaItemType.song,
      startIndex: 0,
      limit: n,
      sortBy: SortField.random,
    );
    expect(drawn.map((e) => e.id).toSet(), all);
  });
}

/// Counts how often the whole Library is put in order.
class _Settles extends QueryInterceptor {
  int count = 0;

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (statement.startsWith('DELETE') &&
        statement.contains("kind = 'artist'")) {
      count++;
    }
    return super.runUpdate(executor, statement, args);
  }
}

/// Answers 500 for one album, or with no [failsOn] for all of them.
class _Broken extends FakeServer {
  _Broken(List<MediaEntity> albums) : super(albums: albums);

  String? failsOn = 'al0';
  int failed = 0;

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    if (failsOn == null || albumId == failsOn) {
      failed++;
      throw const JellyfinException(
        'boom',
        type: JellyfinErrorType.serverError,
        statusCode: 500,
      );
    }
    return [song('s$albumId', on: albumId)];
  }
}

/// Says when pieces are being given their new ids, and when they are read
/// after that.
class _Watch extends QueryInterceptor {
  void Function()? onMove;
  void Function()? onReadAgain;
  bool _moved = false;

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (args.any((a) => '$a'.startsWith('moving-'))) {
      _moved = true;
      final now = onMove;
      onMove = null;
      now?.call();
    }
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final rows = await super.runSelect(executor, statement, args);
    // The whole choice, in the order it was made.
    if (_moved &&
        statement.contains('"collection_pieces"') &&
        statement.toLowerCase().contains('rowid')) {
      final now = onReadAgain;
      onReadAgain = null;
      now?.call();
    }
    return rows;
  }
}
