@Tags(['showcase'])
library;

import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'showcase_player.dart';

/// The player (imgs/figures/player.webp): the lyrics in its column,
/// then over the whole window, and the queue, where a track is dragged up a
/// few places.
void main() {
  setUpAll(loadShowcaseFonts);

  testWidgets('player scene', (tester) async {
    final scene = Scene(
      tester,
      outDir: showcaseOut,
      start: const Offset(900, 640),
    );
    final tracks = [
      for (final a in [1, 6, 2, 9, 7, 12, 4, 5]) tracksOf(albums[a]).first,
    ];
    await pumpShowcaseApp(
      tester,
      ShowcasePlayer(tracks, at: const Duration(seconds: 47)),
      scene: scene,
    );
    await scene.showPointer();
    scene.record();
    await scene.wait(700);
    await scene.moveOnto(find.byIcon(AppIcons.lyrics));
    await scene.click();
    await scene.settleImages();
    await scene.wait(1700);
    await scene.moveOnto(find.byIcon(AppIcons.open_in_full));
    await scene.click();
    await scene.settleImages();
    await scene.wait(2000);
    await scene.moveOnto(find.text('Queue').hitTestable());
    await scene.click();
    await scene.settleImages();
    await scene.wait(900);
    // A row shows its handle under the pointer.
    Finder row(int i) => find.text(tracks[i].name).hitTestable().last;
    final top = scene.rectOf(row(1)).top;
    await scene.moveOnto(row(4));
    await scene.wait(300);
    final handle = scene
        .rectOf(find.byIcon(AppIcons.drag_handle).hitTestable())
        .center;
    await scene.moveTo(handle);
    await scene.drag(Offset(handle.dx, top - 12), ms: 900);
    await scene.wait(1100);
    await scene.moveOnto(find.byIcon(AppIcons.close_fullscreen).hitTestable());
    await scene.click();
    await scene.wait(1300);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
