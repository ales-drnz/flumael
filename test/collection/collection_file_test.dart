// The Library as a file: what it says, what it never says, and how what is in
// it is found again. A file may come from anyone.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_file.dart';
import 'package:flumael/infrastructure/collection/collection_finder.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter_test/flutter_test.dart';

import 'collection_fakes.dart';

Uint8List _bytes(Object json) => utf8.encode(jsonEncode(json));

Matcher _refused(CollectionFileProblem p) => throwsA(
  isA<CollectionFileException>().having((e) => e.problem, 'problem', p),
);

void main() {
  test('what is written is read back', () {
    final read = CollectionFile.decode(
      CollectionFile.encode(
        Collection(
          pieces: [
            album('x', name: 'Zètà', year: 2001),
            artist('a'),
          ],
          excepted: [song('s')],
          setAside: [album('q')],
        ),
      ),
    );
    expect(
      [for (final e in read) (e.name, e.mark)],
      [
        ('Zètà', CollectionMark.added),
        ('a', CollectionMark.added),
        ('s', CollectionMark.excepted),
        ('q', CollectionMark.setAside),
      ],
    );
    expect(read.first.year, 2001);
    expect(read[2].album, 'Album x');
  });

  test('only names, years and ids are in it', () {
    final text = utf8.decode(
      CollectionFile.encode(
        Collection(
          pieces: [
            song('s').copyWith(
              streamKey: '/library/parts/1/file.flac?token=SECRET',
              overview: 'words',
              imageTag: 'tag',
              playCount: 9,
            ),
          ],
        ),
      ),
    );
    final item = ((jsonDecode(text) as Map)['items'] as List).single as Map;
    expect(item.keys.toSet(), {'type', 'name', 'artist', 'album', 'id'});
    expect(text, isNot(contains('SECRET')));
  });

  test('what is not a library is refused', () {
    const no = CollectionFileProblem.notALibrary;
    expect(() => CollectionFile.decode(utf8.encode('hello')), _refused(no));
    expect(
      () => CollectionFile.decode(Uint8List.fromList([0xff, 0xfe, 0x00])),
      _refused(no),
    );
    expect(() => CollectionFile.decode(_bytes([1])), _refused(no));
    expect(
      () => CollectionFile.decode(_bytes({'format': 'other', 'items': []})),
      _refused(no),
    );
    expect(
      () => CollectionFile.decode(
        _bytes({'format': CollectionFile.format, 'version': 99, 'items': []}),
      ),
      _refused(CollectionFileProblem.tooNew),
    );
    expect(
      () => CollectionFile.decode(Uint8List(CollectionFile.maxBytes + 1)),
      _refused(CollectionFileProblem.tooLarge),
    );
    expect(
      () => CollectionFile.decode(
        _bytes({
          'format': CollectionFile.format,
          'version': 1,
          'items': List.filled(CollectionFile.maxEntries + 1, 0),
        }),
      ),
      _refused(CollectionFileProblem.tooLarge),
    );
  });

  test('a bad entry costs itself, and an id that is not one is dropped', () {
    final read = CollectionFile.decode(
      _bytes({
        'format': CollectionFile.format,
        'version': 1,
        'items': [
          7,
          {'type': 'server', 'name': 'x'},
          {'type': 'album'},
          {'type': 'album', 'name': 'x' * 600},
          {'type': 'album', 'name': 'x', 'mark': 'owned'},
          {
            'type': 'album',
            'name': 'ok',
            'id': '../../etc/passwd',
            'year': 'z',
          },
        ],
      }),
    );
    expect(read.single.name, 'ok');
    expect(read.single.id, isNull);
    expect(read.single.year, isNull);
  });

  group('found on a server', () {
    CollectionEntry entry(MediaEntity e) =>
        CollectionEntry.of(e, CollectionMark.added);

    test('by id only when the name agrees', () async {
      final finder = CollectionFinder(
        FakeServer(
          albums: [
            album('x', name: 'Mare'),
            album('y', name: 'Sole'),
          ],
        ),
      );
      expect((await finder.find(entry(album('x', name: 'Mare'))))?.id, 'x');
      expect((await finder.find(entry(album('x', name: 'Sole'))))?.id, 'y');
    });

    test('by name, whatever the case and the accents', () async {
      final finder = CollectionFinder(
        FakeServer(albums: [album('9', name: 'L’Età D’Oro')]),
      );
      // The fake server looks for the words as they are.
      final found = await finder.find(entry(album('x', name: 'l’età d’oro')));
      expect(found?.id, '9');
      expect(foldedName('Skagur Mós'), foldedName('SKAGUR MOS'));
      expect(foldedName('( )'), isNot(foldedName('[ ]')));
      expect(foldedName('Mare (Deluxe)'), isNot(foldedName('Mare')));
      expect(foldedName('東京'), isNot(foldedName('大阪')));
    });

    test('another artist is another album, and a doubt is no answer', () async {
      final finder = CollectionFinder(
        FakeServer(
          albums: [
            album('1', name: 'Live', by: 'b'),
            album('2', name: 'Live', by: 'c', year: 1990),
            album('3', name: 'Live', by: 'c', year: 2000),
          ],
        ),
      );
      expect(await finder.find(entry(album('x', name: 'Live'))), isNull);
      expect(
        await finder.find(entry(album('x', name: 'Live', by: 'c'))),
        isNull,
      );
      final year = await finder.find(
        entry(album('x', name: 'Live', by: 'c', year: 2000)),
      );
      expect(year?.id, '3');
    });

    test('all of them in their order, with how far it is', () async {
      final finder = CollectionFinder(
        FakeServer(albums: [for (var i = 0; i < 9; i++) album('x$i')]),
      );
      final done = <double>[];
      final found = await finder.findAll([
        for (var i = 0; i < 10; i++) entry(album('x$i')),
      ], onProgress: done.add);
      expect(
        [for (final e in found) e?.id],
        [for (var i = 0; i < 9; i++) 'x$i', null],
      );
      expect(done.last, 1);
    });
  });
}
