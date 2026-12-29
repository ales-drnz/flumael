@Tags(['showcase'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'showcase_player.dart';

/// The library (imgs/figures/library.webp): the albums, a search from
/// the side bar, and the artist it finds.
void main() {
  setUpAll(loadShowcaseFonts);

  testWidgets('library scene', (tester) async {
    final scene = Scene(
      tester,
      outDir: showcaseOut,
      start: const Offset(760, 480),
    );
    await pumpShowcaseApp(
      tester,
      ShowcasePlayer(tracksOf(albums[2])),
      scene: scene,
      location: '/library?tab=albums',
    );
    await scene.showPointer();
    scene.record();
    await scene.wait(700);
    await scene.scroll(const Offset(0, 420), steps: 8, ms: 900);
    await scene.settleImages();
    await scene.wait(500);
    await scene.moveOnto(find.text('Search').first);
    await scene.click();
    await scene.settleImages();
    await scene.wait(700);
    await scene.type(artistNames[1].split(' ').first.toLowerCase());
    await scene.settleImages();
    await scene.wait(1300);
    await scene.moveOnto(find.text(artistNames[1]).hitTestable().first);
    await scene.click();
    await scene.settleImages();
    await scene.wait(2200);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
