import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bonsoir/bonsoir.dart';
import 'package:flumael/infrastructure/room/service_host.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A server that says it is on the local network. Both are its own words: the
/// address is shown before anything is sent there.
class NearbyServer {
  final String name;
  final String address;

  const NearbyServer({required this.name, required this.address});
}

/// Whether the servers of [type] can be looked for on this system.
bool searchesNearby(String type) =>
    type == 'samba' || type == 'jellyfin' && !Platform.isIOS;

/// The servers of a type that make themselves known, for as long as it is
/// listened to: shares over DNS-SD, Jellyfin by its own question. The others
/// have nothing to look for.
final nearbyServersProvider = StreamProvider.autoDispose
    .family<List<NearbyServer>, String>(
      (ref, type) => switch (type) {
        'samba' => _shares(),
        // Apple lets no app ask a whole network without its own permit.
        'jellyfin' when searchesNearby(type) => _jellyfin(),
        _ => const Stream.empty(),
      },
      retry: (_, _) => null,
    );

/// The most that are kept: anything on the network can answer any number of
/// times.
const int _most = 16;
const int _nameMost = 60;

/// What a host can be made of. It becomes part of a share's address, where a
/// `/` would move it elsewhere.
final RegExp _host = RegExp(r'^[A-Za-z0-9._:-]{1,253}$');

Stream<List<NearbyServer>> _shares() {
  final found = <String, NearbyServer>{};
  BonsoirDiscovery? discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? events;
  late final StreamController<List<NearbyServer>> out;

  Future<void> add(BonsoirService service) async {
    final address = await _nameOrAddress(service);
    if (address == null || out.isClosed) return;
    // An IPv6 address has no place before a share's name.
    if (!_host.hasMatch(address) || address.contains(':')) return;
    final server = NearbyServer(
      name: clipText(service.name, _nameMost),
      address: address,
    );
    if (keepBounded(found, service.name, server, max: _most)) {
      out.add([...found.values]);
    }
  }

  Future<void> start() async {
    try {
      final d = discovery = BonsoirDiscovery(
        printLogs: false,
        type: '_smb._tcp',
      );
      await d.initialize();
      if (out.isClosed) return;
      events = d.eventStream?.listen((event) {
        switch (event) {
          case BonsoirDiscoveryServiceFoundEvent(:final service):
            unawaited(
              Future<void>.sync(
                () => d.serviceResolver.resolveService(service),
              ).catchError((Object _) {}),
            );
          case BonsoirDiscoveryServiceResolvedEvent(:final service):
          case BonsoirDiscoveryServiceUpdatedEvent(:final service):
            unawaited(add(service));
          case BonsoirDiscoveryServiceLostEvent(:final service):
            if (found.remove(service.name) != null && !out.isClosed) {
              out.add([...found.values]);
            }
          default:
            break;
        }
      });
      await d.start();
      if (out.isClosed) await d.stop();
    } catch (e, s) {
      // Nothing on the system answers for it: the address is typed.
      ErrorReporter.reportOnce(e, s, source: 'network', key: 'nearby shares');
    }
  }

  out = StreamController(
    onListen: () => unawaited(start()),
    onCancel: () async {
      unawaited(out.close());
      await events?.cancel();
      try {
        await discovery?.stop();
      } catch (_) {
        // Already gone with the network.
      }
    },
  );
  return out.stream;
}

/// The `.local` name where the system can open it, since an address changes;
/// else the address.
Future<String?> _nameOrAddress(BonsoirService service) async {
  final name = service.hostname?.replaceFirst(RegExp(r'\.$'), '');
  if (name != null && name.isNotEmpty) {
    try {
      if ((await InternetAddress.lookup(name)).isNotEmpty) return name;
    } on SocketException catch (_) {
      // This system does not look up such names.
    }
  }
  return announcedHost(service);
}

const int _jellyfinPort = 7359;

/// Asked again: the question and its answers are single packets, which get
/// lost.
const List<Duration> _asks = [
  Duration.zero,
  Duration(seconds: 1),
  Duration(seconds: 4),
  Duration(seconds: 10),
];

Stream<List<NearbyServer>> _jellyfin() {
  final found = <String, NearbyServer>{};
  RawDatagramSocket? socket;
  final timers = <Timer>[];
  late final StreamController<List<NearbyServer>> out;

  Future<void> start() async {
    try {
      final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      if (out.isClosed) return s.close();
      socket = s..broadcastEnabled = true;
      s.listen((event) {
        if (event != RawSocketEvent.read) return;
        final server = jellyfinAnswer(s.receive()?.data ?? const []);
        if (server == null || out.isClosed) return;
        if (keepBounded(found, server.address, server, max: _most)) {
          out.add([...found.values]);
        }
      }, onError: (Object _) {});
      for (final after in _asks) {
        timers.add(
          Timer(after, () {
            try {
              s.send(
                utf8.encode('Who is JellyfinServer?'),
                InternetAddress('255.255.255.255'),
                _jellyfinPort,
              );
            } on SocketException catch (_) {
              // No network to ask: the address is typed.
            }
          }),
        );
      }
    } catch (e, s) {
      ErrorReporter.reportOnce(e, s, source: 'network', key: 'nearby jellyfin');
    }
  }

  out = StreamController(
    onListen: () => unawaited(start()),
    onCancel: () {
      for (final t in timers) {
        t.cancel();
      }
      socket?.close();
      unawaited(out.close());
    },
  );
  return out.stream;
}

/// The server in an answer to the question, or null where it is not one.
NearbyServer? jellyfinAnswer(List<int> bytes) {
  if (bytes.isEmpty || bytes.length > 4096) return null;
  try {
    if (jsonDecode(utf8.decode(bytes)) case {
      'Address': final String address,
      'Name': final String name,
    } when address.length <= 200) {
      final uri = Uri.tryParse(address);
      if (uri == null ||
          !(uri.isScheme('http') || uri.isScheme('https')) ||
          !_host.hasMatch(uri.host) ||
          uri.userInfo.isNotEmpty) {
        return null;
      }
      return NearbyServer(
        name: name.trim().isEmpty ? uri.host : clipText(name.trim(), _nameMost),
        address: address,
      );
    }
  } on FormatException catch (_) {
    // Something else that listens on that port.
  }
  return null;
}
