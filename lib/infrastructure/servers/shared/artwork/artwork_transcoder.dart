import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flumael/shared/utils/engine_pictures.dart';
import 'package:image/image.dart' as img;

/// Edge, in pixels, of every cached artwork file.
const artworkCacheSize = 512;

/// JPEG quality of every cached artwork file.
const artworkJpegQuality = 85;

/// The most, in pixels, of a cover fetched to be drawn large: a third over a
/// phone's width, and what a 3000 px original halves to while it is decoded.
/// Twice as much would weigh almost twice for a difference hard to see.
const largeArtworkSize = 1500;

/// JPEG quality of a [largeArtworkSize] cover.
const largeArtworkQuality = 90;

/// Turns artwork of any size and format into the cache format: shortest side
/// [artworkCacheSize] (never upscaled), JPEG at [artworkJpegQuality].
///
/// Used for sources that hand back raw embedded tags or folder images — SMB
/// and Local — where a cover can be a 3000² JPEG or a multi-MB PNG.
///
/// **Decoding goes through the engine, not `package:image`.** The engine's
/// codecs are Skia's native ones (libjpeg-turbo, libpng, libwebp) on every
/// platform, and `instantiateCodec` with a target size lets libjpeg-turbo
/// scale *during* the decode, in the DCT domain, instead of materialising
/// the full-resolution bitmap first. Measured on one machine, release
/// build: a 3000² JPEG takes 20 ms instead of the 719 ms of `package:image`,
/// a 1500² PNG 36 ms instead of 315 ms. `package:image` decodes in pure
/// Dart, and a screen of cache misses decodes six covers in parallel.
///
/// Only the final JPEG encode of the small bitmap stays in Dart — the engine
/// exposes no JPEG encoder — and it runs on a dedicated isolate.
///
/// Must be called from the root isolate: `dart:ui` codecs are not available
/// in background isolates. The decode itself runs on the engine's worker
/// threads, so it does not block the UI thread either. Where the engine cannot
/// be asked ([engineDecodes]), Dart does it, off the UI thread too.
Future<Uint8List?> transcodeArtwork(Uint8List bytes) async {
  if (!engineDecodes) return _transcodeInDartOffThread(bytes);
  final ByteData? rgba;
  final int width;
  final int height;

  ui.ImmutableBuffer? buffer;
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  ui.Image? image;
  try {
    buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final shortest = math.min(descriptor.width, descriptor.height);
    final scale = shortest > artworkCacheSize
        ? artworkCacheSize / shortest
        : 1.0;
    codec = await descriptor.instantiateCodec(
      targetWidth: (descriptor.width * scale).round(),
      targetHeight: (descriptor.height * scale).round(),
    );
    image = (await codec.getNextFrame()).image;
    width = image.width;
    height = image.height;
    rgba = await image.toByteData();
  } catch (_) {
    // A format the engine has no codec for (TIFF, TGA, …): rare in cover
    // art, but `package:image` reads more formats, so let it try.
    return _transcodeInDartOffThread(bytes);
  } finally {
    image?.dispose();
    codec?.dispose();
    descriptor?.dispose();
    buffer?.dispose();
  }
  if (rgba == null) return null;

  final pixels = rgba.buffer.asUint8List(
    rgba.offsetInBytes,
    rgba.lengthInBytes,
  );
  return encodeRgbaAsJpegOffThread(pixels, width, height);
}

/// A square thumbnail of [bytes]: centre-cropped, side [size] (or the
/// source's shortest side when that is smaller — never upscaled), JPEG at
/// [artworkJpegQuality]. Null when the bytes are not a picture.
///
/// For what friends exchange (their avatars, the covers of what they play).
/// Decoded by the engine at the target size, like [transcodeArtwork]; the
/// crop copies rows of the small bitmap and the encode runs on the shared
/// encoder isolate, so the UI isolate never decodes or encodes.
Future<Uint8List?> transcodeSquareThumbnail(
  Uint8List bytes, {
  int size = 256,
}) async {
  if (!engineDecodes) return _squareOffThread(bytes, size);
  ByteData? rgba;
  int width;
  int height;
  ui.ImmutableBuffer? buffer;
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  ui.Image? image;
  try {
    buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final shortest = math.min(descriptor.width, descriptor.height);
    if (shortest <= 0) return null;
    final scale = shortest > size ? size / shortest : 1.0;
    codec = await descriptor.instantiateCodec(
      targetWidth: math.max(1, (descriptor.width * scale).round()),
      targetHeight: math.max(1, (descriptor.height * scale).round()),
    );
    image = (await codec.getNextFrame()).image;
    width = image.width;
    height = image.height;
    rgba = await image.toByteData();
  } catch (_) {
    // Not a format the engine reads: `package:image` reads more.
    return _squareOffThread(bytes, size);
  } finally {
    image?.dispose();
    codec?.dispose();
    descriptor?.dispose();
    buffer?.dispose();
  }
  if (rgba == null) return null;
  final side = math.min(width, height);
  final left = (width - side) ~/ 2;
  final top = (height - side) ~/ 2;
  final src = rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes);
  final square = Uint8List(side * side * 4);
  for (var y = 0; y < side; y++) {
    final from = ((top + y) * width + left) * 4;
    square.setRange(y * side * 4, (y + 1) * side * 4, src, from);
  }
  return encodeRgbaAsJpegOffThread(square, side, side);
}

