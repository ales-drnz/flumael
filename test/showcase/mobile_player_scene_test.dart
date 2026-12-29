@Tags(['showcase'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'showcase_player.dart';

/// The player on a phone (imgs/figures/mobile-player.webp): a tap opens
/// it, a pull up brings the lyrics and the queue, a pull down puts them away.
void main() {
  setUpAll(loadShowcaseFonts);

  testWidgets('mobile player scene', (tester) async {
    final scene = Scene(tester, outDir: showcaseOut, touch: true);
    final tracks = [
      for (final a in [6, 1, 2, 9, 7, 12, 4, 5]) tracksOf(albums[a]).first,
    ];
    await pumpShowcaseApp(
      tester,
      ShowcasePlayer(tracks, at: const Duration(seconds: 46)),
      scene: scene,
      size: phoneShowcaseSize,
    );
    scene.record();
    await scene.wait(700);
    await scene.tapOn(find.text(tracks.first.name).hitTestable().last);
    await scene.settleImages();
    await scene.wait(1500);
    await scene.swipe(const Offset(206, 870), const Offset(206, 300));
    await scene.settleImages();
    await scene.wait(3600);
    await scene.tapOn(find.text('Queue').hitTestable());
    await scene.settleImages();
    await scene.wait(1500);
    await scene.swipe(const Offset(206, 116), const Offset(206, 760));
    await scene.wait(1100);
  });
}
