import 'dart:math' as math;

import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_sync.dart';
import 'package:flutter_test/flutter_test.dart';

/// Replays [ops] on [list] with the meanings `planQueueEdits` documents —
/// mpv's: a move's target is the index before the entry is taken out.
List<String> _apply(List<String> list, List<QueueOp> ops) {
  final out = [...list];
  for (final op in ops) {
    switch (op) {
      case QueueRemove(:final index):
        out.removeAt(index);
      case QueueAppend(:final keys):
        out.addAll(keys);
      case QueueMove(:final from, :final to):
        final item = out.removeAt(from);
        out.insert(to > from ? to - 1 : to, item);
    }
  }
  return out;
}

void main() {
  group('planQueueEdits', () {
    test('turns any queue into the room\'s, keeping the playing entry', () {
      final rnd = math.Random(42);
      for (var run = 0; run < 400; run++) {
        final pool = List.generate(12, (i) => 'k$i');
        final current = ([
          ...pool,
        ]..shuffle(rnd)).take(rnd.nextInt(10) + 1).toList();
        final playing = current[rnd.nextInt(current.length)];
        final target = ([...pool]..shuffle(rnd)).take(rnd.nextInt(12)).toList();
        if (!target.contains(playing)) {
          target.insert(rnd.nextInt(target.length + 1), playing);
        }
        final ops = planQueueEdits(
          current: current,
          target: target,
          playing: playing,
        )!;
        expect(
          _apply(current, ops),
          target,
          reason: 'run $run: $current → $target via $ops',
        );
        // The playing entry is never removed.
        var tracked = [...current];
        for (final op in ops) {
          if (op is QueueRemove) expect(tracked[op.index], isNot(playing));
          tracked = _apply(tracked, [op]);
        }
      }
    });

    test('is empty when nothing changed', () {
      expect(
        planQueueEdits(current: ['a', 'b'], target: ['a', 'b'], playing: 'a'),
        isEmpty,
      );
    });

    test('appending is one op', () {
      expect(
        planQueueEdits(
          current: ['a', 'b'],
          target: ['a', 'b', 'c', 'd'],
          playing: 'a',
        ),
        [
          const QueueAppend(['c', 'd']),
        ],
      );
    });

    test('gives up when the playing entry left the room\'s queue', () {
      expect(
        planQueueEdits(current: ['a', 'b'], target: ['b', 'c'], playing: 'a'),
        isNull,
      );
    });
  });

  group('decideSync', () {
    test('holds inside the tolerance', () {
      expect(decideSync(expectedMs: 10000, actualMs: 9995), isA<SyncHold>());
      expect(decideSync(expectedMs: 10000, actualMs: 10005), isA<SyncHold>());
    });

    test('speeds up when behind and slows down when ahead, within 1 %', () {
      final behind = decideSync(expectedMs: 10000, actualMs: 9970) as SyncNudge;
      expect(behind.rate, greaterThan(1));
      expect(behind.rate, lessThanOrEqualTo(1.01));
      final ahead = decideSync(expectedMs: 10000, actualMs: 10040) as SyncNudge;
      expect(ahead.rate, lessThan(1));
      expect(ahead.rate, greaterThanOrEqualTo(0.99));
    });

    test('jumps when too far to drift back', () {
      final a = decideSync(expectedMs: 60000, actualMs: 59900);
      expect(a, isA<SyncSeek>());
      expect((a as SyncSeek).positionMs, 60000);
    });
  });

  group('RoomClockSync', () {
    test('recovers the offset from symmetric round trips', () {
      final sync = RoomClockSync();
      // Host clock = guest clock + 5000; one-way delay 10 ms.
      for (var i = 0; i < 5; i++) {
        final sent = i * 2000;
        sync.add(sentMs: sent, hostMs: sent + 10 + 5000, receivedMs: sent + 20);
      }
      expect(sync.offsetMs, closeTo(5000, 0.5));
      expect(sync.hostTimeAt(100), 5100);
    });

    test('trusts the fastest round trips over a slow outlier', () {
      final sync = RoomClockSync();
      sync.add(sentMs: 0, hostMs: 5010, receivedMs: 20);
      sync.add(sentMs: 100, hostMs: 5110, receivedMs: 120);
      sync.add(sentMs: 200, hostMs: 5210, receivedMs: 220);
      // 400 ms there, 0 back: the midpoint is 200 ms wrong.
      sync.add(sentMs: 300, hostMs: 5700, receivedMs: 700);
      expect(sync.offsetMs, closeTo(5000, 0.5));
    });
  });

  group('RoomClock', () {
    test('extrapolates only while playing', () {
      const c = RoomClock(
        current: 'k',
        positionMs: 1000,
        hostMs: 50,
        playing: true,
      );
      expect(c.positionAt(1050), 2000);
      const p = RoomClock(current: 'k', positionMs: 1000, hostMs: 50);
      expect(p.positionAt(1050), 1000);
    });
  });

  group('parseByteRange', () {
    test('reads the forms mpv and browsers send', () {
      expect(parseByteRange(null, 100), isNull);
      expect(parseByteRange('bytes=0-', 100), (start: 0, end: 99));
      expect(parseByteRange('bytes=10-19', 100), (start: 10, end: 19));
      expect(parseByteRange('bytes=90-500', 100), (start: 90, end: 99));
      expect(parseByteRange('bytes=-10', 100), (start: 90, end: 99));
    });

    test('rejects a range past the end', () {
      expect(() => parseByteRange('bytes=100-', 100), throwsRangeError);
      expect(() => parseByteRange('bytes=50-10', 100), throwsRangeError);
    });
  });

  group('identity', () {
    test('a signature verifies for its key and nothing else', () async {
      final a = await RoomIdentity.ephemeral();
      final b = await RoomIdentity.ephemeral();
      final msg = [1, 2, 3, ...b.publicKey];
      final sig = await a.sign(msg);
      expect(
        await RoomIdentity.verify(
          publicKey: a.publicKey,
          message: msg,
          signature: sig,
        ),
        isTrue,
      );
      expect(
        await RoomIdentity.verify(
          publicKey: b.publicKey,
          message: msg,
          signature: sig,
        ),
        isFalse,
      );
      final other = [1, 2, 4, ...b.publicKey];
      expect(
        await RoomIdentity.verify(
          publicKey: a.publicKey,
          message: other,
          signature: sig,
        ),
        isFalse,
      );
    });

    test('the fingerprint is eight stable symbols', () async {
      final a = await RoomIdentity.ephemeral();
      final f1 = roomFingerprint(a.publicKey);
      expect(f1, hasLength(8));
      expect(roomFingerprint(a.publicKey), f1);
      for (final s in f1) {
        expect(s.color, inInclusiveRange(0, roomFingerprintColors - 1));
      }
    });

    test('codes avoid misread characters and normalise what is typed', () {
      final rnd = math.Random(1);
      for (var i = 0; i < 200; i++) {
        final c = newRoomCode(rnd);
        expect(c, hasLength(6));
        expect(c, isNot(matches(RegExp('[01OIL]'))));
      }
      expect(normalizeRoomCode('k7q 2m-9'), 'K7Q2M9');
    });
  });

  group('protocol', () {
    test('state and intents survive the wire', () {
      const state = RoomState(
        name: 'Serata',
        visibility: RoomVisibility.codeOnly,
        members: [
          RoomMember(
            id: 'h',
            name: 'Alex',
            color: 0,
            device: 'PC',
            isHost: true,
          ),
          RoomMember(
            id: 'g',
            name: 'Marco',
            color: 2,
            device: 'Mac',
            permissions: RoomPermissions.canAdd,
            sync: RoomSyncState.inSync,
            offsetMs: 8,
          ),
        ],
        queue: [
          RoomTrack(
            key: 'k1',
            itemId: '42',
            title: 'Undertow',
            artist: 'Luca',
            durationMs: 262000,
            addedBy: 'g',
          ),
        ],
      );
      final decoded = decodeRoomFrame(
        encodeRoomFrame('state', {'state': state.toJson()}),
      )!;
      expect(
        RoomState.fromJson(
          Map<String, dynamic>.from(decoded.body['state'] as Map),
        ),
        state,
      );

      for (final intent in <RoomIntent>[
        const RoomPlay(),
        const RoomSeek(1234),
        const RoomMove('k1', 3),
        const RoomAdd(['1', '2']),
        const RoomShuffle(true),
      ]) {
        final back = RoomIntent.fromJson(intent.toJson())!;
        expect(back.toJson(), intent.toJson());
      }
    });

    test('permissions gate intents', () {
      expect(
        const RoomAdd(['1']).allowedBy(RoomPermissions.listenOnly),
        isFalse,
      );
      expect(const RoomAdd(['1']).allowedBy(RoomPermissions.canAdd), isTrue);
      expect(const RoomMove('k', 1).allowedBy(RoomPermissions.canAdd), isFalse);
      expect(const RoomPause().allowedBy(RoomPermissions.all), isTrue);
    });

    test('a garbage frame is dropped, not thrown', () {
      expect(decodeRoomFrame('not json'), isNull);
      expect(decodeRoomFrame('[1,2]'), isNull);
      expect(decodeRoomFrame('{"x":1}'), isNull);
      expect(decodeRoomFrame(42), isNull);
    });
  });
}
