// The indexed backends' orders, counts and the details/enrichment split:
// what `ServiceCapabilities.sorts` says they honour must be what the
// queries do, and a shuffled list must page without repeats.

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart' as native;
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/db_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

class _Service extends DbMusicService {
  _Service({required super.db, required super.serverId})
    : super(indexingNotifier: LocalIndexingNotifier());

  /// What the "file" says, for [enrichTrack].
  AudioMetadata tags = const AudioMetadata();
  int reads = 0;

  @override
  Future<AudioMetadata> extractMetadata(LocalTrack track) async {
    reads++;
    return tags;
  }

  @override
  Future<Uint8List?> extractArtworkBytes(_) async => null;

  @override
  IndexingService createIndexingService() => throw UnimplementedError();

  @override
  Future<OriginalTrackFile> originalFile(String itemId) async =>
      LocalTrackFile(await trackFilePath(itemId));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late LocalMusicDatabase db;
  late _Service svc;

  setUp(() {
    db = LocalMusicDatabase.forTesting(native.NativeDatabase.memory());
    svc = _Service(db: db, serverId: 'a');
  });
  tearDown(() => db.close());

  Future<void> track(
    String id, {
    String server = 'a',
    String? album,
    String? artist,
    int plays = 0,
    DateTime? lastPlayed,
  }) => db
      .into(db.localTracks)
      .insert(
        LocalTracksCompanion.insert(
          id: id,
          serverId: server,
          filePath: '/f/$id',
          title: 'T $id',
          albumId: Value(album),
          artistId: Value(artist),
          playCount: Value(plays),
          lastPlayedAt: Value(lastPlayed),
          titleKey: Value(nameKey('T $id')),
        ),
      );

  Future<void> album(String id, String name, {String server = 'a'}) => db
      .into(db.localAlbums)
      .insert(
        LocalAlbumsCompanion.insert(
          id: id,
          serverId: server,
          name: name,
          nameKey: Value(nameKey(name)),
        ),
      );

  Future<void> artist(String id, String name, {String server = 'a'}) => db
      .into(db.localArtists)
      .insert(
        LocalArtistsCompanion.insert(
          id: id,
          serverId: server,
          name: name,
          nameKey: Value(nameKey(name)),
        ),
      );

  group('orders the capabilities promise', () {
    test('albums by their tracks\' plays and last play', () async {
      await album('x', 'Xenon');
      await album('y', 'Yarrow');
      await album('z', 'Zinc');
      await track('x1', album: 'x', plays: 1);
      await track('y1', album: 'y', plays: 4);
      await track('y2', album: 'y', plays: 4, lastPlayed: DateTime(2026, 2));
      await track('z1', album: 'z', plays: 2, lastPlayed: DateTime(2026, 9));
      // Another server's plays must not count.
      await track('x9', server: 'b', album: 'x', plays: 99);

      final byPlays = await svc.getAlbums(
        sortBy: SortField.playCount,
        descending: true,
      );
      // By name it would be X, Y, Z.
      expect(byPlays.map((a) => a.id), ['y', 'z', 'x']);

      final byLast = await svc.getAlbums(
        sortBy: SortField.lastPlayed,
        descending: true,
      );
      expect(byLast.map((a) => a.id).take(2), ['z', 'y']);
    });

    test('artists by plays', () async {
      await artist('p', 'Alpha');
      await artist('q', 'Beta');
      await track('p1', artist: 'p', plays: 1);
      await track('q1', artist: 'q', plays: 5);
      final artists = await svc.getArtists(
        sortBy: SortField.playCount,
        descending: true,
      );
      expect(artists.map((a) => a.id), ['q', 'p']);
      final byName = await svc.getArtists();
      expect(byName.map((a) => a.id), ['p', 'q']);
    });

    test('playlists by date added', () async {
      for (final (id, name, day) in [
        ('p1', 'Alpha', 3),
        ('p2', 'Beta', 1),
        ('p3', 'Gamma', 2),
      ]) {
        await db
            .into(db.localPlaylists)
            .insert(
              LocalPlaylistsCompanion.insert(
                id: id,
                serverId: 'a',
                name: name,
                createdAt: Value(DateTime(2026, 1, day)),
                nameKey: Value(nameKey(name)),
              ),
            );
      }
      final lists = await svc.getPlaylists(sortBy: SortField.dateAdded);
      expect(lists.map((p) => p.id), ['p2', 'p3', 'p1']);
    });

    test('an artist\'s albums in the order asked for', () async {
      await db
          .into(db.localAlbums)
          .insert(
            LocalAlbumsCompanion.insert(
              id: 'old',
              serverId: 'a',
              name: 'Zeta',
              artistId: const Value('ar'),
              year: const Value(1990),
              nameKey: Value(nameKey('Zeta')),
            ),
          );
      await db
          .into(db.localAlbums)
          .insert(
            LocalAlbumsCompanion.insert(
              id: 'new',
              serverId: 'a',
              name: 'Alpha',
              artistId: const Value('ar'),
              year: const Value(2020),
              nameKey: Value(nameKey('Alpha')),
            ),
          );
      expect((await svc.getArtistAlbums('ar')).map((a) => a.id), [
        'old',
        'new',
      ]);
      expect(
        (await svc.getArtistAlbums(
          'ar',
          sortBy: SortField.name,
        )).map((a) => a.id),
        ['new', 'old'],
      );
    });

    test('what the capabilities say', () {
      final caps = svc.capabilities;
      expect(caps.indexed, isTrue);
      expect(caps.serverTranscode, isFalse);
      expect(caps.playlistReorder, isTrue);
      expect(caps.sortsBy(SortScope.albums, SortField.playCount), isTrue);
      expect(caps.sortsBy(SortScope.artists, SortField.year), isFalse);
      expect(caps.sortsBy(SortScope.playlists, SortField.lastPlayed), isFalse);
    });
  });

