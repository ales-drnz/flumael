@Tags(['showcase'])
library;

import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/showcase/showcase.dart';
import 'showcase_app.dart';
import 'showcase_library.dart';
import 'showcase_people.dart';
import 'showcase_player.dart';
import 'store_devices.dart';

/// The stores' video: one walk through the app, the same on every device, a
/// test each. An album is opened and played and its colour takes the app, the
/// lyrics follow it, then the albums and the friends. `tool/store/video.sh`
/// makes the files; Apple wants one between 15 and 30 seconds.
void main() {
  setUpAll(loadShowcaseFonts);

  for (final device in videoDevices) {
    testWidgets(device.name, (tester) async {
      final scene = Scene(
        tester,
        outDir: showcaseOut,
        scale: device.scale,
        fps: 30,
        touch: device.touch,
        start: const Offset(640, 460),
      );
      await pumpShowcaseApp(
        tester,
        ShowcasePlayer(
          tracksOf(albums[0]),
          index: 2,
          sungFrom: const Duration(seconds: 4),
        ),
        scene: scene,
        size: device.size,
        bars: device.bars,
      );
      if (!device.touch) await scene.showPointer();
      scene.record();
      await (device.columns ? _wide(scene) : _phone(scene));
      final seconds = scene.written / scene.fps;
      expect(seconds, inInclusiveRange(15, 30), reason: 'Apple refuses it');
    }, variant: TargetPlatformVariant.only(device.platform));
  }
}

final _album = albums[1].name;

Future<void> _phone(Scene scene) async {
  final text = showcaseText;
  Future<void> tap(Finder finder, {int then = 0}) async {
    await scene.tapOn(finder.hitTestable().first);
    await scene.settleImages();
    await scene.wait(then);
  }

  scene.cue('1');
  await scene.wait(1300);
  await scene.swipe(
    const Offset(220, 720),
    const Offset(220, 120),
    ms: 900,
    fling: false,
  );
  await scene.wait(1300);
  await tap(find.text(_album), then: 1100);
  scene.cue('2');
  await tap(find.text(text.play), then: 1900);
  await tap(find.text(tracksOf(albums[1]).first.name).last, then: 2300);
  scene.cue('3');
  await scene.swipe(const Offset(220, 915), const Offset(220, 320));
  await scene.settleImages();
  await scene.wait(4600);
  await scene.swipe(const Offset(220, 125), const Offset(220, 800));
  await scene.wait(500);
  await scene.swipe(const Offset(220, 200), const Offset(220, 760));
  await scene.wait(700);
  scene.cue('4');
  await tap(find.byIcon(AppIcons.library_music), then: 1200);
  await scene.swipe(
    const Offset(220, 700),
    const Offset(220, 330),
    ms: 800,
    fling: false,
  );
  await scene.settleImages();
  await scene.wait(1300);
  scene.cue('5');
  await tap(find.byIcon(AppIcons.group), then: 1600);
  await tap(find.text(people[1]), then: 2600);
}

Future<void> _wide(Scene scene) async {
  final text = showcaseText;
  Future<void> press(Finder finder, {Offset nudge = Offset.zero}) async {
    final target = finder.hitTestable().first;
    if (scene.touch) {
      await scene.tap(scene.rectOf(target).center + nudge);
    } else {
      await scene.moveOnto(target, nudge: nudge);
      await scene.click();
    }
    await scene.settleImages();
  }

  Future<void> down(double by) => scene.touch
      ? scene.swipe(
          Offset(560, 520 + by / 2),
          Offset(560, 520 - by / 2),
          ms: 700,
          fling: false,
        )
      : scene.scroll(Offset(0, by), steps: 10, ms: 900);

  scene.cue('1');
  await scene.wait(1200);
  await down(scene.touch ? 480 : 760);
  await scene.wait(700);
  // The cover on the page: the album is pinned in the sidebar too.
  await press(
    find.text(_album).hitTestable().last,
    nudge: const Offset(0, -60),
  );
  await scene.wait(1000);
  scene.cue('2');
  await press(find.byIcon(AppIcons.play_arrow));
  await scene.wait(2600);
  scene.cue('3');
  await press(find.byIcon(AppIcons.lyrics));
  await scene.wait(1500);
  await press(find.byIcon(AppIcons.open_in_full));
  if (scene.touch) {
    await scene.wait(3600);
  } else {
    // Off the button, whose tooltip would stay.
    await scene.moveTo(const Offset(760, 560));
    await scene.wait(2900);
  }
  await press(find.byIcon(AppIcons.close_fullscreen));
  await scene.wait(700);
  scene.cue('4');
  await press(find.text(text.commonAlbums));
  await scene.wait(700);
  if (!scene.touch) await scene.moveTo(const Offset(560, 480));
  await down(360);
  await scene.settleImages();
  await scene.wait(1200);
  scene.cue('5');
  await press(find.text(text.navFriends));
  await scene.wait(1100);
  await press(find.text(people[2]));
  await scene.wait(2600);
}
