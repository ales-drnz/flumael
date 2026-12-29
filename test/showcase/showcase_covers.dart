import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flumael/shared/widgets/flumael/look_cards.dart';
import 'package:material_ui/material_ui.dart';

/// The invented covers and people of the showcase: large shapes that turn into
/// one another, in tones of a colour. They were made for Flumael by a generator
/// kept outside this repository, out of random numbers of its own, and are
/// files here (`covers/`): nothing in the code makes them again. The first
/// twenty are the larger ones. Read them inside `tester.runAsync`.
Future<Uint8List> coverOf(int i) =>
    _read('album_${(i % _covers).toString().padLeft(2, '0')}', i);

/// Someone without a face, in the same shapes.
Future<Uint8List> portraitOf(int i) =>
    _read('person_${(i % _people).toString().padLeft(3, '0')}', i);

const _covers = 86;
const _people = 102;

Future<Uint8List> _read(String name, int i) async {
  final file = File('test/showcase/covers/$name.webp');
  return file.existsSync() ? file.readAsBytes() : _example(i);
}

/// The settings' own example, for a device that runs a test without the files
/// of the project beside it.
Future<Uint8List> _example(int i) async {
  const size = 512.0;
  final recorder = ui.PictureRecorder();
  paintExampleCover(
    Canvas(recorder),
    Offset.zero & const Size.square(size),
    0,
    HSLColor.fromAHSL(1, i * 137.5 % 360, 0.5, 0.55).toColor(),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.round(), size.round());
  picture.dispose();
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}
