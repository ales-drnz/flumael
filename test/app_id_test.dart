// The app's id is the same in every platform's project.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Android's and Linux's.
const _id = 'io.github.ales_drnz.flumael';

/// Apple's, whose bundle ids allow no `_`.
const _appleId = 'io.github.ales-drnz.flumael';

void main() {
  test('the ids are valid for their platforms', () {
    // Android packages and D-Bus names forbid '-'; Apple bundle ids forbid '_'.
    expect(_id, matches(RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$')));
    expect(_appleId, matches(RegExp(r'^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')));
    expect(_appleId.replaceAll('-', '_'), _id);
  });

  test('the platform projects carry the same ids', () {
    String read(String path) => File(path).readAsStringSync();
    expect(
      read('android/app/build.gradle.kts'),
      contains('applicationId = "$_id"'),
    );
    expect(
      read('android/app/build.gradle.kts'),
      contains('namespace = "$_id"'),
    );
    expect(
      read('linux/CMakeLists.txt'),
      contains('set(APPLICATION_ID "$_id")'),
    );
    // The keyring label must stay the id it was written under.
    expect(
      read('linux/CMakeLists.txt'),
      contains('set(KEYRING_APPLICATION_ID "com.alesdrnz.flumael")'),
    );
    expect(
      read('lib/player/audio/core/playback_service.dart'),
      contains("desktopEntry: '$_id'"),
    );
    expect(File('linux/packaging/$_id.desktop').existsSync(), isTrue);
    expect(
      read('macos/Runner/Configs/AppInfo.xcconfig'),
      contains('PRODUCT_BUNDLE_IDENTIFIER = $_appleId\n'),
    );
    for (final project in ['ios', 'macos']) {
      final ids = RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = "?([^;"]+)"?;')
          .allMatches(read('$project/Runner.xcodeproj/project.pbxproj'))
          .map((m) => m.group(1))
          .toSet();
      expect(ids, {
        _appleId,
        '$_appleId.RunnerTests',
        if (project == 'ios') '$_appleId.widget',
      }, reason: project);
    }
  });
}
