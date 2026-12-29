// The feed snapshot is what makes the Home screen open instantly and work
// offline, so the properties that matter are about *trust*: it must never
// serve another server's cards, never claim in memory something the disk
// doesn't have, and never turn a corrupt file into a crash on the Home
// screen.
//
// Two servers can hold a mix with the same bare id: without the server in the
// key, switching from Plex to Jellyfin would keep showing the Plex mixes.

import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed_store.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _TempPathProvider extends PathProviderPlatform {
  _TempPathProvider(this.root);
  final Directory root;

  @override
  Future<String?> getApplicationSupportPath() async =>
      _ensure(p.join(root.path, 'support'));

  @override
  Future<String?> getApplicationCachePath() async =>
      _ensure(p.join(root.path, 'cache'));

  String _ensure(String path) {
    final d = Directory(path);
    if (!d.existsSync()) d.createSync(recursive: true);
    return d.path;
  }
}

MediaEntity _track(String id) => MediaEntity(
  id: id,
  name: 'Track $id',
  type: MediaItemType.song,
  artist: 'Verdena',
  albumId: 'album-1',
  genres: const ['rock'],
  productionYear: 2004,
);

ForYouFeed _feed({
  String serverId = 'server-a',
  int day = 100,
  int listens = 30,
  String mixId = 'daily_mix_1',
}) => ForYouFeed(
  serverId: serverId,
  day: day,
  listens: listens,
  mixes: [
    ForYouMixResult(
      id: mixId,
      kind: MixKind.dailyMix,
      title: 'Daily Mix 1',
      artists: const ['Verdena', 'Afterhours'],
      reason: 'Built around Verdena',
      tracks: [for (var i = 0; i < 3; i++) _track('t-$i')],
      coverAlbumIds: const ['album-1', 'album-2'],
    ),
  ],
);