Future<Uint8List?> _squareOffThread(Uint8List bytes, int size) =>
    Isolate.run(() => _squareInDart(bytes, size));

Uint8List? _squareInDart(Uint8List bytes, int size) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    return null; // Not a picture any decoder knows: no thumbnail.
  }
  if (decoded == null) return null;
  final side = math.min(size, math.min(decoded.width, decoded.height));
  final square = img.copyResizeCropSquare(decoded, size: side);
  return Uint8List.fromList(img.encodeJpg(square, quality: artworkJpegQuality));
}

/// Encodes [rgba] as a cache JPEG on the shared encoder isolate.
///
/// Public because `CompositeArtworkBlender` needs the same hop.
Future<Uint8List> encodeRgbaAsJpegOffThread(
  Uint8List rgba,
  int width,
  int height,
) => _JpegEncoder.next().encode(rgba, width, height);

/// Two long-lived isolates that do every artwork JPEG encode, in turn.
///
/// `compute` / `Isolate.run` spawn a fresh isolate per call, and the spawn
/// plus the message copy land on the UI isolate: measured at up to ~7 ms of
/// UI-thread stall for a burst of six covers — the fetch pipeline runs six
/// at a time. Here the isolate is spawned once, and the pixels cross as
/// [TransferableTypedData], which moves the buffer instead of copying it.
/// Two rather than one: a single worker queues the burst and roughly
/// doubles the time a screen of covers takes to fill in.
class _JpegEncoder {
  _JpegEncoder._();
  static final _workers = [_JpegEncoder._(), _JpegEncoder._()];
  static var _turn = 0;
  static _JpegEncoder next() => _workers[_turn++ % _workers.length];

  Future<SendPort>? _port;
  final _pending = <int, Completer<Uint8List>>{};
  var _nextId = 0;

  Future<SendPort> _start() async {
    final replies = RawReceivePort();
    final ready = Completer<SendPort>();
    replies.handler = (Object? message) {
      // Sent by `onExit`: nobody answers any more, and the next cover starts
      // another.
      if (message == null) {
        replies.close();
        _port = null;
        final ended = StateError('The cover encoder ended');
        if (!ready.isCompleted) ready.completeError(ended);
        for (final waiting in [..._pending.values]) {
          waiting.completeError(ended);
        }
        _pending.clear();
        return;
      }
      if (message is SendPort) {
        ready.complete(message);
        return;
      }
      final (int id, Object result) = message as (int, Object);
      final completer = _pending.remove(id);
      if (completer == null) return;
      if (result is TransferableTypedData) {
        completer.complete(result.materialize().asUint8List());
      } else {
        completer.completeError(result);
      }
    };
    try {
      await Isolate.spawn(
        _encoderMain,
        replies.sendPort,
        onExit: replies.sendPort,
        debugName: 'artwork-jpeg-encoder',
      );
    } catch (_) {
      // Whoever waits hears of it; the next cover tries again.
      replies.close();
      _port = null;
      rethrow;
    }
    return ready.future;
  }

  Future<Uint8List> encode(Uint8List rgba, int width, int height) async {
    final port = await (_port ??= _start());
    final id = _nextId++;
    final completer = _pending[id] = Completer<Uint8List>();
    port.send((id, TransferableTypedData.fromList([rgba]), width, height));
    return completer.future;
  }

  static void _encoderMain(SendPort replies) {
    final requests = RawReceivePort();
    replies.send(requests.sendPort);
    requests.handler = (Object? message) {
      final (int id, TransferableTypedData data, int width, int height) =
          message! as (int, TransferableTypedData, int, int);
      Object result;
      try {
        final jpeg = encodeRgbaAsJpeg(
          rgba: data.materialize().asUint8List(),
          width: width,
          height: height,
        );
        result = TransferableTypedData.fromList([jpeg]);
      } catch (e) {
        result = '$e';
      }
      replies.send((id, result));
    };
  }
}

// Its own function so the closure captures only [bytes]: written inline in
// `transcodeArtwork`, it would share that function's context.
Future<Uint8List?> _transcodeInDartOffThread(Uint8List bytes) =>
    Isolate.run(() => _transcodeInDart(bytes));

/// Encodes a raw RGBA bitmap as a cache JPEG. Pure Dart; call it off the UI
/// isolate. Throws on a malformed bitmap — the callers' own error handling
/// covers it, and this runs on a background isolate, where the app's
/// `ErrorReporter` is not installed.
Uint8List encodeRgbaAsJpeg({
  required Uint8List rgba,
  required int width,
  required int height,
}) {
  final image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: artworkJpegQuality));
}

/// The fallback for formats the engine cannot decode.
Uint8List? _transcodeInDart(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final shortest = math.min(decoded.width, decoded.height);
  final resized = shortest > artworkCacheSize
      ? img.copyResize(
          decoded,
          width: decoded.width <= decoded.height ? artworkCacheSize : null,
          height: decoded.height < decoded.width ? artworkCacheSize : null,
          interpolation: img.Interpolation.average,
        )
      : decoded;
  return Uint8List.fromList(
    img.encodeJpg(resized, quality: artworkJpegQuality),
  );
}
