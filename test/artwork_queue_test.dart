// Covers that wait to be fetched: which goes first, which is let go, and what
// is asked for again after a failure that passes.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_queue.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_retries.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_music_service.dart';
import 'helpers/memory_path_provider.dart';

class _Network extends DeviceNetwork {
  final back = StreamController<void>.broadcast();

  @override
  Stream<void> get connections => back.stream;
}

ArtworkRef _ref(String id, {String? version}) =>
    ArtworkRef(serverId: 'srv', itemId: id, version: version);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late _Network network;

  setUp(() {
    tmp = installMemoryPathProvider(prefix: 'flumael_art_queue_');
    ArtworkCacheService.debugResetNegCacheForTests();
    network = _Network();
  });
  tearDown(() => removeMemoryPathProvider(tmp));

  ProviderContainer container(FakeMusicService service) {
    final c = ProviderContainer(
      overrides: [
        currentServerIdProvider.overrideWithValue('srv'),
        musicServiceProvider.overrideWithValue(service),
        catalogueServiceProvider.overrideWithValue(service),
        deviceNetworkProvider.overrideWithValue(network),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  FakeMusicService slow({int ms = 20}) => FakeMusicService(
    preScaled: true,
    artworkProvider: (_) async {
      await Future<void>.delayed(Duration(milliseconds: ms));
      return Uint8List.fromList([1, 2, 3]);
    },
  );

  group('a fling over covers that are not here', () {
    test('asks for what it stops on, not for what it passed', () async {
      final service = slow();
      final c = container(service);
      const all = 300;
      const inSight = 24;
      final subs = <ProviderSubscription<Object?>>[];
      for (var i = 0; i < all; i++) {
        subs.add(c.listen(artworkBytesProvider(_ref('c$i')), (_, _) {}));
        if (i >= inSight) subs[i - inSight].close();
        if (i % inSight == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }
      final covers = await Future.wait([
        for (var i = all - inSight; i < all; i++)
          c.read(artworkBytesProvider(_ref('c$i')).future),
      ]);
      expect(covers, everyElement([1, 2, 3]));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      // What was being fetched as it went by, and what is in sight.
      expect(service.artworkCalls.length, lessThan(all ~/ 2));
    });

    test('one let go is asked for when it is looked at again', () async {
      final service = slow();
      final c = container(service);
      final busy = [
        for (var i = 0; i < 6; i++)
          c.listen(artworkBytesProvider(_ref('b$i')), (_, _) {}),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final away = c.listen(artworkBytesProvider(_ref('late')), (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 5));
      away.close();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(service.artworkCalls, isNot(contains('late')));

      c.listen(artworkBytesProvider(_ref('late')), (_, _) {});
      expect(await c.read(artworkBytesProvider(_ref('late')).future), [
        1,
        2,
        3,
      ]);
      for (final sub in busy) {
        sub.close();
      }
    });

    test('who must have a cover has it, also one that scrolled away', () async {
      final service = slow();
      final c = container(service);
      for (var i = 0; i < 6; i++) {
        c.listen(artworkBytesProvider(_ref('b$i')), (_, _) {});
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final away = c.listen(artworkBytesProvider(_ref('kept')), (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 5));
      // A download, or the song that plays.
      final must = ArtworkCacheService.getOrFetch(
        service: service,
        serverId: 'srv',
        itemId: 'kept',
      );
      // The home screen's widget, which draws nothing.
      final once = readArtworkBytes(c, _ref('once'));
      away.close();
      expect(await must, isNotNull);
      expect(await once, [1, 2, 3]);
    });
  });

  group('ArtworkQueue', () {
    test('the newest screen first, each in its own order', () async {
      final queue = ArtworkQueue(slots: 1);
      await queue.enter(ArtworkTicket()..join(null));
      final order = <String>[];
      final tickets = <String, ArtworkTicket>{};
      void ask(String name) {
        final ticket = tickets[name] = ArtworkTicket()..join(null);
        unawaited(queue.enter(ticket).then((_) => order.add(name)));
      }

      ask('old 1');
      ask('old 2');
      ask('raised');
      await Future<void>.delayed(ArtworkQueue.batch * 1.5);
      ask('new 1');
      ask('new 2');
      queue.raise(tickets['raised']!);
      for (var i = 0; i < 5; i++) {
        queue.leave();
        await pumpEventQueue();
      }
      expect(order, ['new 1', 'new 2', 'raised', 'old 1', 'old 2']);
    });

    test('a slot goes past the ones let go, and is free after them', () async {
      final queue = ArtworkQueue(slots: 1);
      await queue.enter(ArtworkTicket()..join(null));
      final gone = queue.enter(ArtworkTicket()..join(() => false));
      queue.leave();
      expect(await gone, isFalse);
      expect(await queue.enter(ArtworkTicket()..join(() => false)), isTrue);
    });
  });

  group('a cover that failed for now', () {
    test('comes while it stays on screen, when the network is back', () async {
      var down = true;
      final service = FakeMusicService(
        preScaled: true,
        artworkProvider: (_) => down
            ? throw const ArtworkTransientException('away')
            : Uint8List.fromList([7]),
      );
      final c = container(service);
      for (var i = 0; i < 20; i++) {
        c.listen(artworkBytesProvider(_ref('f$i')), (_, _) {});
      }
      await Future.wait([
        for (var i = 0; i < 20; i++)
          c.read(artworkBytesProvider(_ref('f$i')).future),
      ]);
      await pumpEventQueue();
      expect(service.artworkCalls, hasLength(20));

      // The network is back, the server is not: one cover is asked, not twenty.
      network.back.add(null);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(service.artworkCalls, hasLength(21));

      down = false;
      network.back.add(null);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      for (var i = 0; i < 20; i++) {
        expect(c.read(artworkBytesProvider(_ref('f$i'))).value, [7]);
      }
      expect(service.artworkCalls, hasLength(41));
      expect(network.back.hasListener, isFalse, reason: 'nothing waits');
    });

    test('a real "no cover" is not asked for again', () async {
      final service = FakeMusicService(preScaled: true);
      final c = container(service);
      c.listen(artworkBytesProvider(_ref('none')), (_, _) {});
      await c.read(artworkBytesProvider(_ref('none')).future);
      expect(network.back.hasListener, isFalse);
      expect(service.artworkCalls, hasLength(1));
    });

    testWidgets('the wait grows, and nothing is asked out of sight', (
      tester,
    ) async {
      final retries = ArtworkRetries(network);
      var asked = 0;
      var looked = true;
      final cover = ArtworkRetry(
        serverId: 'srv',
        wanted: () => looked,
        again: () async {
          asked++;
          return false;
        },
      );
      retries.add(cover);
      await tester.pump(const Duration(seconds: 4));
      expect(asked, 0);
      await tester.pump(const Duration(seconds: 2)); // 5
      expect(asked, 1);
      await tester.pump(const Duration(seconds: 10)); // 5 + 10
      expect(asked, 2);
      await tester.pump(const Duration(hours: 1));
      expect(asked, inInclusiveRange(12, 20)); // Every five minutes.

      looked = false;
      final before = asked;
      await tester.pump(const Duration(hours: 1));
      expect(asked, before);
      looked = true;
      cover.wake();
      await tester.pump(ArtworkRetries.longest);
      expect(asked, before + 1);

      cover.close();
      await tester.pump(const Duration(hours: 1));
      expect(asked, before + 1);
      // A timer left over would fail the test.
    });
  });

  test('a cover the server names now is not hidden by an old "no"', () async {
    Uint8List? cover;
    final service = FakeMusicService(
      preScaled: true,
      artworkProvider: (_) => cover,
    );
    final c = container(service);
    expect(await readArtworkBytes(c, _ref('new')), isNull);
    cover = Uint8List.fromList([5]);
    expect(await readArtworkBytes(c, _ref('new', version: 'v1')), [5]);
  });

  test('the bytes out of sight are bounded, the oldest let go first', () async {
    idleArtworkMax = 250;
    addTearDown(() => idleArtworkMax = 32 << 20);
    final service = FakeMusicService(
      preScaled: true,
      artworkProvider: (_) => Uint8List(100),
    );
    final c = container(service);
    final first = <Uint8List?>[
      for (var i = 0; i < 4; i++) await readArtworkBytes(c, _ref('m$i')),
    ];
    await pumpEventQueue();
    expect(await readArtworkBytes(c, _ref('m3')), same(first[3]));
    expect(await readArtworkBytes(c, _ref('m0')), isNot(same(first[0])));
  });
}
