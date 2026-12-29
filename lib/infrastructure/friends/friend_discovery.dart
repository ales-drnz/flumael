import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/service_host.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// Someone's Flumael found on the local network.
class NearbyPerson {
  final String id;
  final String name;
  final int color;
  final RoomAddress address;
  const NearbyPerson({
    required this.id,
    required this.name,
    required this.color,
    required this.address,
  });
}

/// Announces this device's friends node on the network, and finds the
/// others' — the same DNS-SD as rooms, so it reaches a LAN and any virtual
/// network that carries multicast.
/// Only an id, a name and a colour are announced; what is playing travels
/// to friends only, over authenticated links.
class FriendDiscovery {
  FriendDiscovery({required this.selfId});
  final String selfId;

  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _sub;

  /// Go up with every start and stop: a start that another overtook stops
  /// what it began.
  int _announceTurn = 0;
  int _browseTurn = 0;
  final Map<String, NearbyPerson> _people = {};

  /// The most people kept: anyone on the network can announce any number.
  static const int maxPeople = 64;
  final _changes = StreamController<List<NearbyPerson>>.broadcast();

  Stream<List<NearbyPerson>> get people => _changes.stream;
  List<NearbyPerson> get current => _people.values.toList();
  bool available = true;

  Future<void> announce({
    required String name,
    required int color,
    required int port,
  }) async {
    final turn = ++_announceTurn;
    await _stopBroadcast();
    if (turn != _announceTurn) return;
    try {
      final b = BonsoirBroadcast(
        printLogs: false,
        service: BonsoirService(
          name: name,
          type: friendServiceType,
          port: port,
          attributes: {
            'v': '$friendProtocolVersion',
            'id': selfId,
            'n': name.length > 40 ? name.substring(0, 40) : name,
            'col': '$color',
          },
        ),
      );
      await b.initialize();
      await b.start();
      if (turn != _announceTurn) return await b.stop();
      _broadcast = b;
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'friends', context: 'mdns broadcast');
    }
  }

  /// Stops announcing (still browsing, to find friends).
  Future<void> unannounce() {
    _announceTurn++;
    return _stopBroadcast();
  }

  Future<void> _stopBroadcast() async {
    final b = _broadcast;
    _broadcast = null;
    try {
      await b?.stop();
    } catch (_) {
      // Already gone with the network.
    }
  }

  Future<void> browse() async {
    if (_discovery != null) return;
    final turn = ++_browseTurn;
    StreamSubscription<BonsoirDiscoveryEvent>? sub;
    try {
      final d = BonsoirDiscovery(printLogs: false, type: friendServiceType);
      await d.initialize();
      sub = d.eventStream?.listen((event) {
        if (turn != _browseTurn) return;
        switch (event) {
          case BonsoirDiscoveryServiceFoundEvent(:final service):
            if (service.attributes['id'] == selfId) return;
            unawaited(
              Future<void>.sync(
                () => d.serviceResolver.resolveService(service),
              ).catchError((Object _) {}),
            );
          case BonsoirDiscoveryServiceResolvedEvent(:final service):
          case BonsoirDiscoveryServiceUpdatedEvent(:final service):
            unawaited(_add(service, turn));
          case BonsoirDiscoveryServiceLostEvent(:final service):
            final id = service.attributes['id'];
            if (id != null && _people.remove(id) != null) _emit();
          default:
            break;
        }
      });
      await d.start();
      if (turn != _browseTurn) {
        await sub?.cancel();
        return await d.stop();
      }
      _sub = sub;
      _discovery = d;
    } catch (e, s) {
      unawaited(sub?.cancel());
      available = false;
      ErrorReporter.report(e, s, source: 'friends', context: 'mdns discovery');
      _emit();
    }
  }

  Future<void> _add(BonsoirService service, int turn) async {
    final id = service.attributes['id'];
    final announced = announcedHost(service);
    if (id == null || id == selfId || announced == null) return;
    final host = await reachableHost(announced);
    if (turn != _browseTurn) return;
    final person = NearbyPerson(
      id: id,
      name: clipText(service.attributes['n'] ?? service.name, 40),
      color:
          (int.tryParse(service.attributes['col'] ?? '') ?? 0) %
          roomAvatarPaletteSize,
      address: RoomAddress(host, service.port),
    );
    if (keepBounded(_people, id, person, max: maxPeople)) _emit();
  }

  void _emit() {
    if (!_changes.isClosed) _changes.add(current);
  }

  /// Stops looking for the others (still announcing).
  Future<void> rest() async {
    _browseTurn++;
    final sub = _sub;
    final discovery = _discovery;
    _sub = null;
    _discovery = null;
    if (_people.isNotEmpty) {
      _people.clear();
      _emit();
    }
    await sub?.cancel();
    try {
      await discovery?.stop();
    } catch (_) {
      // Already gone.
    }
  }

  Future<void> stop() async {
    await unannounce();
    await rest();
  }
}
