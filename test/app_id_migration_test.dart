// The application id changed to io.github.ales_drnz.flumael (io.github.
// ales-drnz.flumael on Apple). path_provider and shared_preferences derive
// their directories from the id, so the first launch under the new id moves
// the old install's data across — and must never lose it on the way.

import 'dart:io';

import 'package:flumael/shared/services/app_id_migration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A rename that fails like one across filesystems (EXDEV).
class _CrossDevice extends DirectoryOps {
  const _CrossDevice({this.failCopy = false, this.failFinalRename = false});

  final bool failCopy;
  final bool failFinalRename;

  @override
  Future<void> rename(String from, String to) async {
    if (from.endsWith(AppIdMigration.stagingSuffix) && !failFinalRename) {
      return super.rename(from, to);
    }
    throw FileSystemException(
      'Invalid cross-device link',
      from,
      const OSError('', 18),
    );
  }

  @override
  Future<void> copy(String from, String to) async {
    if (!failCopy) return super.copy(from, to);
    // Half a copy, then the disk is full.
    await Directory(to).create(recursive: true);
    await File(p.join(to, 'local_music.sqlite')).writeAsString('half');
    throw const FileSystemException('No space left on device');
  }
}

void main() {
  late Directory home;

  setUp(() => home = Directory.systemTemp.createTempSync('flumael_app_id_'));
  tearDown(() {
    try {
      home.deleteSync(recursive: true);
    } catch (_) {}
  });

  String at(String relative) => p.join(home.path, relative);

  /// An old install: database, prefs, a download, a nested shard, a symlink.
  void seedOld(String dir) {
    Directory(p.join(dir, 'srv', 'ab')).createSync(recursive: true);
    File(p.join(dir, 'local_music.sqlite')).writeAsStringSync('db');
    File(p.join(dir, 'local_music.sqlite-wal')).writeAsStringSync('wal');
    File(
      p.join(dir, 'shared_preferences.json'),
    ).writeAsStringSync('{"flutter.x":1}');
    File(p.join(dir, 'srv', 'ab', 'abcd.flac')).writeAsStringSync('song');
    Link(p.join(dir, 'link')).createSync('srv');
  }

  void expectSeeded(String dir) {
    expect(File(p.join(dir, 'local_music.sqlite')).readAsStringSync(), 'db');
    expect(
      File(p.join(dir, 'local_music.sqlite-wal')).readAsStringSync(),
      'wal',
    );
    expect(
      File(p.join(dir, 'shared_preferences.json')).readAsStringSync(),
      '{"flutter.x":1}',
    );
    expect(
      File(p.join(dir, 'srv', 'ab', 'abcd.flac')).readAsStringSync(),
      'song',
    );
    expect(Link(p.join(dir, 'link')).targetSync(), 'srv');
  }

  group('Linux', () {
    late DesktopDataLayout layout;
    final oldId = AppIds.legacyLinux.first;
    const newId = AppIds.current;

    setUp(() => layout = DesktopDataLayout.linux(home: home.path));

    Future<List<AppIdMigrationFailure>> run({
      DirectoryOps ops = const DirectoryOps(),
    }) => AppIdMigration.run(
      layout: layout,
      current: newId,
      legacy: AppIds.legacyLinux,
      ops: ops,
    );

    test('the paths are path_provider_linux\'s', () {
      expect(layout.roots, [at('.local/share'), at('.cache')]);
      final custom = DesktopDataLayout.linux(
        home: home.path,
        environment: const {
          'XDG_DATA_HOME': '/d',
          'XDG_CACHE_HOME': 'relative',
        },
      );
      // A relative XDG value is invalid and ignored, as the spec says.
      expect(custom.roots, ['/d', at('.cache')]);
    });

    test('support (with the prefs) and cache move to the new id', () async {
      seedOld(at('.local/share/$oldId'));
      Directory(at('.cache/$oldId/srv/ab')).createSync(recursive: true);
      File(at('.cache/$oldId/srv/ab/x.jpg')).writeAsStringSync('jpg');

      expect(await run(), isEmpty);

      expectSeeded(at('.local/share/$newId'));
      expect(File(at('.cache/$newId/srv/ab/x.jpg')).readAsStringSync(), 'jpg');
      expect(Directory(at('.local/share/$oldId')).existsSync(), isFalse);
      expect(Directory(at('.cache/$oldId')).existsSync(), isFalse);
    });

    test('idempotent: a second launch changes nothing', () async {
      seedOld(at('.local/share/$oldId'));
      expect(await run(), isEmpty);
      // Something new written under the new id, and a stray old directory
      // (e.g. the old build was launched again).
      File(at('.local/share/$newId/friends.json')).writeAsStringSync('{}');
      Directory(at('.local/share/$oldId')).createSync(recursive: true);
      File(
        at('.local/share/$oldId/local_music.sqlite'),
      ).writeAsStringSync('older');

      expect(await run(), isEmpty);
      expectSeeded(at('.local/share/$newId'));
      expect(File(at('.local/share/$newId/friends.json')).existsSync(), isTrue);
      expect(
        File(at('.local/share/$oldId/local_music.sqlite')).readAsStringSync(),
        'older',
      );
    });

    test('a fresh install creates nothing', () async {
      expect(await run(), isEmpty);
      expect(Directory(at('.local/share/$newId')).existsSync(), isFalse);
      expect(Directory(at('.cache/$newId')).existsSync(), isFalse);
    });

    test(
      'an existing new directory wins and the old one is left alone',
      () async {
        seedOld(at('.local/share/$oldId'));
        Directory(at('.local/share/$newId')).createSync(recursive: true);
        expect(await run(), isEmpty);
        expect(Directory(at('.local/share/$newId')).listSync(), isEmpty);
        expectSeeded(at('.local/share/$oldId'));
      },
    );

    test('across filesystems: a full copy, then the old one goes', () async {
      seedOld(at('.local/share/$oldId'));
      expect(await run(ops: const _CrossDevice()), isEmpty);
      expectSeeded(at('.local/share/$newId'));
      expect(Directory(at('.local/share/$oldId')).existsSync(), isFalse);
      expect(
        Directory(
          at('.local/share/$newId${AppIdMigration.stagingSuffix}'),
        ).existsSync(),
        isFalse,
      );
    });

    test(
      'a copy failing half way loses nothing, links, and retries next launch',
      () async {
        seedOld(at('.local/share/$oldId'));
        final failures = await run(ops: const _CrossDevice(failCopy: true));

        expect(failures, hasLength(1));
        expect(failures.single.context, contains('moving'));
        // The old data is untouched, the half copy is gone, and this launch
        // reads the old data through a link at the new path.
        expectSeeded(at('.local/share/$oldId'));
        expect(
          Directory(
            at('.local/share/$newId${AppIdMigration.stagingSuffix}'),
          ).existsSync(),
          isFalse,
        );
        expect(FileSystemEntity.isLinkSync(at('.local/share/$newId')), isTrue);
        expectSeeded(at('.local/share/$newId'));

        // Next launch: the move works and the link becomes the directory.
        expect(await run(), isEmpty);
        expect(FileSystemEntity.isLinkSync(at('.local/share/$newId')), isFalse);
        expectSeeded(at('.local/share/$newId'));
        expect(Directory(at('.local/share/$oldId')).existsSync(), isFalse);
      },
    );

    test('a retry that fails again keeps the link', () async {
      seedOld(at('.local/share/$oldId'));
      await run(ops: const _CrossDevice(failCopy: true));
      final failures = await run(
        ops: const _CrossDevice(failFinalRename: true),
      );
      expect(failures, hasLength(1));
      expect(FileSystemEntity.isLinkSync(at('.local/share/$newId')), isTrue);
      expectSeeded(at('.local/share/$newId'));
      expectSeeded(at('.local/share/$oldId'));
    });

    test('a link to somewhere that is not an old id is left alone', () async {
      Directory(at('elsewhere')).createSync();
      Directory(at('.local/share')).createSync(recursive: true);
      Link(at('.local/share/$newId')).createSync(at('elsewhere'));
      seedOld(at('.local/share/$oldId'));
      expect(await run(), isEmpty);
      expect(Link(at('.local/share/$newId')).targetSync(), at('elsewhere'));
      expectSeeded(at('.local/share/$oldId'));
    });

    test('a dangling link is removed', () async {
      Directory(at('.local/share')).createSync(recursive: true);
      Link(at('.local/share/$newId')).createSync(at('.local/share/$oldId'));
      expect(await run(), isEmpty);
      expect(
        FileSystemEntity.typeSync(
          at('.local/share/$newId'),
          followLinks: false,
        ),
        FileSystemEntityType.notFound,
      );
    });
  });

  group('macOS', () {
    late DesktopDataLayout layout;
    const newId = AppIds.apple;

    setUp(() => layout = DesktopDataLayout.macos(home: home.path));

    /// A fake `defaults`: domains as plist text.
    ({ProcessRunner run, Map<String, String> domains, List<List<String>> calls})
    fakeDefaults(Map<String, String> domains, {bool importFails = false}) {
      final calls = <List<String>>[];
      Future<ProcessResult> run(String exe, List<String> args) async {
        calls.add(args);
        expect(exe, 'defaults');
        if (args.first == 'export') {
          final plist = domains[args[1]];
          return ProcessResult(
            0,
            plist == null ? 1 : 0,
            plist ?? '',
            plist == null ? 'Domain does not exist' : '',
          );
        }
        if (args.first == 'import') {
          if (importFails) return ProcessResult(0, 1, '', 'nope');
          domains[args[1]] = File(args[2]).readAsStringSync();
          return ProcessResult(0, 0, '', '');
        }
        fail('unexpected defaults ${args.join(' ')}');
      }

      return (run: run, domains: domains, calls: calls);
    }

    const oldPrefs =
        '<plist><dict><key>flutter.servers</key><string>[]</string></dict></plist>';

    test('the paths are path_provider_foundation\'s (not sandboxed)', () {
      expect(layout.roots, [
        at('Library/Application Support'),
        at('Library/Caches'),
      ]);
      expect(layout.defaultsDomains, isTrue);
    });

    test(
      'support, cache and the defaults domain move; newest old id first',
      () async {
        seedOld(at('Library/Application Support/com.ales.drnz.flumael'));
        Directory(
          at('Library/Application Support/com.flumael.music'),
        ).createSync(recursive: true);
        Directory(
          at('Library/Caches/com.ales.drnz.flumael'),
        ).createSync(recursive: true);
        final d = fakeDefaults({
          'com.ales.drnz.flumael': oldPrefs,
          // The system may create the new domain with its own keys first.
          newId: '<plist><dict><key>NSWindow Frame</key></dict></plist>',
        });

        final failures = await AppIdMigration.run(
          layout: layout,
          current: newId,
          legacy: AppIds.legacyMacos,
          runProcess: d.run,
        );

        expect(failures, isEmpty);
        expectSeeded(at('Library/Application Support/$newId'));
        expect(Directory(at('Library/Caches/$newId')).existsSync(), isTrue);
        // The older id's directory is not merged in.
        expect(
          Directory(
            at('Library/Application Support/com.flumael.music'),
          ).existsSync(),
          isTrue,
        );
        expect(d.domains[newId], oldPrefs);
        // The old domain stays.
        expect(d.domains['com.ales.drnz.flumael'], oldPrefs);
      },
    );

    test(
      'defaults: an older id is used when the newest has no prefs',
      () async {
        final d = fakeDefaults({'com.flumael.music': oldPrefs});
        await AppIdMigration.run(
          layout: layout,
          current: newId,
          legacy: AppIds.legacyMacos,
          runProcess: d.run,
        );
        expect(d.domains[newId], oldPrefs);
      },
    );

    test(
      'defaults: a new domain with Flumael keys is never overwritten',
      () async {
        const mine =
            '<plist><dict><key>flutter.theme_mode</key></dict></plist>';
        final d = fakeDefaults({
          newId: mine,
          'com.ales.drnz.flumael': oldPrefs,
        });
        await AppIdMigration.run(
          layout: layout,
          current: newId,
          legacy: AppIds.legacyMacos,
          runProcess: d.run,
        );
        expect(d.domains[newId], mine);
        expect(d.calls.where((c) => c.first == 'import'), isEmpty);
      },
    );

    test('defaults: a failed import is reported, not thrown', () async {
      final d = fakeDefaults({
        'com.ales.drnz.flumael': oldPrefs,
      }, importFails: true);
      final failures = await AppIdMigration.run(
        layout: layout,
        current: newId,
        legacy: AppIds.legacyMacos,
        runProcess: d.run,
      );
      expect(failures, hasLength(1));
      expect(failures.single.context, contains('preferences'));
    });
  });

  test('the ids are valid for their platforms', () {
    // Android packages and D-Bus names forbid '-'; Apple bundle ids forbid '_'.
    expect(
      AppIds.current,
      matches(RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$')),
    );
    expect(AppIds.apple, matches(RegExp(r'^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')));
    expect(AppIds.apple.replaceAll('-', '_'), AppIds.current);
    expect(AppIds.legacyLinux, isNot(contains(AppIds.current)));
    expect(AppIds.legacyMacos, isNot(contains(AppIds.apple)));
  });

  test('the platform projects carry the same ids', () {
    String read(String path) => File(path).readAsStringSync();
    expect(
      read('android/app/build.gradle.kts'),
      contains('applicationId = "${AppIds.current}"'),
    );
    expect(
      read('android/app/build.gradle.kts'),
      contains('namespace = "${AppIds.current}"'),
    );
    expect(
      read('linux/CMakeLists.txt'),
      contains('set(APPLICATION_ID "${AppIds.current}")'),
    );
    // The keyring label must stay the id it was written under.
    expect(
      read('linux/CMakeLists.txt'),
      contains('set(KEYRING_APPLICATION_ID "${AppIds.legacyLinux.last}")'),
    );
    expect(
      File('linux/packaging/${AppIds.current}.desktop').existsSync(),
      isTrue,
    );
    expect(
      read('macos/Runner/Configs/AppInfo.xcconfig'),
      contains('PRODUCT_BUNDLE_IDENTIFIER = ${AppIds.apple}\n'),
    );
    for (final project in ['ios', 'macos']) {
      final ids = RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);')
          .allMatches(read('$project/Runner.xcodeproj/project.pbxproj'))
          .map((m) => m.group(1))
          .toSet();
      expect(ids, {
        AppIds.apple,
        '${AppIds.apple}.RunnerTests',
        if (project == 'ios') '${AppIds.apple}.widget',
      }, reason: project);
    }
  });
}
