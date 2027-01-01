import 'dart:async';
import 'dart:io';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// One track's bytes, served to the room's guests.
///
/// The host passes the original file through — never a transcode — so
/// every guest hears the same master the host hears, and seeking works
/// because each source answers byte ranges (`Range: bytes=a-b`, mpv's way
/// of seeking in a file over HTTP).
abstract class RoomAudio {
  /// Writes the response to [request]: the whole file, or the range it
  /// asks for (206), with `Accept-Ranges` so mpv knows it may seek.
  Future<void> serve(HttpRequest request);
}

/// A byte range of a file of [total] bytes, from a `Range` header.
typedef ByteRange = ({int start, int end});

/// Parses a single `bytes=` range against a file of [total] bytes. Returns
/// null for no header (the whole file), and throws [RangeError] for a range
/// that cannot be satisfied (answered 416). Multi-range requests are
/// answered with their first range, as plenty of servers do — mpv never
/// sends one.
ByteRange? parseByteRange(String? header, int total) {
  if (header == null) return null;
  final m = RegExp(r'^\s*bytes\s*=\s*(\d*)\s*-\s*(\d*)').firstMatch(header);
  if (m == null) return null;
  final a = m.group(1)!;
  final b = m.group(2)!;
  int start;
  int end;
  if (a.isEmpty) {
    // bytes=-N: the last N bytes.
    if (b.isEmpty) return null;
    final n = int.parse(b);
    if (n == 0) throw RangeError('empty suffix range');
    start = total - n < 0 ? 0 : total - n;
    end = total - 1;
  } else {
    start = int.parse(a);
    end = b.isEmpty ? total - 1 : int.parse(b);
    if (end >= total) end = total - 1;
  }
  if (start >= total || start > end) {
    throw RangeError('range $start-$end outside 0-${total - 1}');
  }
  return (start: start, end: end);
}

/// The MIME type of [extension] (without the dot), for the response
/// header. mpv probes the content anyway; this is for anything else.
String audioContentType(String extension) => switch (extension.toLowerCase()) {
  'mp3' => 'audio/mpeg',
  'flac' => 'audio/flac',
  'm4a' || 'mp4' || 'alac' || 'aac' => 'audio/mp4',
  'ogg' || 'oga' => 'audio/ogg',
  'opus' => 'audio/ogg',
  'wav' => 'audio/wav',
  'aif' || 'aiff' => 'audio/aiff',
  'wma' => 'audio/x-ms-wma',
  _ => 'application/octet-stream',
};

/// Answers [request] for a source of [total] bytes, with the bytes [open]
/// streams from `start` to `end`, exclusive. Shared by the file and SMB
/// sources.
@visibleForTesting
Future<void> serveRanged(
  HttpRequest request, {
  required int total,
  required String contentType,
  required Stream<List<int>> Function(int start, int end) open,
}) async {
  final res = request.response;
  ByteRange? range;
  try {
    range = parseByteRange(
      request.headers.value(HttpHeaders.rangeHeader),
      total,
    );
  } on RangeError {
    res.statusCode = HttpStatus.requestedRangeNotSatisfiable;
    res.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$total');
    await res.close();
    return;
  }
  final start = range?.start ?? 0;
  final end = range?.end ?? total - 1;
  final length = total == 0 ? 0 : end - start + 1;
  res.headers
    ..set(HttpHeaders.acceptRangesHeader, 'bytes')
    ..contentType = ContentType.parse(contentType)
    ..contentLength = length;
  if (range != null) {
    res.statusCode = HttpStatus.partialContent;
    res.headers.set(HttpHeaders.contentRangeHeader, 'bytes $start-$end/$total');
  }
  if (request.method == 'HEAD' || length == 0) {
    await res.close();
    return;
  }
  try {
    // `addStream`, not a loop of `add` and `flush`: it pauses the source
    // while the guest is slow, and cancels it when the guest goes away,
    // which a flush does not notice.
    await res.addStream(open(start, end + 1));
  } on HttpException {
    // The guest went away mid-file — mpv does that on every seek.
  } on SocketException {
    // Same.
  }
  await res.close().catchError((_) {});
}

Future<void> _answerEmpty(HttpResponse res, int status) async {
  res
    ..statusCode = status
    ..contentLength = 0;
  await res.close().catchError((_) {});
}

/// A file on the host's disk: a download, or a local-folder library.
class FileRoomAudio implements RoomAudio {
  FileRoomAudio(this.path);
  final String path;

  @override
  Future<void> serve(HttpRequest request) async {
    final file = File(path);
    final int total;
    try {
      // Opened, not only measured: a file may tell its length and not its bytes.
      final open = await file.open();
      try {
        total = await open.length();
      } finally {
        await open.close();
      }
    } on FileSystemException catch (e) {
      // Without the path, which has the song's name in it.
      final code = e.osError?.errorCode;
      ErrorReporter.reportOnce(
        RoomFileFailure(code),
        null,
        source: 'room',
        key: 'file $code',
      );
      return _answerEmpty(request.response, HttpStatus.notFound);
    }
    await serveRanged(
      request,
      total: total,
      contentType: audioContentType(_extension(path)),
      open: file.openRead,
    );
  }
}

