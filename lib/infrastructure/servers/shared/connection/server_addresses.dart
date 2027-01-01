import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:http/http.dart' as http;

/// The addresses of one Plex or Jellyfin server, at home and away: the first
/// that answers is the one in use.
///
/// An address is asked who it is before anything else is sent to it, with
/// neither token nor account: on another network the same address may be
/// somebody else's machine. It is asked again after [doubt], which is what a
/// change of network does, and a request that did not get through.
class ServerAddresses {
  ServerAddresses(
    this.all, {
    required this.type,
    required this.identity,
    required http.Client Function() client,
  }) : assert(all.isNotEmpty, 'a server has an address'),
       _client = client,
       _current = all.first;

  final List<String> all;
  final String type;

  /// What the server calls itself ([identify]).
  final String identity;
  final http.Client Function() _client;

  static const patience = Duration(seconds: 5);

  /// Hears of a new address in use.
  void Function(String address)? onMoved;

  String _current;
  String get current => _current;

  int _doubts = 0;
  int? _sureAt;
  Future<String>? _asking;

  /// Whether [current] said it is the server, on the network of now.
  bool get isFound => _sureAt == _doubts;

  /// The network changed, or [current] did not answer: it has to say again who
  /// it is.
  void doubt() => _doubts++;

  /// The address in use, once it said it is the server. Throws a
  /// [SocketException] when none does.
  Future<String> inUse() {
    if (isFound) return Future.value(_current);
    return _asking ??= RequestScope.detached(
      _find,
    ).whenComplete(() => _asking = null);
  }

  Future<String> _find() async {
    while (true) {
      final at = _doubts;
      final found = await _first();
      // Another network by now: what answered was on the one before.
      if (at != _doubts) continue;
      if (found == null) {
        throw const SocketException('No address of the server answered');
      }
      _sureAt = at;
      if (found != _current) {
        _current = found;
        onMoved?.call(found);
      }
      return found;
    }
  }

  Future<String?> _first() async {
    final client = _client();
    final first = Completer<String?>();
    var left = all.length;
    Future<void> ask(String address) async {
      String? who;
      try {
        who = await identify(client, address, type: type);
      } catch (_) {
        // It does not answer from here: another may.
      }
      left--;
      if (first.isCompleted) return;
      if (who == identity) {
        first.complete(address);
      } else if (left == 0) {
        first.complete(null);
      }
    }

    try {
      for (final address in all) {
        unawaited(ask(address));
      }
      return await first.future;
    } finally {
      client.close();
    }
  }

  /// [url] at the address in use, when it was made for another of these.
  String moved(String url) {
    String? from;
    for (final address in all) {
      final prefix = _prefix(url, address);
      if (prefix != null && prefix.length > (from?.length ?? 0)) from = prefix;
    }
    return from == null ? url : '$_current${url.substring(from.length)}';
  }

  /// Whether [url] was made for one of these.
  bool has(String url) => all.any((a) => _prefix(url, a) != null);

  /// What of [url] is [address], as it was written or as a [Uri] spells it.
  static String? _prefix(String url, String address) {
    for (final spelt in {address, '${Uri.tryParse(address)}'}) {
      if (url.startsWith(spelt) &&
          (url.length == spelt.length ||
              const {'/', '?'}.contains(url[spelt.length]))) {
        return spelt;
      }
    }
    return null;
  }

  /// Who answers at [address]: Plex's machine identifier, Jellyfin's server
  /// id. Null when what answers is neither; throws when nothing does. No
  /// sign-in goes with it.
  ///
  /// A redirect is not an answer: whoever sends one speaks for another, and
  /// would get the token of what is asked next.
  static Future<String?> identify(
    http.Client client,
    String address, {
    required String type,
  }) async {
    final uri = Uri.parse(
      type == 'plex' ? '$address/identity' : '$address/System/Info/Public',
    );
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    final body = await () async {
      final response = await client.send(request);
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        bytes.addAll(chunk);
        // Neither says so much: whatever this is, it is not one of them.
        if (bytes.length > 64 * 1024) return null;
      }
      return response.statusCode == 200 ? bytes : null;
    }().timeout(patience);
    if (body == null) return null;
    try {
      final json = jsonDecode(utf8.decode(body));
      final id = switch (json) {
        {'MediaContainer': {'machineIdentifier': final String id}}
            when type == 'plex' =>
          id,
        {'Id': final String id} when type != 'plex' => id,
        _ => '',
      };
      return id.isEmpty ? null : id;
    } on FormatException {
      return null;
    }
  }
}
