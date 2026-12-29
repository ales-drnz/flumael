@Tags(['showcase'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'showcase_player.dart';

/// Home on a phone (imgs/figures/mobile-home.webp): an album is opened and played,
/// and the bar at the bottom takes its colour.
void main() {
  setUpAll(loadShowcaseFonts);

  testWidgets('mobile home scene', (tester) async {
    final scene = Scene(tester, outDir: showcaseOut, touch: true);
    await pumpShowcaseApp(
      tester,
      ShowcasePlayer(tracksOf(albums[3]), index: 2),
      scene: scene,
      size: phoneShowcaseSize,
    );
    scene.record();
    await scene.wait(900);
    await scene.swipe(
      const Offset(206, 640),
      const Offset(206, 240),
      ms: 700,
      fling: false,
    );
    await scene.wait(1100);
    // The one just added: it is pinned too, further up.
    await scene.tapOn(find.text(albums[1].name).hitTestable().last);
    await scene.settleImages();
    await scene.wait(1300);
    await scene.tapOn(find.text('Play').hitTestable());
    await scene.settleImages();
    await scene.wait(2000);
  });
}
