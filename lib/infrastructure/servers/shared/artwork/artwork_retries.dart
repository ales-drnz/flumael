import 'dart:async';

import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Covers that did not come for a passing reason, and are still looked at:
/// asked for again when the network is back, and after a wait that grows from
/// [first] to [longest].
///
/// A server away has one cover asked, not all of them: the others follow only
/// when that one is answered.
class ArtworkRetries {
  ArtworkRetries(this._network);

  final DeviceNetwork _network;

  static const first = Duration(seconds: 5);
  static const longest = Duration(minutes: 5);

  final _servers = <String, _Waiting>{};
  StreamSubscription<void>? _connections;

  /// Keeps [cover] until it is answered or [ArtworkRetry.close]d.
  void add(ArtworkRetry cover) {
    (_servers[cover.serverId] ??= _Waiting()).covers.add(cover);
    cover._retries = this;
    _connections ??= _network.connections.listen(
      (_) {
        for (final server in _servers.values) {
          server.wait = first;
          unawaited(_ask(server));
        }
      },
      // A system that cannot say: the wait alone is left.
      onError: (Object _) {},
    );
    _arm(_servers[cover.serverId]!);
  }

  /// The server gave another cover: it is back, and the wait is short again.
  void answered(String serverId) {
    final server = _servers[serverId];
    if (server == null || server.asking || server.wait <= first) return;
    server.wait = first;
    server.timer?.cancel();
    _arm(server);
  }

  void _arm(_Waiting server) {
    if (server.asking || (server.timer?.isActive ?? false)) return;
    if (!server.covers.any((c) => c.wanted())) return;
    server.timer = Timer(server.wait, () => unawaited(_ask(server)));
  }

  Future<void> _ask(_Waiting server) async {
    if (server.asking) return;
    server.timer?.cancel();
    final cover = server.covers.where((c) => c.wanted()).firstOrNull;
    // Out of sight, all of them: `wake` starts again.
    if (cover == null) return;
    server.asking = true;
    // Last, so that one the server always fails on does not stand before the
    // others.
    server.covers
      ..remove(cover)
      ..add(cover);
    final answered = await cover.again();
    server.asking = false;
    if (answered) {
      server.wait = first;
      final others = [
        for (final c in server.covers)
          if (c != cover && c.wanted()) c,
      ];
      cover.close();
      for (final other in others) {
        unawaited(
          other.again().then((answered) {
            if (answered) other.close();
          }),
        );
      }
    } else {
      final next = server.wait * 2;
      server.wait = next > longest ? longest : next;
    }
    _arm(server);
  }

  void _remove(ArtworkRetry cover) {
    final server = _servers[cover.serverId];
    if (server == null || !server.covers.remove(cover)) return;
    if (server.covers.isNotEmpty) return;
    server.timer?.cancel();
    _servers.remove(cover.serverId);
    if (_servers.isEmpty) _stopListening();
  }

  void _stopListening() {
    // Where the system cannot say, stopping fails as well.
    _connections?.cancel().ignore();
    _connections = null;
  }

  void dispose() {
    for (final server in _servers.values) {
      server.timer?.cancel();
    }
    _servers.clear();
    _stopListening();
  }
}

class _Waiting {
  final covers = <ArtworkRetry>[];
  Duration wait = ArtworkRetries.first;
  Timer? timer;
  bool asking = false;
}

/// One cover in [ArtworkRetries].
class ArtworkRetry {
  ArtworkRetry({
    required this.serverId,
    required this.wanted,
    required this.again,
  });

  final String serverId;

  /// Whether it is looked at now.
  final bool Function() wanted;

  /// Asks once more. True when the server answered, with a cover or without;
  /// never throws.
  final Future<bool> Function() again;

  ArtworkRetries? _retries;

  /// It is looked at again.
  void wake() {
    final server = _retries?._servers[serverId];
    if (server != null && server.covers.contains(this)) _retries!._arm(server);
  }

  void close() => _retries?._remove(this);
}

final artworkRetriesProvider = Provider<ArtworkRetries>((ref) {
  final retries = ArtworkRetries(ref.watch(deviceNetworkProvider));
  ref.onDispose(retries.dispose);
  return retries;
});
