// `sweepOrphanServerDirs` — reaps per-server dirs nothing uses any more (a
// left room's covers, a half-purged server) and nothing else: registered
// servers, the room still joined and every directory that is not
// UUID-shaped (plugin caches) survive.

import 'dart:io';

import 'package:flumael/infrastructure/storage/orphan_sweep.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'helpers/memory_path_provider.dart';

const _server = '11111111-1111-4111-8111-111111111111';
const _room = '22222222-2222-5222-8222-222222222222';
const _leftRoom = '33333333-3333-5333-8333-333333333333';

void main() {
  late Directory tmp;
  late Directory support;
  late Directory cache;

  setUp(() async {
    tmp = installMemoryPathProvider(prefix: 'flumael_orphan_sweep_');
    support = await ServerStoragePaths.persistentRoot();
    cache = await ServerStoragePaths.cacheRoot();
    for (final root in [support, cache]) {
      for (final name in [_server, _room, _leftRoom, 'WebKit']) {
        final d = Directory(p.join(root.path, name, 'ab'));
        await d.create(recursive: true);
        await File(p.join(d.path, 'x.jpg')).writeAsBytes([1, 2, 3]);
      }
    }
  });

  tearDown(() => removeMemoryPathProvider(tmp));

  bool exists(Directory root, String name) =>
      Directory(p.join(root.path, name)).existsSync();

  test('removes only unused UUID dirs, in both roots', () async {
    final removed = await sweepOrphanServerDirs(
      registered: {_server},
      alsoKeep: {_room},
    );

    expect(removed, 2);
    for (final root in [support, cache]) {
      expect(exists(root, _server), isTrue);
      expect(exists(root, _room), isTrue, reason: 'the room still joined');
      expect(exists(root, 'WebKit'), isTrue, reason: 'not ours');
      expect(exists(root, _leftRoom), isFalse);
    }
  });

  test('a name that only looks like a server id is kept', () async {
    const foreign = [
      'Cache.db-shm',
      'drift_flutter',
      'com.apple.nsurlsessiond',
      'aaaaaaaa-1111-4222-8333-44444444444', // one char short
      'aaaaaaaa11114222833344444444444', // no dashes
      'zzzzzzzz-1111-4222-8333-444444444444', // non-hex
    ];
    for (final name in foreign) {
      await Directory(p.join(cache.path, name)).create();
    }

    await sweepOrphanServerDirs(registered: {_server});

    for (final name in foreign) {
      expect(exists(cache, name), isTrue, reason: name);
    }
  });

  test('a server list not loaded yet keeps everything', () async {
    expect(await sweepOrphanServerDirs(registered: {}), 0);
    for (final root in [support, cache]) {
      expect(exists(root, _leftRoom), isTrue);
    }
  });

  test('a reaped namespace can be written to again', () async {
    // Memoise the shard as created, as an artwork write would.
    await ServerStoragePaths.artworkPath(_leftRoom, 'abcdef');
    await sweepOrphanServerDirs(registered: {_server});

    final path = await ServerStoragePaths.artworkPath(_leftRoom, 'abcdef');
    await File(path).writeAsBytes([1]);
    expect(File(path).existsSync(), isTrue);
  });
}
