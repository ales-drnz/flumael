// What is in the Library counts as said, up to a point.

import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../collection/collection_fakes.dart';

void main() {
  test('artists, albums, and the artist of a song', () {
    final all = TasteAnswers.none.withPieces([
      artist('a'),
      album('x', by: 'b'),
      song('s', by: 'c'),
    ]);
    expect({for (final a in all.artists) a.id}, {'a', 'c'});
    expect([for (final a in all.albums) a.id], ['x']);
  });

  test('once each, and only the last ones of many', () {
    final said = TasteAnswers.none.withPieces([artist('a')]);
    final all = said.withPieces([
      for (var i = 0; i < 9; i++) album('$i'),
      artist('a'),
    ], most: 3);
    expect(all.artists, hasLength(1));
    expect({for (final a in all.albums) a.id}, {'8', '7'});
  });
}
