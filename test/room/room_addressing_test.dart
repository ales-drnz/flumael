import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flumael/infrastructure/friends/friend_discovery.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_discovery.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/service_host.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flutter_test/flutter_test.dart';

PlayableTrack _track(String mediaId) => PlayableTrack(
  track: const MediaEntity(id: '1', name: 't', type: MediaItemType.song),
  mediaId: mediaId,
  playSessionId: 's',
  playbackSource: 'Streaming',
);

/// The system's side of being found: what runs, by name.
class _Network extends BonsoirPlatformInterface {
  final running = <String>[];

  @override
  BonsoirAction<BonsoirBroadcastEvent> createBroadcastAction(
    BonsoirService service, {
    bool printLogs = false,
  }) => _Action(running, service.name);

  @override
  BonsoirAction<BonsoirDiscoveryEvent> createDiscoveryAction(
    String type, {
    bool printLogs = false,
  }) => _Action(running, 'browse');
}

class _Action<T extends BonsoirEvent> implements BonsoirAction<T> {
  _Action(this.running, this.name);
  final List<String> running;
  final String name;
  static const _slow = Duration(milliseconds: 20);

  @override
  Stream<T>? get eventStream => null;
  @override
  Future<void> initialize() => Future.delayed(_slow);
  @override
  Future<void> start() => Future.delayed(_slow, () => running.add(name));
  @override
  Future<void> stop() async => running.remove(name);
  @override
  bool get isReady => true;
  @override
  bool get isStopped => false;
}

