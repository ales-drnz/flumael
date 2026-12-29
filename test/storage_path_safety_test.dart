// Ids and extensions come from servers, room hosts and peers: none of them may
// decide where a file lands. The check is not an `assert`, which no release
// build has.

import 'dart:io';

import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'helpers/memory_path_provider.dart';

const _server = '11111111-2222-3333-4444-555555555555';

const _hostile = [
  '../../../.bash',
  '..',
  '.',
  '',
  r'..\\..\\Startup\\evil',
  'a/b',
  'C:evil',
  '.hidden',
  'nul\u0000.txt',
  'NUL',
];

void main() {
  late Directory root;

  setUp(() => root = installMemoryPathProvider());
  tearDown(() => removeMemoryPathProvider(root));

  void expectInside(String path, Directory dir) {
    expect(p.isWithin(dir.path, p.normalize(path)), isTrue, reason: path);
    expect(
      path.split('/').skip(dir.path.split('/').length),
      isNot(contains('..')),
    );
  }

  group('a hostile id stays inside its server directory', () {
    for (final id in _hostile) {
      test(id.isEmpty ? '(empty)' : id.replaceAll('\u0000', 'NUL'), () async {
        final songs = await ServerStoragePaths.songsDir(_server);
        final art = await ServerStoragePaths.artworkDir(_server);

        expectInside(
          await ServerStoragePaths.songPath(_server, id, 'mp3'),
          songs,
        );
        expectInside(await ServerStoragePaths.artworkPath(_server, id), art);
        final large = await ServerStoragePaths.largeArtworkPath(_server, id);
        expectInside(large, art);
        expect(ServerStoragePaths.isLargeArtwork(large), isTrue);
        expectInside(
          await ServerStoragePaths.offlineCoverPath(_server, id),
          songs,
        );
        expectInside(await ServerStoragePaths.compositePath(_server, id), art);
      });
    }

    test('and writing to the path lands there', () async {
      final path = await ServerStoragePaths.songPath(
        _server,
        '../../../.bash',
        'rc',
      );
      await File(path).writeAsString('x');
      expect(File(p.join(root.path, '.bashrc')).existsSync(), isFalse);
      expect(p.basename(path), isNot(contains('bash')));
    });
  });

  test('a hostile extension cannot leave the file name', () async {
    for (final ext in ['../../x', 'a/b', r'a\\b', '', '.', '..', 'x' * 40]) {
      final path = await ServerStoragePaths.songPath(_server, '42', ext);
      expect(p.basename(path), '42.bin', reason: ext);
    }
  });

  test('ordinary ids keep their paths', () async {
    final songs = await ServerStoragePaths.songsDir(_server);
    expect(
      await ServerStoragePaths.songPath(_server, '12345', '.flac'),
      '${songs.path}/12/12345.flac',
    );
    const guid = '0123456789abcdef0123456789abcdef';
    expect(
      p.basename(await ServerStoragePaths.artworkPath(_server, guid)),
      '$guid.jpg',
    );
    expect(
      p.basename(await ServerStoragePaths.compositePath(_server, 'abc~d1f0')),
      'abc~d1f0.jpg',
    );
  });

  test('a hashed id finds its file again', () async {
    const id = 'album/with slash';
    final first = await ServerStoragePaths.offlineCoverPath(_server, id);
    await File(first).writeAsString('x');
    expect(
      await ServerStoragePaths.existingOfflineCoverPath(_server, id),
      first,
    );
  });
}