void main() {
  late Directory temp;
  String? activeServer;
  late ForYouFeedStore store;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('for_you_feed_store_test');
    PathProviderPlatform.instance = _TempPathProvider(temp);
    ServerStoragePaths.resetRootsForTesting();
    activeServer = 'server-a';
    store = ForYouFeedStore(() => activeServer);
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  group('round trip', () {
    test('saves and reloads a feed with its contents intact', () async {
      await store.save(_feed());
      store.reset();

      final loaded = await store.load();
      expect(loaded, isNotNull);
      expect(loaded!.serverId, 'server-a');
      expect(loaded.day, 100);
      expect(loaded.listens, 30);

      final mix = loaded.mixes.single;
      expect(mix.id, 'daily_mix_1');
      expect(mix.title, 'Daily Mix 1');
      expect(mix.artists, ['Verdena', 'Afterhours']);
      expect(mix.reason, 'Built around Verdena');
      expect(mix.kind, MixKind.dailyMix);
      expect(mix.tracks.map((t) => t.id), ['t-0', 't-1', 't-2']);
      expect(mix.coverAlbumIds, ['album-1', 'album-2']);
    });

    test('mixById finds a card by id', () async {
      await store.save(_feed(mixId: 'rediscover'));
      store.reset();
      final loaded = await store.load();
      expect(loaded!.mixById('rediscover'), isNotNull);
      expect(loaded.mixById('nope'), isNull);
    });

    test('load with nothing saved returns null, not an error', () async {
      expect(await store.load(), isNull);
    });
  });

  group('server scoping', () {
    test('refuses to write with no active server', () async {
      activeServer = null;
      expect(() => store.save(_feed()), throwsA(isA<StateError>()));
    });

    test('reads tolerate no active server', () async {
      await store.save(_feed());
      store.reset();
      activeServer = null;
      expect(await store.load(), isNull);
    });

    test('never serves one server\'s feed under another', () async {
      await store.save(_feed());
      store.reset();

      activeServer = 'server-b';
      // server-b has no snapshot of its own; it must not inherit A's.
      expect(await store.load(), isNull);
    });

    test('a snapshot stamped for the wrong server is rejected', () async {
      // Simulates a file that got written with a mismatched stamp — the
      // stamp is authoritative, not the directory it was found in.
      final dir = Directory(p.join(temp.path, 'support', 'server-a'))
        ..createSync(recursive: true);
      File(p.join(dir.path, ForYouFeedStore.fileName)).writeAsStringSync(
        jsonEncode(_feed(serverId: 'server-elsewhere').toJson()),
      );

      expect(await store.load(), isNull);
    });

    test(
      'a feed that lands after a change of server goes to its own',
      () async {
        await store.save(_feed(mixId: 'a-old'));
        activeServer = 'server-b';
        store.reset();
        await store.save(_feed(serverId: 'server-b', mixId: 'b-mix'));

        // Begun while the first server was the active one.
        await store.save(_feed(mixId: 'a-new'));
        expect((await store.load())!.mixes.single.id, 'b-mix');
        store.reset();
        expect((await store.load())!.mixes.single.id, 'b-mix');

        activeServer = 'server-a';
        store.reset();
        expect((await store.load())!.mixes.single.id, 'a-new');
      },
    );

    test('each server keeps its own snapshot', () async {
      await store.save(_feed(mixId: 'a-mix'));

      activeServer = 'server-b';
      store.reset();
      await store.save(_feed(serverId: 'server-b', mixId: 'b-mix'));

      store.reset();
      expect((await store.load())!.mixes.single.id, 'b-mix');

      activeServer = 'server-a';
      store.reset();
      expect((await store.load())!.mixes.single.id, 'a-mix');
    });
  });

  group('freshness', () {
    bool fresh({String server = 'server-a', int day = 100, int listens = 30}) =>
        _feed().isFreshFor(serverId: server, day: day, listens: listens);

    test('holds for its server and its day', () {
      expect(fresh(), isTrue);
      expect(fresh(server: 'server-b'), isFalse);
      expect(fresh(day: 101), isFalse);
    });

    test('a young log makes it again when the listens have doubled', () {
      expect(fresh(listens: 59), isTrue);
      expect(fresh(listens: 60), isFalse);
      // Too few to say anything yet.
      final empty = _feed(listens: 0);
      bool at(int n) =>
          empty.isFreshFor(serverId: 'server-a', day: 100, listens: n);
      expect(at(5), isTrue);
      expect(at(12), isFalse);
    });

    test('a day of music goes from four to four', () {
      final evening = ForYouFeed.dayOf(DateTime(2026, 8, 24, 23, 30));
      expect(ForYouFeed.dayOf(DateTime(2026, 8, 25, 3, 59)), evening);
      expect(ForYouFeed.dayOf(DateTime(2026, 8, 25, 4)), evening + 1);
    });
  });

  test('a feed of 0.1.0 loads, out of date, with the kinds it had', () async {
    final dir = Directory(p.join(temp.path, 'support', 'server-a'))
      ..createSync(recursive: true);
    final mix = _feed().mixes.single.toJson();
    File(p.join(dir.path, ForYouFeedStore.fileName)).writeAsStringSync(
      jsonEncode({
        'version': 1,
        'serverId': 'server-a',
        'dayBucket': 100,
        'revision': 3,
        'mixes': [
          mix,
          for (final kind in ['timeCapsule', 'artistRadio', 'essentials'])
            {...mix, 'id': kind, 'kind': kind},
        ],
      }),
    );
    final feed = (await store.load())!;
    expect(feed.mixes, hasLength(4));
    expect(feed.isFreshFor(serverId: 'server-a', day: 100, listens: 0), false);
  });

  group('corruption tolerance', () {
    Future<void> writeRaw(String content) async {
      final dir = Directory(p.join(temp.path, 'support', 'server-a'))
        ..createSync(recursive: true);
      File(
        p.join(dir.path, ForYouFeedStore.fileName),
      ).writeAsStringSync(content);
    }

    test('a truncated file loads as null rather than throwing', () async {
      await writeRaw('{"version":1,"serverId":"server-a","mixes":[');
      expect(await store.load(), isNull);
    });

    test('an empty file loads as null', () async {
      await writeRaw('');
      expect(await store.load(), isNull);
    });

    test(
      'a snapshot from an older schema is discarded, not migrated',
      () async {
        await writeRaw(
          jsonEncode({
            'version': 0,
            'serverId': 'server-a',
            'mixes': [
              {'id': 'x', 'title': 'X', 'tracks': []},
            ],
          }),
        );
        expect(await store.load(), isNull);
      },
    );

    test('a card with no usable tracks is dropped', () async {
      await writeRaw(
        jsonEncode({
          'version': 1,
          'serverId': 'server-a',
          'dayBucket': 1,
          'revision': 1,
          'mixes': [
            {'id': 'empty', 'title': 'Empty', 'tracks': []},
          ],
        }),
      );
      // Every card dropped means no feed at all — regenerate.
      expect(await store.load(), isNull);
    });
  });

  group('clear', () {
    test('removes the file and the in-memory copy', () async {
      await store.save(_feed());
      await store.clear();

      expect(await store.load(), isNull);
      final file = File(
        p.join(temp.path, 'support', 'server-a', ForYouFeedStore.fileName),
      );
      expect(file.existsSync(), isFalse);
    });
  });
}
