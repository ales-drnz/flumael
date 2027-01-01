import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/servers/shared/connection/server_addresses.dart';
import 'package:flumael/infrastructure/servers/shared/connection/session_renewal.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// What a server's client sends its requests through, where it needs more than
/// its own: the address in use of a server with several, and, for Jellyfin, a
/// new session in the place of a refused one. (`PlexClient.tokenRenewer` is
/// Plex's own way to the second.)
class ServerTransport extends http.BaseClient {
  ServerTransport({http.Client? inner, this.addresses})
    : _inner = inner ?? defaultClient();

  final http.Client _inner;
  final ServerAddresses? addresses;

  /// Signs in again after a refusal; null for a server that cannot.
  SessionRenewal? renewal;

  static http.Client defaultClient() =>
      IOClient(HttpClient()..connectionTimeout = const Duration(seconds: 15));

  static final RegExp _token = RegExp('Token="([^"]*)"');

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request is! http.Request) return _inner.send(request);
    var url = request.url;
    if (addresses case final addresses? when addresses.has('$url')) {
      await addresses.inUse();
      url = Uri.parse(addresses.moved('$url'));
    }
    http.StreamedResponse response;
    try {
      response = await _inner.send(
        url == request.url ? request : _copy(request, url),
      );
    } on http.RequestAbortedException {
      rethrow;
    } catch (e) {
      if (e is! SocketException && e is! http.ClientException) rethrow;
      final moved = await _elsewhere(request, url);
      if (moved == null) rethrow;
      response = await _inner.send(_copy(request, url = moved));
    }

    final renewal = this.renewal;
    final header = request.headers['Authorization'];
    final sent = header == null ? null : _token.firstMatch(header)?.group(1);
    if (response.statusCode != 401 ||
        renewal == null ||
        sent == null ||
        SessionRenewal.isRunning) {
      return response;
    }
    final fresh = await renewal.renew(Uri.decodeComponent(sent));
    if (fresh == null) return response;
    unawaited(response.stream.listen(null).cancel());
    return _inner.send(
      _copy(request, url)
        ..headers['Authorization'] = header!.replaceFirst(
          _token,
          'Token="${Uri.encodeComponent(fresh)}"',
        ),
    );
  }

  /// Where to send [request] again, which [sent] did not answer: at another
  /// address of the server, and only what changes nothing there. Null for
  /// nowhere.
  Future<Uri?> _elsewhere(http.Request request, Uri sent) async {
    final addresses = this.addresses;
    if (addresses == null || !addresses.has('$sent')) return null;
    // Unless another one took its place meanwhile.
    if (addresses.moved('$sent') == '$sent') addresses.doubt();
    if (request.method != 'GET') return null;
    try {
      await addresses.inUse();
    } on SocketException {
      return null;
    }
    final now = Uri.parse(addresses.moved('$sent'));
    return now == sent ? null : now;
  }

  /// [request], which can be sent once only, to be sent to [url]. Who gives it
  /// up gives this up too.
  static http.Request _copy(http.Request request, Uri url) {
    final copy = switch (request) {
      http.Abortable(:final abortTrigger) => http.AbortableRequest(
        request.method,
        url,
        abortTrigger: abortTrigger,
      ),
      _ => http.Request(request.method, url),
    };
    copy
      ..followRedirects = request.followRedirects
      ..maxRedirects = request.maxRedirects
      ..persistentConnection = request.persistentConnection
      ..headers.addAll(request.headers);
    if (request.bodyBytes.isNotEmpty) copy.bodyBytes = request.bodyBytes;
    return copy;
  }

  @override
  void close() => _inner.close();
}

final RegExp _tokenInUrl = RegExp(
  r'([?&](?:X-Plex-Token|ApiKey|api_key)=)[^&#]*',
);

/// [url], made for a stream some time ago, as it opens now: at the address in
/// use and with [token].
Future<String> openableStream(
  String url, {
  required ServerAddresses? addresses,
  required String? Function() token,
}) async {
  await addresses?.inUse();
  final now = token();
  final moved = addresses?.moved(url) ?? url;
  if (now == null) return moved;
  return moved.replaceFirstMapped(
    _tokenInUrl,
    (m) => '${m[1]}${Uri.encodeQueryComponent(now)}',
  );
}
