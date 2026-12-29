@Tags(['showcase'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'showcase_people.dart';
import 'showcase_player.dart';

/// Friends on a phone (imgs/figures/mobile-friends.webp): who is listening, and
/// what a friend has played lately.
void main() {
  setUpAll(loadShowcaseFonts);

  testWidgets('mobile friends scene', (tester) async {
    final scene = Scene(tester, outDir: showcaseOut, touch: true);
    await pumpShowcaseApp(
      tester,
      ShowcasePlayer(tracksOf(albums[9])),
      scene: scene,
      size: phoneShowcaseSize,
      location: '/friends',
    );
    scene.record();
    await scene.wait(1100);
    await scene.tapOn(find.text(people[1]).hitTestable());
    await scene.settleImages();
    await scene.wait(1500);
    await scene.swipe(const Offset(206, 640), const Offset(206, 330));
    await scene.wait(1300);
    await scene.swipe(const Offset(206, 330), const Offset(206, 700));
    await scene.wait(1100);
  });
}