/// A file on an SMB share, read through the share's connection pool.
class SmbRoomAudio implements RoomAudio {
  SmbRoomAudio(this.withPool, this.path);

  /// Lends the pool, open for as long as the read takes.
  final Future<void> Function(Future<void> Function(Smb2Pool pool) read)
  withPool;
  final String path;

  /// Small, so that a seek is heard soon and a guest that goes away leaves
  /// little read for nothing.
  static const _chunkSize = 256 * 1024;

  @override
  Future<void> serve(HttpRequest request) => withPool(
    (pool) async => serveRanged(
      request,
      total: await pool.fileSize(path),
      contentType: audioContentType(_extension(path)),
      open: (start, end) =>
          pool.streamFile(path, start: start, end: end, chunkSize: _chunkSize),
    ),
  );
}

/// A file on the host's Plex or Jellyfin server. The request is relayed
/// with its `Range` and the answer streamed back as it arrives; the
/// server's URL — which carries the host's token — never leaves the host.
class HttpRoomAudio implements RoomAudio {
  /// [client] should be shared ([newClient]) and closed by its owner: one
  /// made here per request is never closed.
  HttpRoomAudio(this.url, {HttpClient? client})
    : _client = client ?? newClient();
  final Uri url;
  final HttpClient _client;

  /// A client fit for relaying: bytes passed through as they come
  /// (no decompression), and a server that does not answer fails the
  /// request instead of holding it.
  static HttpClient newClient() => HttpClient()
    ..autoUncompress = false
    ..connectionTimeout = const Duration(seconds: 10)
    ..idleTimeout = const Duration(seconds: 15);

  static const _passHeaders = [
    HttpHeaders.contentTypeHeader,
    HttpHeaders.contentLengthHeader,
    HttpHeaders.contentRangeHeader,
    HttpHeaders.acceptRangesHeader,
    HttpHeaders.lastModifiedHeader,
    HttpHeaders.etagHeader,
  ];

  @override
  Future<void> serve(HttpRequest request) async {
    final res = request.response;
    // Nothing is written to [res] until the upstream has answered: an
    // upstream that fails gets a status of our own, never half a response.
    final HttpClientResponse answer;
    try {
      final upstream = await _client.openUrl(
        request.method == 'HEAD' ? 'HEAD' : 'GET',
        url,
      );
      final range = request.headers.value(HttpHeaders.rangeHeader);
      if (range != null) upstream.headers.set(HttpHeaders.rangeHeader, range);
      answer = await upstream.close();
    } on Exception catch (e) {
      // Connection refused, timed out, closed: the server is not there.
      _reportRelay('failed (${e.runtimeType})');
      return _answerEmpty(res, HttpStatus.badGateway);
    }

    final status = answer.statusCode;
    if (status >= 400) {
      // The error's own body is not relayed, nor its Content-Length: with
      // nothing written after it the close would throw, and the guest get a
      // broken response.
      await answer.drain<void>().catchError((_) {});
      if (status == HttpStatus.requestedRangeNotSatisfiable) {
        final range = answer.headers.value(HttpHeaders.contentRangeHeader);
        if (range != null) {
          res.headers.set(HttpHeaders.contentRangeHeader, range);
        }
        return _answerEmpty(res, status);
      }
      _reportRelay('answered $status');
      return _answerEmpty(res, HttpStatus.badGateway);
    }

    res.statusCode = status;
    for (final h in _passHeaders) {
      final v = answer.headers.value(h);
      if (v != null) res.headers.set(h, v);
    }
    try {
      await res.addStream(answer);
    } on HttpException {
      // The guest went away (a seek); the upstream read stops with it.
    } on SocketException {
      // Same.
    }
    // An upstream that ends short of its Content-Length makes this close
    // fail; the guest's player sees a cut connection and asks again.
    await res.close().catchError((_) {});
  }

  /// Once per kind of failure. The URL is never part of the report: it
  /// carries the host's server token.
  static void _reportRelay(String what) => ErrorReporter.reportOnce(
    RoomRelayFailure('the server relayed to the room $what'),
    null,
    source: 'room',
    key: 'relay $what',
  );
}

/// A file of the host the room could not be given.
class RoomFileFailure implements Exception {
  const RoomFileFailure(this.code);

  /// The system's error.
  final int? code;

  @override
  String toString() => 'RoomFileFailure: a file does not open (error $code)';
}

/// A Plex or Jellyfin answer the room's audio proxy could not relay.
class RoomRelayFailure implements Exception {
  const RoomRelayFailure(this.message);
  final String message;

  @override
  String toString() => 'RoomRelayFailure: $message';
}

String _extension(String path) {
  final slash = path.lastIndexOf(RegExp(r'[/\\]'));
  final dot = path.lastIndexOf('.');
  return dot > slash && dot >= 0 ? path.substring(dot + 1) : '';
}
