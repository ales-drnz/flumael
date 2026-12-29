@Tags(['showcase'])
library;

import 'dart:io';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'showcase_player.dart';
import 'store_devices.dart';
import 'store_gestures.dart';

/// The stores' screenshots: six screens, of which each device has some, one
/// picture a test. `tool/store/render.sh` runs them in both languages and
/// frames the phones'.
void main() {
  setUpAll(loadShowcaseFonts);

  List<MediaEntity> queue(int first) => [
    for (final a in [first, 6, 2, 9, 7, 12, 4, 5]) tracksOf(albums[a]).first,
  ];

  for (final device in storeDevices) {
    void shot(
      int number, {
      int album = 1,
      int at = 46,
      String? location,
      bool hosting = false,
      Future<void> Function(Scene scene)? act,
    }) {
      if (!device.shots.contains(number)) return;
      final name = '${device.name}_${device.shots.indexOf(number) + 1}';
      testWidgets(name, (tester) async {
        final scene = Scene(
          tester,
          outDir: showcaseOut,
          scale: device.scale,
          fps: 20,
          touch: device.touch,
        );
        await pumpShowcaseApp(
          tester,
          ShowcasePlayer(queue(album), at: Duration(seconds: at)),
          scene: scene,
          size: device.size,
          bars: device.bars,
          hosting: hosting && device.columns,
          location: location,
        );
        if (act != null) await act(scene);
        await scene.settleImages();
        await scene.wait(1200);
        if (showcaseOut == null) return;
        await scene.still(name);
        // The ink the app asks of the status bar, which is drawn over it later.
        if (device.touch) {
          final style = SystemChrome.latestStyle;
          final light = device.platform == TargetPlatform.iOS
              ? style?.statusBarBrightness == Brightness.dark
              : style?.statusBarIconBrightness == Brightness.light;
          File(
            '$showcaseOut/$name.ink',
          ).writeAsStringSync(light ? 'white' : 'black');
        }
      }, variant: TargetPlatformVariant.only(device.platform));
    }

    shot(1);
    shot(2, album: 6, act: (scene) => openPlayer(scene, device));
    shot(
      3,
      album: 6,
      // In the middle of a line once the lyrics are open.
      at: device.columns ? 45 : 44,
      act: (scene) async {
        await openPlayer(scene, device);
        await openLyrics(scene, device);
      },
    );
    shot(4, album: 9, location: '/library?tab=albums');
    shot(5, album: 3, location: '/friends', hosting: true);
    shot(6, album: 12, location: '/library/albums/detail/album4');
  }
}
