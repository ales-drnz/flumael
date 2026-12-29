// The real app with a library made for it: a few minutes of a quiet tone. For
// the checks of the home screen's widget, in tool/home_widget_test.
//
//   flutter build apk --debug -t integration_test/home_widget_app.dart
//
// Each song has a cover, which the widget has to show: the system lets the
// engine draw nothing for an app out of sight.
//
// The first launch adds the library, plays its first song and leaves it paused
// at 0:42. A later one, with a window or without, is the app as it is.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/main.dart' as app;
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final documents = await getApplicationDocumentsDirectory();
  final music = Directory(p.join(documents.path, 'Music'));
  final first = !music.existsSync();
  // Where it has got to: an iPhone's console does not always have what is
  // printed.
  void at(String step) => File(
    p.join(documents.path, 'home_widget.txt'),
  ).writeAsStringSync('${DateTime.now()} $step\n', mode: FileMode.append);
  at('started');
  if (first) {
    music.createSync(recursive: true);
    // Each in its folder, with a cover of its own.
    for (final (name, color) in [
      ('Aurora', img.ColorRgb8(200, 60, 40)),
      ('Brezza', img.ColorRgb8(30, 120, 200)),
      ('Corallo', img.ColorRgb8(40, 150, 80)),
    ]) {
      final folder = Directory(p.join(music.path, name))..createSync();
      File(p.join(folder.path, '$name.wav')).writeAsBytesSync(_tone(180));
      File(p.join(folder.path, 'cover.png')).writeAsBytesSync(
        img.encodePng(img.Image(width: 900, height: 900)..clear(color)),
      );
    }
  }
  app.main();
  if (!first) return;

  ProviderContainer? found;
  void look(Element element) {
    if (element.widget is UncontrolledProviderScope ||
        element.widget is ProviderScope) {
      found ??= ProviderScope.containerOf(element.firstChild, listen: false);
    }
    element.visitChildren(look);
  }

  while (found == null) {
    await _wait(500);
    WidgetsBinding.instance.rootElement?.visitChildren(look);
  }
  final container = found!;
  at('app found');
  await container.read(musicServiceControllerProvider.future);
  await container
      .read(musicServiceControllerProvider.notifier)
      .login(
        name: 'Prova',
        url: music.path,
        username: '',
        password: '',
        type: 'local',
      );
  at('library added');
  var songs = const <dynamic>[];
  while (songs.length < 3) {
    await _wait(1000);
    songs = await container
        .read(ownMusicServiceProvider)
        .getSongs(limit: 10, sortBy: SortField.name);
  }
  at('songs read');
  final player = container.read(playerControllerProvider.notifier);
  await player.playAlbum(songs.cast());
  at('playing');
  await _wait(3000);
  player.seek(const Duration(seconds: 42));
  await _wait(1500);
  player.pause();
  await _wait(3000);
  at('HOME_WIDGET_READY');
  // ignore: avoid_print
  print('HOME_WIDGET_READY');
}

extension on Element {
  Element get firstChild {
    late Element child;
    visitChildren((c) => child = c);
    return child;
  }
}

Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

/// A quiet A, mono, 16 bits at 8 kHz.
Uint8List _tone(int seconds) {
  const rate = 8000;
  final length = rate * seconds * 2;
  final bytes = ByteData(44 + length);
  void text(int at, String s) {
    for (var i = 0; i < 4; i++) {
      bytes.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  bytes.setUint32(4, 36 + length, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 1, Endian.little);
  bytes.setUint32(24, rate, Endian.little);
  bytes.setUint32(28, rate * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  text(36, 'data');
  bytes.setUint32(40, length, Endian.little);
  for (var i = 0; i < rate * seconds; i++) {
    bytes.setInt16(
      44 + i * 2,
      (1500 * math.sin(2 * math.pi * 440 * i / rate)).round(),
      Endian.little,
    );
  }
  return bytes.buffer.asUint8List();
}
