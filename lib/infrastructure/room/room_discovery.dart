import 'dart:async';
import 'dart:io';

import 'package:bonsoir/bonsoir.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/service_host.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// Announces a hosted room on the local network (DNS-SD over mDNS).
///
/// Works on a LAN and on a virtual network that carries multicast. One that
/// only routes IP does not carry it — there the invite link or the address
/// is how guests come in.
class RoomAdvertiser {
  BonsoirBroadcast? _broadcast;

  /// Goes up with every start and stop: a start that another overtook stops
  /// what it began.
  int _turn = 0;

  /// Starts announcing a room called [name] on [port], hosted by the
  /// device [hostId]. Failing to announce is not fatal: the room still
  /// works by link and address.
  Future<void> start({
    required String name,
    required int port,
    required String hostId,
  }) async {
    final turn = ++_turn;
    await _stop();
    if (turn != _turn) return;
    try {
      final b = BonsoirBroadcast(
        printLogs: false,
        service: BonsoirService(
          name: name,
          type: roomServiceType,
          port: port,
          attributes: {'v': '$roomProtocolVersion', 'id': hostId},
        ),
      );
      await b.initialize();
      await b.start();
      if (turn != _turn) return await b.stop();
      _broadcast = b;
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'room', context: 'mdns broadcast');
    }
  }

  Future<void> stop() {
    _turn++;
    return _stop();
  }

  Future<void> _stop() async {
    final b = _broadcast;
    _broadcast = null;
    if (b == null) return;
    try {
      await b.stop();
    } catch (_) {
      // Already gone with the network.
    }
  }
}

/// A room found on the network, with what it says about itself.
class DiscoveredRoom {
  final RoomAddress address;
  final RoomInfo info;
  const DiscoveredRoom(this.address, this.info);
}

/// Looks for rooms on the local network and asks each one for its summary
/// (`/info`), so the list can say who hosts it, how many are in and what
/// is playing. A room announced by this device itself ([selfId]) is left
/// out.
class RoomBrowser {
  RoomBrowser({required this.selfId});
  final String selfId;

  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _sub;
  Timer? _refresh;

  /// As [RoomAdvertiser]'s.
  int _turn = 0;

  /// Service name → the room, once resolved and answering.
  final Map<String, DiscoveredRoom> _rooms = {};
  final Map<String, BonsoirService> _resolved = {};

  /// The most rooms asked and listed: anyone on the network can announce any
  /// number, and each is a request every few seconds.
  static const int maxRooms = 32;
  final _controller = StreamController<List<DiscoveredRoom>>.broadcast();

  Stream<List<DiscoveredRoom>> get rooms => _controller.stream;
  List<DiscoveredRoom> get current => _rooms.values.toList();

  /// Whether discovery could start at all (it cannot on a platform without
  /// mDNS support, or with Avahi missing on Linux).
  bool available = true;

  Future<void> start() async {
    if (_discovery != null) return;
    final turn = ++_turn;
    StreamSubscription<BonsoirDiscoveryEvent>? sub;
    try {
      final d = BonsoirDiscovery(printLogs: false, type: roomServiceType);
      await d.initialize();
      sub = d.eventStream?.listen((event) {
        if (turn == _turn) _onEvent(event);
      });
      await d.start();
      if (turn != _turn) {
        await sub?.cancel();
        return await d.stop();
      }
      _sub = sub;
      _discovery = d;
      // The summary changes (people come in, the track changes); asking
      // again now and then keeps the list honest.
      _refresh = Timer.periodic(const Duration(seconds: 8), (_) => _reload());
    } catch (e, s) {
      unawaited(sub?.cancel());
      available = false;
      ErrorReporter.report(e, s, source: 'room', context: 'mdns discovery');
      _emit();
    }
  }

  void _onEvent(BonsoirDiscoveryEvent event) {
    final d = _discovery;
    switch (event) {
      case BonsoirDiscoveryServiceFoundEvent(:final service):
        if (service.attributes['id'] == selfId) return;
        if (d != null) {
          unawaited(
            Future<void>.sync(
              () => d.serviceResolver.resolveService(service),
            ).catchError((Object _) {}),
          );
        }
      case BonsoirDiscoveryServiceResolvedEvent(:final service):
      case BonsoirDiscoveryServiceUpdatedEvent(:final service):
        if (service.attributes['id'] == selfId ||
            announcedHost(service) == null) {
          return;
        }
        if (keepBounded(_resolved, service.name, service, max: maxRooms)) {
          unawaited(_load(service));
        }
      case BonsoirDiscoveryServiceLostEvent(:final service):
        _resolved.remove(service.name);
        if (_rooms.remove(service.name) != null) _emit();
      default:
        break;
    }
  }

  Future<void> _load(BonsoirService service) async {
    final host = await reachableHost(announcedHost(service)!);
    final address = RoomAddress(host, service.port);
    final info = await RoomInfo.fetch(address);
    if (_resolved[service.name] != service) return; // Lost meanwhile.
    if (info == null || info.hostId == selfId) {
      if (_rooms.remove(service.name) != null) _emit();
      return;
    }
    _rooms[service.name] = DiscoveredRoom(address, info);
    _emit();
  }

  void _reload() {
    for (final s in [..._resolved.values]) {
      unawaited(_load(s));
    }
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(current);
  }

  Future<void> stop() async {
    _turn++;
    _refresh?.cancel();
    await _sub?.cancel();
    _sub = null;
    final d = _discovery;
    _discovery = null;
    if (d != null) {
      try {
        await d.stop();
      } catch (_) {
        // Already gone with the network.
      }
    }
    _rooms.clear();
    _resolved.clear();
  }

  Future<void> dispose() async {
    await stop();
    await _controller.close();
  }
}

/// This device's addresses others could reach a room at: every IPv4
/// address that is not loopback (LAN or virtual network), LAN ones
/// first. They go into the invite link.
Future<List<String>> roomHostAddresses() async {
  try {
    final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    final all = [
      for (final i in ifaces)
        for (final a in i.addresses)
          if (!a.isLoopback && !a.isLinkLocal) a.address,
    ];
    int rank(String a) {
      if (a.startsWith('192.168.') || a.startsWith('10.')) return 0;
      if (RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(a)) return 0;
      return 1;
    }

    all.sort((a, b) => rank(a).compareTo(rank(b)));
    return all;
  } catch (_) {
    return const [];
  }
}
