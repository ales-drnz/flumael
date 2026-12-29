@Tags(['showcase'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'showcase_player.dart';

/// Home (imgs/figures/home.webp): an album is picked from the covers and
/// played, and the player takes its cover's colour.
void main() {
  setUpAll(loadShowcaseFonts);

  testWidgets('home scene', (tester) async {
    final scene = Scene(
      tester,
      outDir: showcaseOut,
      start: const Offset(700, 560),
    );
    await pumpShowcaseApp(
      tester,
      ShowcasePlayer(tracksOf(albums[3]), index: 2),
      scene: scene,
    );
    await scene.showPointer();
    scene.record();
    await scene.wait(900);
    await scene.scroll(const Offset(0, 260));
    await scene.wait(400);
    await scene.moveOnto(
      find.text(albums[1].name).last,
      nudge: const Offset(20, -90),
    );
    await scene.wait(250);
    await scene.click();
    await scene.settleImages();
    await scene.wait(1000);
    await scene.moveOnto(find.text('Play'));
    await scene.click();
    await scene.settleImages();
    await scene.wait(1500);
    await scene.moveOnto(
      find.text(tracksOf(albums[1])[3].name).first,
      nudge: const Offset(60, 0),
    );
    await scene.click();
    await scene.settleImages();
    await scene.wait(1700);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
