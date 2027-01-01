import 'dart:io';

import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_test/flutter_test.dart';

/// The room's audio proxy on localhost: a fake Plex upstream, a proxy that
/// serves through [HttpRoomAudio] / [FileRoomAudio], and a guest.
///
/// An upstream error is answered without its Content-Length: with no body
/// after it, the guest would get a broken response.
void main() {
  late HttpServer upstream;
  late HttpServer proxy;
  late HttpClient guest;
  late HttpClient relay;
  late RoomAudio Function() source;
  final proxyErrors = <Object>[];

  /// What the fake Plex answers.
  late Future<void> Function(HttpRequest) answer;

  setUp(() async {
    ErrorReporter.resetForTest();
    proxyErrors.clear();
    upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    upstream.listen((r) => answer(r));
    relay = HttpRoomAudio.newClient();
    final port = upstream.port;
    source = () => HttpRoomAudio(
      Uri.parse('http://127.0.0.1:$port/file.flac?X-Plex-Token=t0'),
      client: relay,
    );
    proxy = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    proxy.listen((r) async {
      try {
        await source().serve(r);
      } catch (e) {
        proxyErrors.add(e);
        // As `RoomServer` does with what a source throws.
        try {
          r.response.statusCode = HttpStatus.internalServerError;
          await r.response.close();
        } catch (_) {
          // Headers already sent.
        }
      }
    });
    guest = HttpClient();
  });

  tearDown(() async {
    guest.close(force: true);
    relay.close(force: true);
    await proxy.close(force: true);
    await upstream.close(force: true);
  });

  Future<(int, Map<String, String?>, List<int>)> get({String? range}) async {
    final req = await guest.getUrl(
      Uri.parse('http://127.0.0.1:${proxy.port}/stream'),
    );
    if (range != null) req.headers.set(HttpHeaders.rangeHeader, range);
    final res = await req.close();
    final body = await res.fold<List<int>>([], (a, b) => a..addAll(b));
    return (
      res.statusCode,
      {
        'range': res.headers.value(HttpHeaders.contentRangeHeader),
        'length': res.headers.value(HttpHeaders.contentLengthHeader),
      },
      body,
    );
  }

  test('an upstream error is a 502 with no body, not a broken '
      'response', () async {
    answer = (r) async {
      const page =
          '<html><head><title>Service Unavailable</title></head>'
          '<body><h1>503 Service Unavailable</h1></body></html>';
      r.response
        ..statusCode = 503
        ..contentLength = page.length
        ..write(page);
      await r.response.close();
    };
    final (status, headers, body) = await get();
    expect(status, HttpStatus.badGateway);
    expect(headers['length'], '0');
    expect(body, isEmpty);
    expect(proxyErrors, isEmpty);
    // Reported once, without the URL (it carries the server's token).
    final record = ErrorReporter.recent.single;
    expect(record.message, contains('answered 503'));
    expect(record.message, isNot(contains('X-Plex-Token')));
    await get();
    expect(ErrorReporter.recent, hasLength(1));
  });

  test('a range past the end is a 416 with the size', () async {
    answer = (r) async {
      r.response
        ..statusCode = 416
        ..headers.set(HttpHeaders.contentRangeHeader, 'bytes */1000')
        ..write('<html>416</html>');
      await r.response.close();
    };
    final (status, headers, body) = await get(range: 'bytes=5000-');
    expect(status, HttpStatus.requestedRangeNotSatisfiable);
    expect(headers['range'], 'bytes */1000');
    expect(body, isEmpty);
    expect(proxyErrors, isEmpty);
    expect(ErrorReporter.recent, isEmpty);
  });

  test('an upstream that is not there is a 502', () async {
    await upstream.close(force: true);
    final (status, _, body) = await get();
    expect(status, HttpStatus.badGateway);
    expect(body, isEmpty);
    expect(proxyErrors, isEmpty);
  });

  test('a range the upstream answers is relayed as it came', () async {
    final data = List<int>.generate(1000, (i) => i % 251);
    answer = (r) async {
      expect(r.headers.value(HttpHeaders.rangeHeader), 'bytes=10-19');
      r.response
        ..statusCode = 206
        ..headers.set(HttpHeaders.contentRangeHeader, 'bytes 10-19/1000')
        ..contentLength = 10
        ..add(data.sublist(10, 20));
      await r.response.close();
    };
    final (status, headers, body) = await get(range: 'bytes=10-19');
    expect(status, HttpStatus.partialContent);
    expect(headers['range'], 'bytes 10-19/1000');
    expect(body, data.sublist(10, 20));
  });

  test('a file that does not open is a 404, and its name is not '
      'logged', () async {
    source = () => FileRoomAudio('/nowhere/Secret title.flac');
    final (status, _, body) = await get();
    expect(status, HttpStatus.notFound);
    expect(body, isEmpty);
    expect(proxyErrors, isEmpty);
    final record = ErrorReporter.recent.single;
    expect(record.message, contains('RoomFileFailure'));
    expect(record.message, isNot(contains('Secret')));
  });

  test('a file range past the end is a 416 with the size', () async {
    final dir = await Directory.systemTemp.createTemp('room_relay');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/a.flac')
      ..writeAsBytesSync(List<int>.filled(100, 1));
    source = () => FileRoomAudio(file.path);
    final (status, headers, body) = await get(range: 'bytes=100-');
    expect(status, HttpStatus.requestedRangeNotSatisfiable);
    expect(headers['range'], 'bytes */100');
    expect(body, isEmpty);
  });

  test('a file is served whole, in ranges and by its last bytes', () async {
    final dir = await Directory.systemTemp.createTemp('room_relay');
    addTearDown(() => dir.delete(recursive: true));
    final data = List<int>.generate(300 * 1024, (i) => i % 251);
    final file = File('${dir.path}/a.flac')..writeAsBytesSync(data);
    source = () => FileRoomAudio(file.path);
    final (whole, _, all) = await get();
    expect(whole, HttpStatus.ok);
    expect(all, data);
    final (partial, headers, some) = await get(range: 'bytes=1000-99999');
    expect(partial, HttpStatus.partialContent);
    expect(headers['range'], 'bytes 1000-99999/${data.length}');
    expect(some, data.sublist(1000, 100000));
    final (_, tail, last) = await get(range: 'bytes=-10');
    expect(tail['length'], '10');
    expect(last, data.sublist(data.length - 10));
    expect(proxyErrors, isEmpty);
  });

  group('a source that streams', () {
    const chunk = 64 * 1024;
    const total = 4000 * chunk;
    late int sent;
    late bool cancelled;

    /// [total] bytes, as fast as they are taken; [failAt] breaks it there.
    Stream<List<int>> bytes(int start, int end, {int? failAt}) async* {
      try {
        for (var at = start; at < end; at += chunk) {
          if (failAt != null && at >= failAt) throw const _Broken();
          sent += chunk;
          yield List<int>.filled(at + chunk > end ? end - at : chunk, 7);
        }
      } finally {
        cancelled = true;
      }
    }

    setUp(() {
      sent = 0;
      cancelled = false;
      source = () => _Streamed(total, bytes);
    });

    /// Opens the stream by hand and stops reading it.
    Future<Socket> stalled() async {
      final socket = await Socket.connect('127.0.0.1', proxy.port);
      socket.write('GET /stream HTTP/1.1\r\nhost: x\r\n\r\n');
      final sub = socket.listen((_) {}, onError: (_) {});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      sub.pause();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return socket;
    }

    test('waits for a slow guest', () async {
      final socket = await stalled();
      final before = sent;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(sent, before);
      expect(sent, lessThan(total));
      expect(cancelled, isFalse);
      socket.destroy();
    });

    test('is dropped when the guest goes away', () async {
      final socket = await stalled();
      socket.destroy();
      for (var i = 0; i < 100 && !cancelled; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(cancelled, isTrue);
      expect(sent, lessThan(total));
      expect(proxyErrors, isEmpty);
    });

    test('that breaks cuts the guest off and is an error', () async {
      proxyErrors.clear();
      source = () => _Streamed(
        total,
        (start, end) => bytes(start, end, failAt: 4 * chunk),
      );
      await expectLater(get(), throwsA(isA<HttpException>()));
      expect(proxyErrors.single, isA<_Broken>());
    });
  });
}

class _Broken implements Exception {
  const _Broken();
}

class _Streamed implements RoomAudio {
  _Streamed(this.total, this.open);
  final int total;
  final Stream<List<int>> Function(int start, int end) open;

  @override
  Future<void> serve(HttpRequest request) =>
      serveRanged(request, total: total, contentType: 'audio/flac', open: open);
}
