import 'dart:math';

import 'package:flumael/player/audio/core/playlist_changes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// [held] after [changes], as mpv carries them out.
  List<int> apply(List<int> held, List<PlaylistChange> changes) {
    final list = [...held];
    for (final change in changes) {
      switch (change) {
        case RemoveEntry(:final at):
          list.removeAt(at);
        case InsertEntry(:final key, :final at):
          list.insert(at, key);
        case MoveEntry(:final from, :final to):
          final key = list.removeAt(from);
          list.insert(to > from ? to - 1 : to, key);
      }
    }
    return list;
  }

  test('lead from any playlist to any queue', () {
    final draw = Random(1);
    for (var run = 0; run < 500; run++) {
      List<int> some() => ([
        for (var i = 0; i < 12; i++) i,
      ]..shuffle(draw)).sublist(0, draw.nextInt(13));
      final (held, wanted) = (some(), some());
      expect(apply(held, playlistChanges(held, wanted)), wanted);
    }
  });

  test('one row moved is one command, however far', () {
    final held = [for (var i = 0; i < 1000; i++) i];
    final down = [...held]..removeAt(1);
    down.insert(900, 1);
    expect(playlistChanges(held, down), hasLength(1));
    expect(playlistChanges(down, held), hasLength(1));
    expect(playlistChanges(held, held), isEmpty);
  });
}
