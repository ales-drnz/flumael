import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'store_devices.dart';

/// Opens the player over the window: from its column, or from the dock.
Future<void> openPlayer(Scene scene, StoreDevice device) async {
  if (!device.columns) {
    await scene.tap(
      scene.rectOf(find.text(tracksOf(albums[6]).first.name).last).center,
    );
  } else {
    // Not with the mouse, which would leave its tooltip on the picture.
    await scene.tester.tap(find.byIcon(AppIcons.open_in_full));
  }
  await scene.settleImages();
  await scene.wait(900);
}

/// Turns the open player to its lyrics: a pull on a phone's sheet, a tab
/// beside the cover elsewhere.
Future<void> openLyrics(Scene scene, StoreDevice device) async {
  final tab = find.text(showcaseText.playerLyrics).hitTestable();
  if (tab.evaluate().isNotEmpty) {
    await scene.tester.tap(tab.first);
  } else {
    final Size(:width, :height) = device.size;
    await scene.swipe(
      Offset(width / 2, height - 40),
      Offset(width / 2, height * .3),
    );
  }
  await scene.settleImages();
  await scene.wait(900);
}
