// What is in the Library, by what was added and what was taken out.

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flutter_test/flutter_test.dart';

import 'collection_fakes.dart';

void main() {
  test('an artist brings the albums and their songs', () {
    final c = Collection().adding(artist('a'));
    expect(c.holds(album('x')), isTrue);
    expect(c.holds(song('s')), isTrue);
    expect(c.holds(album('y', by: 'b')), isFalse);
  });

  test('one album out of an artist, and back', () {
    var c = Collection().adding(artist('a')).removing(album('x'));
    expect(c.holds(album('x')), isFalse);
    expect(c.holds(song('s')), isFalse, reason: 'with its album');
    expect(c.holds(album('z')), isTrue);
    c = c.adding(album('x'));
    expect(c.holds(album('x')), isTrue);
    expect(c.pieces, hasLength(1), reason: 'the artist has it already');
    expect(c.excepted, isEmpty);
  });

  test('one song out of an album, and an album added whole again', () {
    var c = Collection().adding(album('x')).removing(song('s'));
    expect(c.holds(song('s')), isFalse);
    expect(c.holds(song('t')), isTrue);
    c = c.removing(album('x')).adding(album('x'));
    expect(c.holds(song('s')), isTrue);
  });

  test('a song alone does not bring its album, and shows its artist', () {
    final c = Collection().adding(song('s'));
    expect(c.holds(album('x')), isFalse);
    expect(c.says(artist('a')), isNull);
    expect(c.says(artist('b')), isFalse);
  });

  test('an album of an artist who is in under another name of theirs', () {
    final c = Collection(pieces: [artist('a')], throughArtist: const {'q'});
    expect(c.holds(album('q', by: 'other')), isTrue);
    expect(c.holds(song('s', on: 'q', by: 'guest')), isTrue);
  });

  test('what is added is suggested again no more, and is not set aside', () {
    final c = Collection().settingAside(album('x')).adding(album('x'));
    expect(c.isSetAside(album('x')), isFalse);
  });

  group('joined with another', () {
    test('what the other leaves out stays out', () {
      final other = Collection()
          .adding(artist('a'))
          .removing(album('x'))
          .settingAside(album('q', by: 'b'));
      final all = Collection().adding(album('z', by: 'b')).joining(other);
      expect(all.holds(album('z', by: 'b')), isTrue);
      expect(all.holds(album('y')), isTrue);
      expect(all.holds(album('x')), isFalse);
      expect(all.isSetAside(album('q', by: 'b')), isTrue);
    });

    test('but nothing that was in goes', () {
      final other = Collection().adding(artist('a')).removing(album('x'));
      final all = Collection().adding(album('x')).joining(other);
      expect(all.holds(album('x')), isTrue);
    });
  });
}
