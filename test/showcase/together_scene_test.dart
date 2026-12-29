@Tags(['showcase'])
library;

import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'showcase_people.dart';
import 'showcase_player.dart';

/// Friends and rooms (imgs/figures/together.webp): what friends are playing, then
/// the room this device hosts and what a guest may do in it.
void main() {
  setUpAll(loadShowcaseFonts);

  testWidgets('together scene', (tester) async {
    final scene = Scene(
      tester,
      outDir: showcaseOut,
      start: const Offset(760, 620),
    );
    await pumpShowcaseApp(
      tester,
      ShowcasePlayer(tracksOf(albums[3])),
      scene: scene,
      hosting: true,
      location: '/friends',
    );
    await scene.showPointer();
    scene.record();
    await scene.wait(900);
    await scene.moveOnto(find.text(people[2]).first);
    await scene.click();
    await scene.settleImages();
    await scene.wait(1800);
    await scene.moveOnto(find.byIcon(AppIcons.group).last);
    await scene.click();
    await scene.settleImages();
    // Off the heart, which now stands where the button was.
    await scene.moveTo(const Offset(1010, 560));
    await scene.wait(1200);
    await scene.moveOnto(find.text('Listen only').hitTestable());
    await scene.click();
    await scene.settleImages();
    await scene.wait(900);
    await scene.moveOnto(find.byType(FlumaelSwitch).hitTestable().first);
    await scene.click();
    await scene.wait(1500);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