void main() {
  group('RoomAddress.parse', () {
    test('reads addresses as people type them', () {
      expect(RoomAddress.parse('192.168.1.5')!.addresses, [
        const RoomAddress('192.168.1.5'),
      ]);
      expect(RoomAddress.parse(' pc-di-alex:5000 ')!.addresses, [
        const RoomAddress('pc-di-alex', 5000),
      ]);
      expect(RoomAddress.parse('[fd7a:115c:a1e0::1]:47000')!.addresses, [
        const RoomAddress('fd7a:115c:a1e0::1', 47000),
      ]);
      expect(
        RoomAddress.parse('fd7a:115c:a1e0::1')!.addresses.single.port,
        roomDefaultPort,
      );
      expect(RoomAddress.parse(''), isNull);
      expect(RoomAddress.parse('pc:99999'), isNull);
      expect(RoomAddress.parse('http://x/y'), isNull);
    });

    test('an invite link round-trips every address and the code', () {
      final link = RoomAddress.inviteLink(
        ['192.168.1.5', '100.64.0.2'],
        47321,
        code: 'K7Q2M9',
        hostId: '0123456789abcdef',
      );
      final parsed = RoomAddress.parse(link)!;
      expect(parsed.addresses, const [
        RoomAddress('192.168.1.5'),
        RoomAddress('100.64.0.2'),
      ]);
      expect(parsed.code, 'K7Q2M9');
      expect(parsed.hostId, '0123456789abcdef');
    });

    test('an IPv6 host is bracketed in URLs', () {
      expect(
        const RoomAddress('fd7a::1', 80).http.toString(),
        'http://[fd7a::1]',
      );
    });
  });

  group('a device found on the network', () {
    BonsoirService found(List<String> addresses, {String? hostname}) =>
        BonsoirService(
          name: 'Room',
          type: '_flumael._tcp',
          port: 47321,
          hostAddresses: addresses,
          hostname: hostname,
        );

    test('is reached at its IPv4 address, though an iPhone gives the '
        'link-local one first', () {
      expect(
        announcedHost(
          found(['fe80::1cb8:d610:8872:a62f%en0', 'fd7a::1', '192.168.1.26']),
        ),
        '192.168.1.26',
      );
      expect(announcedHost(found(['fe80::1%en0', 'fd7a::1'])), 'fd7a::1');
      expect(announcedHost(found(['fe80::1%en0'])), 'fe80::1%en0');
      expect(announcedHost(found([], hostname: 'pc.local.')), 'pc.local.');
      expect(announcedHost(found([])), isNull);
    });

    test('gives the player an address FFmpeg reads', () {
      Uri at(String host) => RoomAddress(
        host,
      ).http.replace(pathSegments: ['stream', 'token', 'k', 'a%25b']);
      expect(
        RoomAddress.forPlayer(at('fe80::1%en0')),
        'http://[fe80::1%en0]:47321/stream/token/k/a%2525b',
      );
      for (final host in ['192.168.1.26', 'fd7a::1', 'pc.local']) {
        expect(RoomAddress.forPlayer(at(host)), at(host).toString());
      }
    });
  });

  test('a member with a field this version does not know is understood', () {
    final member = RoomMember.fromJson(const {
      'id': 'g',
      'n': 'Marco',
      'col': 2,
      'dev': 'Mac',
      'via': 'lan',
    });
    expect(member.name, 'Marco');
    expect(member.device, 'Mac');
  });

  group('RoomHost.entryKeys', () {
    test('never carry the media id (which may hold a server token)', () {
      final keys = RoomHost.entryKeys([
        _track('https://plex.local/part/1?X-Plex-Token=secret'),
      ]);
      expect(keys.single, isNot(contains('secret')));
      expect(keys.single, isNot(contains('plex')));
    });

    test('tell two entries of the same track apart, and stay put', () {
      final a = _track('/music/a.flac');
      final b = _track('/music/b.flac');
      final keys = RoomHost.entryKeys([a, b, a]);
      expect(keys.toSet(), hasLength(3));
      // Appending does not change the keys of what was already there.
      expect(RoomHost.entryKeys([a, b, a, b]).take(3), keys);
    });
  });

  test('a room artwork namespace is a stable UUID per host', () {
    final a = RoomGuest.artworkNamespaceFor('abcd');
    expect(a, RoomGuest.artworkNamespaceFor('abcd'));
    expect(a, isNot(RoomGuest.artworkNamespaceFor('abce')));
    // The shape the cache's orphan sweep recognises.
    expect(
      a,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
        ),
      ),
    );
  });

  test('a guest controls only what the host allowed', () {
    const outside = RoomControls();
    expect(
      outside.canControl && outside.canEditQueue && outside.canAdd,
      isTrue,
    );
    const guest = RoomControls(
      guest: true,
      permissions: RoomPermissions.canAdd,
    );
    expect(guest.canControl, isFalse);
    expect(guest.canEditQueue, isFalse);
    expect(guest.canAdd, isTrue);
    expect(guest.canShuffleRepeat, isFalse);
    const host = RoomControls(hosting: true);
    expect(host.canControl && host.canShuffleRepeat, isTrue);
  });

  group('stopped, or started again, while it starts', () {
    late _Network network;
    late BonsoirPlatformInterface before;

    setUp(() {
      before = BonsoirPlatformInterface.instance;
      BonsoirPlatformInterface.instance = network = _Network();
    });
    tearDown(() => BonsoirPlatformInterface.instance = before);

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 150));

    test('a room is announced under its last name, or not at all', () async {
      final advertiser = RoomAdvertiser();
      Future<void> start(String name) =>
          advertiser.start(name: name, port: 1, hostId: 'me');
      unawaited(start('One'));
      unawaited(start('Two'));
      await settle();
      expect(network.running, ['Two']);
      unawaited(start('Three'));
      await advertiser.stop();
      await settle();
      expect(network.running, isEmpty);
    });

    test('nobody goes on looking for rooms', () async {
      final browser = RoomBrowser(selfId: 'me');
      unawaited(browser.start());
      await browser.dispose();
      await settle();
      expect(network.running, isEmpty);
    });

    test('a device is not announced to friends, nor looks for them', () async {
      final discovery = FriendDiscovery(selfId: 'me');
      Future<void> announce(String name) =>
          discovery.announce(name: name, color: 0, port: 1);
      unawaited(announce('One'));
      unawaited(announce('Two'));
      await settle();
      expect(network.running, ['Two']);
      unawaited(announce('Three'));
      await discovery.unannounce();
      await settle();
      expect(network.running, isEmpty);
      unawaited(announce('Four'));
      unawaited(discovery.browse());
      await discovery.stop();
      await settle();
      expect(network.running, isEmpty);
    });
  });
}