  group('random order', () {
    setUp(() async {
      for (var i = 0; i < 37; i++) {
        await track('s$i');
      }
    });

    Future<List<String>> pages(int size) async {
      final ids = <String>[];
      for (var start = 0; ; start += size) {
        final page = await svc.getSongs(
          startIndex: start,
          limit: size,
          sortBy: SortField.random,
        );
        ids.addAll(page.map((s) => s.id));
        if (page.length < size) return ids;
      }
    }

    test(
      'the pages of one list are a permutation: no repeat, no gap',
      () async {
        final ids = await pages(10);
        expect(ids, hasLength(37));
        expect(ids.toSet(), hasLength(37));
      },
    );

    test('it keeps the filters of its list', () async {
      await track('heard', plays: 3);
      final ids = {
        for (final s in await svc.getSongs(
          limit: 500,
          sortBy: SortField.random,
          played: PlayedFilter.unplayed,
        ))
          s.id,
      };
      expect(ids, hasLength(37));
      expect(ids, isNot(contains('heard')));
      expect(
        await svc.getSongs(sortBy: SortField.random, isFavorite: true),
        isEmpty,
      );
    });

    test('a list started again is shuffled again', () async {
      final orders = <String>{};
      for (var i = 0; i < 4; i++) {
        orders.add((await pages(10)).join(','));
      }
      expect(orders.length, greaterThan(1));
    });

    test('albums and artists page the same way', () async {
      for (var i = 0; i < 23; i++) {
        await album('al$i', 'A$i');
      }
      final ids = <String>[];
      for (var start = 0; start < 23; start += 5) {
        ids.addAll(
          (await svc.getAlbums(
            startIndex: start,
            limit: 5,
            sortBy: SortField.random,
          )).map((a) => a.id),
        );
      }
      expect(ids.toSet(), hasLength(23));
    });
  });

  group('counts', () {
    test('albums, artists and songs in one query, this server only', () async {
      await album('x', 'X');
      await album('x', 'X', server: 'b');
      await artist('p', 'P');
      await track('t1');
      await track('t2');
      await track('t3', server: 'b');
      expect(
        await svc.getCounts(),
        const LibraryCounts(albums: 1, artists: 1, songs: 2),
      );
    });
  });

  group('details and enrichment', () {
    test('reading the details writes nothing and reads no file', () async {
      await track('t1');
      svc.tags = const AudioMetadata(sampleRate: 44100, durationMs: 1000);
      final details = await svc.fetchTrackDetails('t1');
      expect(details.sampleRate, isNull);
      expect(svc.reads, 0);
      final row = await (db.select(
        db.localTracks,
      )..where((t) => t.id.equals('t1'))).getSingle();
      expect(row.sampleRate, isNull);
    });

    test('enrichTrack fills the row from the file, once', () async {
      await track('t1');
      svc.tags = const AudioMetadata(sampleRate: 96000, durationMs: 2000);
      await svc.enrichTrack('t1');
      await svc.enrichTrack('t1');
      expect(svc.reads, 1, reason: 'a row with its details is left alone');
      final details = await svc.fetchTrackDetails('t1');
      expect(details.sampleRate, 96000);
    });
  });
}
