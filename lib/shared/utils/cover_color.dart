import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flumael/shared/utils/engine_pictures.dart';
import 'package:flumael/shared/utils/kmeans_palette.dart';
import 'package:image/image.dart' as img;

/// The side a cover is decoded at to read its colour: the engine scales
/// while decoding, so the work is the same whatever the cover's size.
const int _sampleSide = 48;

/// The colour the picture in [bytes] is remembered by ([signatureColor]).
/// Throws for bytes that cannot be decoded.
Future<ui.Color?> coverColorOf(Uint8List bytes) async {
  if (!engineDecodes) return _colorOf(await _sampleInDart(bytes));
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: _sampleSide,
    targetHeight: _sampleSide,
  );
  final frame = await codec.getNextFrame();
  codec.dispose();
  final data = await frame.image.toByteData();
  frame.image.dispose();
  return data == null ? null : _colorOf(data.buffer.asUint8List());
}

ui.Color? _colorOf(Uint8List rgba) {
  final color = signatureColor(kMeansPalette(rgba));
  return color == null ? null : ui.Color(color.argb);
}

/// The same small picture without the engine ([engineDecodes]). Its own
/// function, so that the closure takes only [bytes] along.
Future<Uint8List> _sampleInDart(Uint8List bytes) => Isolate.run(() {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Not a picture');
  return img
      .copyResize(
        decoded,
        width: _sampleSide,
        height: _sampleSide,
        interpolation: img.Interpolation.average,
      )
      .convert(format: img.Format.uint8, numChannels: 4, alpha: 255)
      .getBytes(order: img.ChannelOrder.rgba);
});
