import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The engine-stats poll builds a new map every second; emitting each one would
/// rebuild the track info sheet even when nothing changed.
void main() {
  test('equal values are not re-emitted', () async {
    final stream = ValueStream<Map<String, String>>(const {});
    final seen = <Map<String, String>>[];
    final sub = stream.stream.listen(seen.add);

    stream.addIfChanged({'codec': 'flac'}, mapEquals);
    stream.addIfChanged({'codec': 'flac'}, mapEquals);
    stream.addIfChanged({'codec': 'mp3'}, mapEquals);
    await Future<void>.delayed(Duration.zero);

    expect(seen, [
      {'codec': 'flac'},
      {'codec': 'mp3'},
    ]);
    await sub.cancel();
    await stream.close();
  });

  test('knows whether anyone is listening', () async {
    final stream = ValueStream<int>(0);
    expect(stream.hasListener, isFalse);
    final sub = stream.stream.listen((_) {});
    expect(stream.hasListener, isTrue);
    await sub.cancel();
    expect(stream.hasListener, isFalse);
    await stream.close();
  });

  test('what changes while nobody watches a provider is not lost', () async {
    final stream = ValueStream<int>(0);
    final provider = StreamProvider<int>((ref) async* {
      yield* stream.following;
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // As an app with no window does: read, and not listened to.
    container.read(provider);
    await Future<void>.delayed(Duration.zero);
    stream
      ..add(1)
      ..add(2);
    await Future<void>.delayed(Duration.zero);

    final seen = <int?>[];
    container.listen(provider, (_, next) => seen.add(next.value));
    await Future<void>.delayed(Duration.zero);
    expect(container.read(provider).value, 2);
    expect(seen, isNot(contains(1)), reason: 'only the last is told');
    expect(seen.where((v) => v == 2), hasLength(lessThan(2)));

    stream.add(3);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(provider).value, 3);
    await stream.close();
  });
}
