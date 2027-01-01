import 'dart:io';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the Xcode projects must carry, checked here because most changes are
/// made without a Mac.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('macos: a release cannot be opened by a debugger', () {
    final release = RegExp(
      r'buildSettings = \{[^}]*Release\.entitlements[^}]*',
    ).firstMatch(read('macos/Runner.xcodeproj/project.pbxproj'))![0]!;
    expect(release, contains('CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO;'));
    expect(
      read('macos/Runner/Release.entitlements'),
      isNot(contains('get-task-allow')),
    );
  });

  test('macos: the app is in the sandbox, and keeps the way into folders', () {
    for (final name in ['DebugProfile', 'Release']) {
      final granted = read('macos/Runner/$name.entitlements');
      for (final key in [
        'app-sandbox',
        'network.client',
        // Rooms, friends, and the answer of a Discord account.
        'network.server',
        'files.user-selected.read-write',
        'files.bookmarks.app-scope',
      ]) {
        expect(
          granted,
          matches(
            RegExp('<key>com\\.apple\\.security\\.$key</key>\\s*<true/>'),
          ),
          reason: '$name: $key',
        );
      }
      expect(granted, isNot(contains('temporary-exception')));
    }
    expect(
      read('macos/Runner/MainFlutterWindow.swift'),
      contains('BookmarkManager.register('),
    );
  });

  for (final platform in ['ios', 'macos']) {
    final project = read('$platform/Runner.xcodeproj/project.pbxproj');

    test('$platform: every id the project names is defined once', () {
      final id = RegExp(r'\b[0-9A-F]{24}\b');
      final defined = [
        for (final m in RegExp(
          r'^\t\t([0-9A-F]{24})(?: /\*.*?\*/)? = \{',
          multiLine: true,
        ).allMatches(project))
          m[1]!,
      ];
      expect(defined.toSet(), hasLength(defined.length));
      expect(
        id.allMatches(project).map((m) => m[0]).toSet().difference({
          ...defined,
        }),
        isEmpty,
      );
    });

    test('$platform: the permission is asked in every language', () {
      final plist = read('$platform/Runner/Info.plist');
      final regions = RegExp(
        r'knownRegions = \(([^)]*)\)',
      ).firstMatch(project)![1]!;
      expect(project, contains('/* InfoPlist.strings in Resources */,'));
      for (final locale in AppLocalizations.supportedLocales) {
        final code = locale.languageCode;
        expect(regions, contains('\t$code,'));
        expect(project, contains('path = $code.lproj/InfoPlist.strings;'));
        final words = RegExp(
          r'^NSLocalNetworkUsageDescription = "([^"]+)";$',
          multiLine: true,
        ).firstMatch(read('$platform/Runner/$code.lproj/InfoPlist.strings'));
        expect(words, isNotNull, reason: code);
        if (code == 'en') {
          expect(plist, contains('<string>${words![1]}</string>'));
        }
      }
    });
  }

  test('the privacy manifest is in the app, the same on both', () {
    for (final platform in ['ios', 'macos']) {
      expect(
        read('$platform/Runner.xcodeproj/project.pbxproj'),
        contains('/* PrivacyInfo.xcprivacy in Resources */,'),
      );
    }
    expect(
      read('macos/Runner/PrivacyInfo.xcprivacy'),
      read('ios/Runner/PrivacyInfo.xcprivacy'),
    );
  });

  test('ios: reading the free space has its reasons', () {
    expect(
      read('ios/Runner/AppDelegate.swift'),
      contains('volumeAvailableCapacityForImportantUsage'),
    );
    final space = read(
      'ios/Runner/PrivacyInfo.xcprivacy',
    ).split('NSPrivacyAccessedAPICategoryDiskSpace').last;
    expect(space, contains('<string>E174.1</string>'));
    expect(space, contains('<string>85F4.1</string>'));
  });

  // Under the scene life cycle there is no window at launch: channels
  // registered through it would silently not exist.
  test('ios: the channels are registered on the engine', () {
    final delegate = read('ios/Runner/AppDelegate.swift');
    expect(delegate, isNot(contains('rootViewController')));
    final onEngine = delegate.split('didInitializeImplicitFlutterEngine(').last;
    for (final name in [
      'GeneratedPluginRegistrant',
      'BookmarkManager',
      'BackupExclusionManager',
      'DeviceSpace',
      'HomeWidget',
      'CarPlayLibrary',
      'AgeRange',
      'ShareText',
      'BackgroundDownloads',
      'AirPlay',
    ]) {
      expect(onEngine, contains('$name.register('), reason: name);
    }
  });

  test('ios: the window can take the engine the widget started', () {
    final plist = read('ios/Runner/Info.plist');
    expect(plist, contains(r'<string>$(PRODUCT_MODULE_NAME).SceneDelegate<'));
    expect(plist, isNot(contains('UISceneStoryboardFile')));
    final start = read('ios/Runner/PlayerStart.swift');
    expect(start, contains('class SceneDelegate: FlutterSceneDelegate'));
    expect(start, contains('AppDelegate.register(with: engine'));
  });

  group('ios: CarPlay', () {
    test('has its scene, and the iPad still one window', () {
      final plist = read('ios/Runner/Info.plist');
      expect(
        plist,
        contains('<key>CPTemplateApplicationSceneSessionRoleApplication</key>'),
      );
      expect(plist, contains(r'<string>$(PRODUCT_MODULE_NAME).CarPlayScene<'));
      expect(
        read('ios/Runner/CarPlayScene.swift'),
        contains('class CarPlayScene: NSObject, CPTemplateApplicationScene'),
      );
      expect(
        plist,
        matches(
          RegExp(r'<key>UIApplicationSupportsMultipleScenes</key>\s*<false/>'),
        ),
      );
    });

    test('asks for its permission in every build', () {
      expect(
        read('ios/Runner/Runner.entitlements'),
        contains('<key>com.apple.developer.carplay-audio</key>'),
      );
      expect(
        'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;'.allMatches(
          read('ios/Runner.xcodeproj/project.pbxproj'),
        ),
        hasLength(3),
        reason: 'debug, release and profile',
      );
    });

    test('does not stop the radio of the car at launch', () {
      expect(
        read('ios/Runner/AppDelegate.swift'),
        isNot(contains('setActive(')),
      );
    });
  });

  test('ios: the downloads out of sight may ask for their task', () {
    final plist = read('ios/Runner/Info.plist');
    expect(
      plist,
      contains(r'<string>$(PRODUCT_BUNDLE_IDENTIFIER).downloads</string>'),
    );
    expect(plist, contains('<string>processing</string>'));
    expect(
      read('ios/Runner/BackgroundDownloads.swift'),
      contains(r'"\(Bundle.main.bundleIdentifier ?? "").downloads"'),
    );
  });

  // A file of the app that is not in its target is not in the app.
  test('every Swift file of the app is compiled', () {
    for (final platform in ['ios', 'macos']) {
      final project = read('$platform/Runner.xcodeproj/project.pbxproj');
      for (final file in Directory(
        '$platform/Runner',
      ).listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        if (!name.endsWith('.swift')) continue;
        expect(project, contains('/* $name in Sources */,'), reason: name);
      }
    }
  });

  group('ios: the home screen widget', () {
    final project = read('ios/Runner.xcodeproj/project.pbxproj');

    test('is in the app, before the step that would make a cycle', () {
      final runner = RegExp(
        r'/\* Runner \*/ = \{\s*isa = PBXNativeTarget;.*?\};',
        dotAll: true,
      ).firstMatch(project)![0]!;
      final embed = runner.indexOf('/* Embed Foundation Extensions */');
      expect(embed, greaterThan(0));
      expect(embed, lessThan(runner.indexOf('/* Thin Binary */')));
      expect(runner, contains('/* PBXTargetDependency */'));
    });

    test('shares one group with the app', () {
      final group = RegExp(
        r'static let group = "([^"]+)"',
      ).firstMatch(read('ios/Shared/NowPlaying.swift'))![1]!;
      for (final target in ['Runner', 'FlumaelWidget']) {
        final file = '$target/$target.entitlements';
        expect(read('ios/$file'), contains('<string>$group</string>'));
        expect(
          'CODE_SIGN_ENTITLEMENTS = $file;'.allMatches(project),
          hasLength(3),
          reason: 'debug, release and profile',
        );
      }
      // An extension's id starts with its app's.
      expect(group, 'group.io.github.ales-drnz.flumael');
      expect(
        // Xcode puts the quotes when it writes the project again.
        RegExp(
          'PRODUCT_BUNDLE_IDENTIFIER = "?io.github.ales-drnz.flumael.widget"?;',
        ).allMatches(project),
        hasLength(3),
      );
    });

    test('every file of it is in its target', () {
      for (final folder in ['ios/FlumaelWidget', 'ios/Shared']) {
        for (final file in Directory(folder).listSync().whereType<File>()) {
          final name = file.uri.pathSegments.last;
          if (!name.endsWith('.swift')) continue;
          expect(
            '/* $name in Sources */,'.allMatches(project),
            hasLength(folder == 'ios/Shared' ? 2 : 1),
            reason: '$name, in the app too when it is shared',
          );
        }
      }
    });

    test('has its words in every language', () {
      final key = RegExp(r'^"([^"]+)" = "[^"]+";$', multiLine: true);
      Set<String> keys(String code) => {
        for (final m in key.allMatches(
          read('ios/FlumaelWidget/$code.lproj/Localizable.strings'),
        ))
          m[1]!,
      };
      final english = keys('en');
      final views = [
        for (final file in Directory(
          'ios/FlumaelWidget',
        ).listSync().whereType<File>())
          if (file.path.endsWith('.swift')) file.readAsStringSync(),
      ].join();
      for (final m in RegExp(
        r'(?:Text|\.description|\.displayName|\.configurationDisplayName)'
        r'\("([^"]+)"\)',
      ).allMatches(views)) {
        expect(
          english,
          contains(m[1]!.replaceAll(RegExp(r'\\\([\w.]+\)'), '%@')),
        );
      }
      for (final locale in AppLocalizations.supportedLocales) {
        final code = locale.languageCode;
        expect(keys(code), english, reason: code);
        expect(project, contains('path = $code.lproj/Localizable.strings;'));
      }
    });
  });
}
