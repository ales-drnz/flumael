import 'dart:async';

import 'package:dart_plex/dart_plex.dart';

/// A server of a linked Plex account.
class PlexLinkServer {
  const PlexLinkServer._(this._resource);

  final PlexResource _resource;

  String get id => _resource.clientIdentifier;
  String get name => _resource.name;

  /// Whether it is the account's own, and not one shared with it.
  bool get owned => _resource.owned;

  /// Its addresses on the local network, where one may be used.
  List<String> get localAddresses => [
    for (final c in _resource.rankedConnections())
      if (c.local) c.uri,
  ];

  /// Whether it is reached from elsewhere too.
  bool get isElsewhere => _resource.rankedConnections().any((c) => !c.local);

  PlexResource get _elsewhere => PlexResource(
    name: _resource.name,
    clientIdentifier: _resource.clientIdentifier,
    product: _resource.product,
    productVersion: _resource.productVersion,
    platform: _resource.platform,
    owned: _resource.owned,
    home: _resource.home,
    synced: _resource.synced,
    relay: _resource.relay,
    presence: _resource.presence,
    httpsRequired: _resource.httpsRequired,
    accessToken: _resource.accessToken,
    provides: _resource.provides,
    connections: [
      for (final c in _resource.connections)
        if (!c.local) c,
    ],
    device: _resource.device,
    publicAddress: _resource.publicAddress,
  );
}

/// The code of a [PlexLink] was not typed in time: ask for another.
class PlexCodeExpired implements Exception {
  const PlexCodeExpired();
}

/// The link was closed while something waited on it.
class PlexLinkClosed implements Exception {
  const PlexLinkClosed();
}

/// Signs in to Plex without a password: a code of four characters that the
/// user types at [page], in a browser where they are signed in already.
///
/// In order: [code], [servers], [reach]. Used once, and closed.
class PlexLink {
  PlexLink(
    this._client, {
    this.pollEvery = const Duration(seconds: 2),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static final Uri page = Uri.parse('https://plex.tv/link');

  /// Polls that may fail in a row: the phone was in the browser, and the
  /// system had cut its network.
  static const int _patience = 15;

  final PlexClient _client;
  final Duration pollEvery;
  final DateTime Function() _now;
  PlexPin? _pin;
  final _closed = Completer<void>();

  /// A new code to type at [page].
  Future<String> code() async {
    final pin = await _orClosed(_client.account.createPin(strong: false));
    _pin = pin;
    return pin.code;
  }

  /// The servers of the account, once the code was typed: its own first.
  /// Throws [PlexCodeExpired] when nobody did.
  Future<List<PlexLinkServer>> servers() async {
    final pin = _pin;
    if (pin == null) throw StateError('No code was asked for');
    var failures = 0;
    while (true) {
      await _orClosed(Future<void>.delayed(pollEvery));
      if (_now().toUtc().isAfter(pin.expiresAt)) throw const PlexCodeExpired();
      final PlexPin fresh;
      try {
        fresh = await _orClosed(_client.account.pollPin(id: pin.id));
        failures = 0;
      } on PlexException catch (e) {
        if (e.type == PlexErrorType.notFound) throw const PlexCodeExpired();
        if (++failures > _patience) rethrow;
        continue;
      }
      if (!fresh.isAuthenticated) continue;
      _client.setToken(fresh.authToken);
      break;
    }
    // Not through Plex's relay: its address changes, and it is kept.
    final found = await _orClosed(
      _client.account.fetchResources(includeRelay: false),
    );
    return [
      for (final owned in [true, false])
        for (final r in found)
          if (r.owned == owned) PlexLinkServer._(r),
    ];
  }

  /// The address of [server] that answers from here, and the token it takes;
  /// with [elsewhere] none of the local network is tried.
  Future<({String url, String token})> reach(
    PlexLinkServer server, {
    bool elsewhere = false,
  }) async {
    final connection = await _orClosed(
      _client.connectToResource(
        elsewhere ? server._elsewhere : server._resource,
      ),
    );
    return (url: connection.uri, token: _client.token!);
  }

  Future<T> _orClosed<T>(Future<T> work) async {
    if (_closed.isCompleted) {
      work.ignore();
      throw const PlexLinkClosed();
    }
    final done = await Future.any<Object?>([
      work.then<Object?>((v) => (v,)),
      _closed.future,
    ]);
    if (done case (final T value,)) return value;
    work.ignore();
    throw const PlexLinkClosed();
  }

  /// Gives it up: whatever waits ends in [PlexLinkClosed].
  void close() {
    if (_closed.isCompleted) return;
    _closed.complete();
    _client.close();
  }
}
