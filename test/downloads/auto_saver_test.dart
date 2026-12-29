// What the app saves by itself is what is listened to: not what is skipped,
// and never two songs at once.
import 'dart:async';

import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/services/auto_download_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../player/player_harness.dart' show track;

void main() {
  late StreamController<PlayableTrack?> current;
  late StreamController<bool> audible;
  late List<String> saved;

  /// The save under way of each song, let end by the test.
  late Map<String, Completer<void>> saves;
  late AutoSaver saver;

  void start({PlayableTrack? initial}) {
    current = StreamController.broadcast(sync: true);
    audible = StreamController.broadcast(sync: true);
    saved = [];
    saves = {};
    saver = AutoSaver(
      current: current.stream,
      initial: initial,
      audible: audible.stream,
      save: (t, {required stillHeard}) {
        saved.add(t.itemId);
        return (saves[t.itemId] = Completer()).future;
      },
    );
  }

  Future<void> seconds(WidgetTester time, int n) async {
    for (var i = 0; i < n; i++) {
      await time.pump(const Duration(seconds: 1));
    }
  }

  testWidgets('ten songs skipped, only the one that stays is saved', (
    time,
  ) async {
    start();
    audible.add(true);
    for (var i = 0; i < 10; i++) {
      current.add(track('$i'));
      await seconds(time, 1);
    }
    expect(saved, isEmpty);
    await seconds(time, 3);
    expect(saved, isEmpty);
    await seconds(time, 1);
    expect(saved, ['9']);
    // Its lyrics came, and it plays on: once is enough.
    current.add(track('9', lyrics: 'la la'));
    await seconds(time, 60);
    expect(saved, ['9']);
    saver.dispose();
  });

  testWidgets('a pause is no listening, and a queue put back is not heard', (
    time,
  ) async {
    start(initial: track('a'));
    await seconds(time, 60);
    expect(saved, isEmpty);
    audible.add(true);
    await seconds(time, 3);
    audible.add(false);
    await seconds(time, 60);
    expect(saved, isEmpty);
    audible.add(true);
    await seconds(time, 2);
    expect(saved, ['a']);
    saver.dispose();
  });

  testWidgets('one at a time: the next waits, and goes if it is skipped', (
    time,
  ) async {
    start();
    audible.add(true);
    current.add(track('a'));
    await seconds(time, 5);
    current.add(track('b'));
    await seconds(time, 8);
    current.add(track('c'));
    await seconds(time, 8);
    expect(saved, ['a']);
    saves['a']!.complete();
    await time.pump();
    expect(saved, ['a', 'c']);

    // Skipped to one not heard yet: its turn comes with its five seconds.
    current.add(track('d'));
    await seconds(time, 2);
    saves['c']!.complete();
    await time.pump();
    expect(saved, ['a', 'c']);
    await seconds(time, 3);
    expect(saved, ['a', 'c', 'd']);
    saver.dispose();
  });
}
