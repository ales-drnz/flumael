import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

/// The WebSockets of rooms and friends. `dart:io` bounds each frame, not the
/// message its fragments add up to, so a stranger could fill the memory with
/// one message that never ends. No Flumael sends fragments: a socket that
/// does is closed at the first one.
///
/// No compression: a small frame would inflate into memory on this isolate.

/// Upgrades [req], which must be an upgrade request.
Future<WebSocket> acceptWebSocket(
  HttpRequest req, {
  required int maxFrameLength,
}) async {
  final res = req.response;
  final key = req.headers.value('Sec-WebSocket-Key')!;
  res
    ..statusCode = HttpStatus.switchingProtocols
    ..headers.set(HttpHeaders.connectionHeader, 'Upgrade')
    ..headers.set(HttpHeaders.upgradeHeader, 'websocket')
    ..headers.set('Sec-WebSocket-Accept', _acceptOf(key))
    ..headers.contentLength = 0;
  return _whole(await res.detachSocket(), maxFrameLength, serverSide: true);
}

/// Connects to the `http` [url] within [timeout], leaking nothing: a socket that opens
/// after it is closed, since friends are tried again and again. Redirects are
/// not followed.
Future<WebSocket> connectWebSocket(
  Uri url, {
  required Duration timeout,
  required int maxFrameLength,
}) async {
  final http = HttpClient();
  final pending = _connect(http, url, maxFrameLength);
  try {
    return await pending.timeout(timeout);
  } on TimeoutException {
    unawaited(
      pending.then<void>(
        (late) => late.close().catchError((_) {}),
        onError: (Object _) {},
      ),
    );
    rethrow;
  } finally {
    // The socket is out of its hands by now.
    http.close(force: true);
  }
}

Future<WebSocket> _connect(HttpClient http, Uri url, int maxFrame) async {
  final random = math.Random.secure();
  final key = base64Encode([for (var i = 0; i < 16; i++) random.nextInt(256)]);
  final req = await http.getUrl(url);
  req
    ..followRedirects = false
    ..headers.set(HttpHeaders.connectionHeader, 'Upgrade')
    ..headers.set(HttpHeaders.upgradeHeader, 'websocket')
    ..headers.set('Sec-WebSocket-Key', key)
    ..headers.set('Sec-WebSocket-Version', '13');
  final res = await req.close();
  if (res.statusCode != HttpStatus.switchingProtocols ||
      res.headers.value('Sec-WebSocket-Accept') != _acceptOf(key)) {
    throw const WebSocketException('not upgraded');
  }
  return _whole(await res.detachSocket(), maxFrame, serverSide: false);
}

/// RFC 6455's answer to a client's key.
String _acceptOf(String key) => base64Encode(
  crypto.sha1
      .convert(ascii.encode('${key}258EAFA5-E914-47DA-95CA-C5AB0DC85B11'))
      .bytes,
);

WebSocket _whole(Socket socket, int maxFrame, {required bool serverSide}) =>
    WebSocket.fromUpgradedSocket(
      _WholeMessages(socket),
      serverSide: serverSide,
      compression: CompressionOptions.compressionOff,
      maxPayloadLength: maxFrame,
    );

/// Reads the headers of the frames going by.
class _FrameHeaders {
  final List<int> _head = [];

  /// What is left of the frame being read.
  int _left = 0;

  /// False once a frame is a fragment, or says a length that is none.
  bool allWhole(Uint8List data) {
    var i = 0;
    while (i < data.length) {
      if (_left > 0) {
        final n = math.min(_left, data.length - i);
        _left -= n;
        i += n;
        continue;
      }
      _head.add(data[i++]);
      // The last frame of its message, and not the rest of another.
      if (_head[0] & 0x80 == 0 || _head[0] & 0x0F == 0) return false;
      if (_head.length < 2) continue;
      final short = _head[1] & 0x7F;
      final long = switch (short) {
        126 => 2,
        127 => 8,
        _ => 0,
      };
      final mask = _head[1] & 0x80 == 0 ? 0 : 4;
      if (_head.length < 2 + long + mask) continue;
      _left = long == 0
          ? short
          : _head.sublist(2, 2 + long).fold(0, (n, b) => n << 8 | b);
      if (_left < 0) return false;
      _head.clear();
    }
    return true;
  }
}

/// [_socket], closed when the other side sends a message in fragments.
class _WholeMessages extends StreamView<Uint8List> implements Socket {
  _WholeMessages(this._socket) : super(_checked(_socket));

  final Socket _socket;

  static Stream<Uint8List> _checked(Socket socket) {
    final frames = _FrameHeaders();
    return socket.transform(
      StreamTransformer.fromHandlers(
        handleData: (data, out) {
          if (frames.allWhole(data)) return out.add(data);
          out.close();
          socket.destroy();
        },
      ),
    );
  }

  @override
  Encoding get encoding => _socket.encoding;
  @override
  set encoding(Encoding value) => _socket.encoding = value;
  @override
  void add(List<int> data) => _socket.add(data);
  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _socket.addError(error, stackTrace);
  @override
  Future<void> addStream(Stream<List<int>> stream) => _socket.addStream(stream);
  @override
  void write(Object? object) => _socket.write(object);
  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      _socket.writeAll(objects, separator);
  @override
  void writeCharCode(int charCode) => _socket.writeCharCode(charCode);
  @override
  void writeln([Object? object = '']) => _socket.writeln(object);
  @override
  Future<void> flush() => _socket.flush();
  @override
  Future<void> close() => _socket.close();
  @override
  Future<void> get done => _socket.done;
  @override
  void destroy() => _socket.destroy();
  @override
  bool setOption(SocketOption option, bool enabled) =>
      _socket.setOption(option, enabled);
  @override
  Uint8List getRawOption(RawSocketOption option) =>
      _socket.getRawOption(option);
  @override
  void setRawOption(RawSocketOption option) => _socket.setRawOption(option);
  @override
  int get port => _socket.port;
  @override
  int get remotePort => _socket.remotePort;
  @override
  InternetAddress get address => _socket.address;
  @override
  InternetAddress get remoteAddress => _socket.remoteAddress;
}
