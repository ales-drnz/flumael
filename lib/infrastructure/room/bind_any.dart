import 'dart:io';

/// Binds an HTTP server, for a socket of its own.
typedef HttpBinder =
    Future<HttpServer> Function(InternetAddress address, int port);

Future<HttpServer> _bind(InternetAddress address, int port) =>
    HttpServer.bind(address, port);

/// An HTTP server on every address of this device: [port] when it is free,
/// any free port otherwise (the invite or the friend's hello carries it).
///
/// IPv6's `::` first — dual-stack, it takes IPv4 too — then, when IPv6 is
/// unusable altogether (switched off on the host: no port binds there),
/// IPv4's `0.0.0.0`.
Future<HttpServer> bindAnyAddress(int port, {HttpBinder bind = _bind}) async {
  SocketException? last;
  for (final address in [InternetAddress.anyIPv6, InternetAddress.anyIPv4]) {
    for (final p in {port, 0}) {
      try {
        return await bind(address, p);
      } on SocketException catch (e) {
        last = e;
      }
    }
  }
  throw last ?? const SocketException('no address to bind');
}
