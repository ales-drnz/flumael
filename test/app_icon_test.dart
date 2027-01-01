import 'dart:convert';
import 'dart:io';

import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/services/notifications/notification_backend.dart';
import 'package:flumael/shared/widgets/icons/flumael_logo.dart';
import 'package:flumael/shared/widgets/icons/flumael_logo_paths.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The icon has a light and a dark look, drawn once by
/// `tool/app_icon/make.py`.
void main() {
  test('every platform carries the shapes of the one drawing', () {
    for (final path in [
      'ios/Runner/AppIcon.icon/Assets/note.svg',
      'macos/Runner/AppIcon.icon/Assets/note.svg',
      'android/app/src/main/res/drawable/ic_launcher_foreground.xml',
      'android/app/src/main/res/drawable/ic_launcher_monochrome.xml',
      'android/app/src/main/res/drawable/splash_note.xml',
      'android/app/src/main/res/drawable/ic_stat_flumael.xml',
      'tool/app_icon/flumael.svg',
      'tool/app_icon/flumael-dark.svg',
    ]) {
      expect(File(path).readAsStringSync(), contains(logoNote), reason: path);
    }
  });

  test('and the ring, but for the notification glyph', () {
    for (final path in [
      'ios/Runner/AppIcon.icon/Assets/ring.svg',
      'macos/Runner/AppIcon.icon/Assets/ring.svg',
      'android/app/src/main/res/drawable/ic_launcher_foreground.xml',
      'android/app/src/main/res/drawable/ic_launcher_monochrome.xml',
      'android/app/src/main/res/drawable/splash_note.xml',
      'tool/app_icon/flumael.svg',
      'tool/app_icon/flumael-dark.svg',
    ]) {
      expect(File(path).readAsStringSync(), contains(logoRing), reason: path);
    }
  });

  test('on Android the launcher has the light icon, whatever the theme', () {
    const res = 'android/app/src/main/res';
    String read(String path) => File('$res/$path').readAsStringSync();
    expect(
      read('drawable/ic_launcher_foreground.xml'),
      isNot(contains('@color')),
    );
    expect(
      read('mipmap-anydpi-v26/ic_launcher.xml'),
      contains('@color/launcher_ground'),
    );
    expect(read('values/colors.xml'), contains('launcher_ground'));
    expect(read('values-night/colors.xml'), isNot(contains('launcher_ground')));
    // The splash goes with the theme.
    expect(read('drawable/splash_note.xml'), contains('@color/icon_note'));
    // A still icon would be drawn small and enlarged by the system.
    expect(read('drawable/splash_icon.xml'), contains('<animated-vector'));
    for (final values in ['values', 'values-night']) {
      expect(
        read('$values/styles.xml'),
        matches(RegExp('AnimatedIcon"[^>]*>@drawable/splash_icon<')),
      );
    }
  });

  test(
    'on Android the themed icon has a layer of its own, the ring lighter',
    () {
      const res = 'android/app/src/main/res';
      expect(
        File('$res/mipmap-anydpi-v26/ic_launcher.xml').readAsStringSync(),
        contains(
          '<monochrome android:drawable="@drawable/ic_launcher_monochrome"',
        ),
      );
      final layer = File(
        '$res/drawable/ic_launcher_monochrome.xml',
      ).readAsStringSync();
      expect(layer, contains('"#FF000000" android:pathData="$logoNote'));
      expect(layer, contains('"#73000000" android:pathData="$logoRing'));
    },
  );

  test('the Store has a dark icon in each size of the light one', () {
    final sizes = {
      for (final f in Directory('tool/app_icon/store_dark').listSync())
        int.parse(f.uri.pathSegments.last.split('.').first),
    };
    expect(sizes, {
      16, 20, 24, 30, 32, 36, 40, 48, 60, 64, 72, 80, 96, 256, //
    });
  });

  test('the notification of the playback has the whole icon', () {
    // Media3 takes its icon by this name, or draws a play button.
    expect(
      File(
        'android/app/src/main/res/values/notification_icon.xml',
      ).readAsStringSync(),
      contains(
        '<drawable name="media3_notification_small_icon">'
        '@drawable/ic_stat_playback</drawable>',
      ),
    );
    // One colour, the system's: the note is cut out, and the ring is lighter.
    final icon = File(
      'android/app/src/main/res/drawable/ic_stat_playback.xml',
    ).readAsStringSync();
    expect(icon, contains('android:fillType="evenOdd"'));
    expect(icon, contains(logoRing));
  });

  test("the widget on Android has the icon itself, in the theme's look", () {
    final icon = File(
      'android/app/src/main/res/drawable/home_widget_icon.xml',
    ).readAsStringSync();
    expect(icon, allOf(contains(logoNote), contains(logoRing)));
    expect(icon, contains('@color/icon_note'));
    expect(icon, contains('@color/icon_ground'));
  });

  test("and Apple's has both looks of it", () {
    const set = 'ios/FlumaelWidget/Samples.xcassets/app_icon.imageset';
    for (final look in ['light', 'dark']) {
      final icon = File('$set/$look.svg').readAsStringSync();
      expect(icon, allOf(contains(logoNote), contains(logoRing)));
    }
    expect(File('$set/Contents.json').readAsStringSync(), contains('dark.svg'));
  });

  test('on Linux a notification says which menu entry it is of', () {
    final hint = LocalNotificationsBackend.linuxHints.single;
    expect(hint.name, 'desktop-entry');
    expect(
      File('linux/packaging/${hint.value.value}.desktop').existsSync(),
      isTrue,
    );
  });

  test('on Linux the menu has the icon whole, and in one colour', () {
    const base = 'linux/packaging/${LocalNotificationsBackend.linuxAppId}';
    final whole = File('$base.svg').readAsStringSync();
    expect(whole, contains(logoNote));
    expect(whole, contains(logoRing));
    final single = File('$base-symbolic.svg').readAsStringSync();
    expect(single, contains(logoNote));
    expect('fill='.allMatches(single), hasLength(1));
  });

  test('the installer puts every icon in its place, and takes it out', () {
    const id = LocalNotificationsBackend.linuxAppId;
    final dir = Directory.systemTemp.createTempSync('flumael_install');
    addTearDown(() => dir.deleteSync(recursive: true));
    final bundle = Directory('${dir.path}/bundle')..createSync();
    const icons = {
      '512x512/apps/$id.png': '$id.png',
      'scalable/apps/$id.svg': '$id.svg',
      'symbolic/apps/$id-symbolic.svg': '$id-symbolic.svg',
    };
    void put(String from, String to) {
      final target = File('${bundle.path}/$to')
        ..parent.createSync(recursive: true);
      File('linux/packaging/$from').copySync(target.path);
    }

    File('${bundle.path}/flumael').writeAsStringSync('');
    put('install.sh', 'install.sh');
    put('$id.desktop', 'share/applications/$id.desktop');
    icons.forEach((at, from) => put(from, 'share/icons/hicolor/$at'));

    ProcessResult run(List<String> args) => Process.runSync(
      'bash',
      ['${bundle.path}/install.sh', ...args],
      environment: {'XDG_DATA_HOME': '${dir.path}/data', 'HOME': dir.path},
    );
    bool there(String at) =>
        File('${dir.path}/data/icons/hicolor/$at').existsSync();

    final installed = run([]);
    expect(installed.exitCode, 0, reason: '${installed.stderr}');
    expect(icons.keys.where(there), icons.keys);
    expect(run(['--uninstall']).exitCode, 0);
    expect(icons.keys.where(there), isEmpty);
  }, skip: Platform.isLinux ? false : 'a Linux script');

  test('off Apple and Android it is a circle, with no line around it', () {
    for (final path in [
      'tool/app_icon/flumael.svg',
      'tool/app_icon/flumael-dark.svg',
    ]) {
      final svg = File(path).readAsStringSync();
      expect(svg, contains('<circle'), reason: path);
      expect(svg, isNot(contains('<rect')), reason: path);
      expect(svg, isNot(contains('stroke')), reason: path);
    }
  });

  test('on Apple the grounds are the system\'s own', () {
    for (final platform in ['ios', 'macos']) {
      final icon = jsonDecode(
        File('$platform/Runner/AppIcon.icon/icon.json').readAsStringSync(),
      );
      expect(
        (icon as Map)['fill-specializations'],
        equals([
          {'value': 'system-light'},
          {'appearance': 'dark', 'value': 'system-dark'},
        ]),
        reason: platform,
      );
    }
  });

  testWidgets('the logo is the theme\'s: dark on white, white on slate', (
    tester,
  ) async {
    Future<Color> pixel(Brightness brightness, Offset at) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Center(
            child: RepaintBoundary(
              key: key,
              child: const FlumaelLogo(size: 256),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final data = await tester.runAsync(() async {
        final image = await boundary.toImage();
        return image.toByteData();
      });
      final i = (at.dy.round() * 256 + at.dx.round()) * 4;
      return Color.fromARGB(
        data!.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    }

    // Between the ring and the edge; on the stem; on the ring's right side.
    const ground = Offset(210, 210);
    const note = Offset(110, 130);
    const ring = Offset(204, 128);
    expect(await pixel(Brightness.light, ground), flumaelIconLight.ground);
    expect(await pixel(Brightness.light, note), flumaelIconLight.note);
    expect(await pixel(Brightness.dark, ground), flumaelIconDark.ground);
    expect(await pixel(Brightness.dark, note), flumaelIconDark.note);

    expect(await pixel(Brightness.light, ring), flumaelIconLight.ring);
    expect(await pixel(Brightness.dark, ring), flumaelIconDark.ring);

    // Inside a rounded square's corner, outside a circle.
    const corner = Offset(24, 24);
    expect((await pixel(Brightness.light, corner)).a, 0);
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final apple = await pixel(Brightness.light, corner);
    debugDefaultTargetPlatformOverride = null;
    expect(apple, flumaelIconLight.ground);
  });

  test('an old accent colour is forgotten', () async {
    SharedPreferences.setMockInitialValues({'theme_color': 0xFFE05252});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.listen(themeControllerProvider, (_, _) {});
    await pumpEventQueue();
    expect(prefs.containsKey('theme_color'), isFalse);
  });
}
