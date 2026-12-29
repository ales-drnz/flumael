import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// The application id, and every id this app was published under before.
///
/// One reverse-DNS id everywhere: `io.github.ales_drnz.flumael`. Apple bundle
/// ids allow no `_`, so iOS and macOS spell the same id with `-`. Windows
/// keeps its own identity (the MSIX `AlessandroDiRonza.Flumael`, the
/// notification AppUserModelId/GUID) and is not listed here.
///
/// The ids themselves live in the platform projects
/// (`android/app/build.gradle.kts`, `linux/CMakeLists.txt`,
/// `macos/Runner/Configs/AppInfo.xcconfig` + the two `project.pbxproj`);
/// these constants are what the desktop data move needs to know about them.
abstract final class AppIds {
  /// Android `applicationId` / `namespace`, Linux `APPLICATION_ID`.
  static const current = 'io.github.ales_drnz.flumael';

  /// iOS and macOS `PRODUCT_BUNDLE_IDENTIFIER`.
  static const apple = 'io.github.ales-drnz.flumael';

  /// The ids whose data is moved to [current] on Linux, newest first.
  static const legacyLinux = ['com.alesdrnz.flumael'];

  /// The bundle ids whose data is moved to [apple] on macOS, newest first.
  /// `com.flumael.music` is what the xcconfig had before the Runner target
  /// overrode it with `com.ales.drnz.flumael`.
  static const legacyMacos = ['com.ales.drnz.flumael', 'com.flumael.music'];
}

/// One thing that went wrong during [AppIdMigration.run]. The migration runs
/// before `ErrorReporter.install` (the reporter's own log file lives in the
/// directory being moved), so failures are handed back and reported after.
@immutable
class AppIdMigrationFailure {
  const AppIdMigrationFailure(this.error, this.stack, this.context);

  final Object error;
  final StackTrace stack;
  final String context;
}

/// Runs a command and returns its result; injectable so tests need no
/// `defaults` binary.
typedef ProcessRunner =
    Future<ProcessResult> Function(String executable, List<String> arguments);

/// Moves a desktop install's data from the directories of an old application
/// id to those of the new one, on the first launch under the new id.
///
/// path_provider derives the support and cache directories from the id
/// (`$XDG_DATA_HOME/<id>`, `$XDG_CACHE_HOME/<id>` on Linux;
/// `~/Library/Application Support/<id>`, `~/Library/Caches/<id>` on macOS),
/// and shared_preferences lives inside the support directory on Linux and in
/// the `<id>` defaults domain on macOS. Without this, a new id opens on an
/// empty library: no servers, no downloads, no playlists, no friends.
///
/// It must run before anything asks path_provider for a directory — on Linux
/// asking creates the new support directory, and an existing one reads as
/// "already migrated". In `main()` it is the first thing after the binding.
///
/// Rules:
/// - A new directory that already exists (as a real directory) wins; nothing
///   is moved into it and the old one is left alone. That makes the move
///   idempotent: the second launch finds the new directory and does nothing.
/// - The first existing legacy directory (newest id first) is the source.
/// - `rename` first; across filesystems, a full copy under `<new>.migrating`,
///   renamed into place only when complete, and the old directory deleted
///   only after that.
/// - If the move fails, the new path becomes a **symlink** to the old
///   directory, so this launch still opens the user's data where it is; the
///   next launch sees the link and tries the move again.
/// - Every failure is returned, never thrown: the app starts with whatever
///   exists.
abstract final class AppIdMigration {
  /// Name of the staging directory a cross-filesystem copy is built in.
  static const stagingSuffix = '.migrating';

  /// Runs the migration for the current platform. Linux and macOS only;
  /// elsewhere the id change cannot be bridged (a new Android/iOS id is a new
  /// app with its own sandbox) or did not happen (Windows).
  static Future<List<AppIdMigrationFailure>> runForPlatform() async {
    final env = Platform.environment;
    final home = env['HOME'];
    if (home == null || home.isEmpty) return const [];
    if (Platform.isLinux) {
      return run(
        layout: DesktopDataLayout.linux(home: home, environment: env),
        current: AppIds.current,
        legacy: AppIds.legacyLinux,
      );
    }
    if (Platform.isMacOS) {
      return run(
        layout: DesktopDataLayout.macos(home: home),
        current: AppIds.apple,
        legacy: AppIds.legacyMacos,
        runProcess: Process.run,
      );
    }
    return const [];
  }

  /// The migration itself, with every location injectable.
  ///
  /// [runProcess] is only used for a layout with `defaultsDomains` (macOS).
  static Future<List<AppIdMigrationFailure>> run({
    required DesktopDataLayout layout,
    required String current,
    required List<String> legacy,
    ProcessRunner? runProcess,
    DirectoryOps ops = const DirectoryOps(),
  }) async {
    final failures = <AppIdMigrationFailure>[];
    for (final root in layout.roots) {
      await _migrateDirectory(
        ops: ops,
        to: p.join(root, current),
        legacy: [for (final id in legacy) p.join(root, id)],
        failures: failures,
      );
    }
    if (layout.defaultsDomains && runProcess != null) {
      await _migrateDefaults(
        current: current,
        legacy: legacy,
        runProcess: runProcess,
        failures: failures,
      );
    }
    return failures;
  }

  static Future<void> _migrateDirectory({
    required DirectoryOps ops,
    required String to,
    required List<String> legacy,
    required List<AppIdMigrationFailure> failures,
  }) async {
    String? from;
    final bool isLink;
    try {
      final type = FileSystemEntity.typeSync(to, followLinks: false);
      isLink = type == FileSystemEntityType.link;
      if (isLink) {
        // A link left by a failed move: retry it, but only from the place it
        // points to and only if that is one of ours.
        final target = p.normalize(
          p.join(p.dirname(to), Link(to).targetSync()),
        );
        if (!Directory(target).existsSync()) {
          // Dangling (the old directory went away): path_provider could not
          // create the directory through it.
          await Link(to).delete();
          return;
        }
        if (legacy.map(p.normalize).contains(target)) from = target;
      } else if (type != FileSystemEntityType.notFound) {
        return; // Already there: migrated, or a fresh install.
      } else {
        for (final dir in legacy) {
          if (FileSystemEntity.typeSync(dir, followLinks: false) ==
              FileSystemEntityType.directory) {
            from = dir;
            break;
          }
        }
      }
    } catch (e, s) {
      failures.add(AppIdMigrationFailure(e, s, 'inspecting $to'));
      return;
    }
    if (from == null) return;

    try {
      await _moveDirectory(ops: ops, from: from, to: to, replacingLink: isLink);
    } catch (e, s) {
      failures.add(AppIdMigrationFailure(e, s, 'moving $from to $to'));
      // Keep the data reachable for this launch: the new path points at the
      // old directory, and the next launch retries the move.
      try {
        if (FileSystemEntity.typeSync(to, followLinks: false) ==
            FileSystemEntityType.notFound) {
          await Directory(p.dirname(to)).create(recursive: true);
          await Link(to).create(from);
        }
      } catch (e, s) {
        failures.add(AppIdMigrationFailure(e, s, 'linking $to to $from'));
      }
    }
  }

  static Future<void> _moveDirectory({
    required DirectoryOps ops,
    required String from,
    required String to,
    required bool replacingLink,
  }) async {
    await Directory(p.dirname(to)).create(recursive: true);

    // Same filesystem: one atomic rename.
    if (replacingLink) await Link(to).delete();
    try {
      await ops.rename(from, to);
      return;
    } on FileSystemException {
      if (replacingLink) await Link(to).create(from);
    }

    // Across filesystems: build a complete copy beside the target, then put
    // it in place with one rename.
    final staging = '$to$stagingSuffix';
    if (FileSystemEntity.typeSync(staging, followLinks: false) !=
        FileSystemEntityType.notFound) {
      await Directory(staging).delete(recursive: true);
    }
    try {
      await ops.copy(from, staging);
      if (replacingLink) await Link(to).delete();
      try {
        await ops.rename(staging, to);
      } catch (_) {
        if (replacingLink) await Link(to).create(from);
        rethrow;
      }
    } catch (_) {
      try {
        if (Directory(staging).existsSync()) {
          await Directory(staging).delete(recursive: true);
        }
      } catch (_) {
        // Best effort: a stray staging directory is never read.
      }
      rethrow;
    }

    // The copy is complete and in place; only now does the old one go. A
    // failure here leaves a duplicate, never a loss — and must not undo the
    // move, so it is swallowed (the new directory is the one in use now).
    try {
      await Directory(from).delete(recursive: true);
    } catch (_) {
      // The old copy stays; it is no longer read.
    }
  }

  /// Copies [from] into [to] (created), keeping symlinks as symlinks.
  @visibleForTesting
  static Future<void> copyTree(Directory from, Directory to) async {
    await to.create(recursive: true);
    await for (final entity in from.list(followLinks: false)) {
      final target = p.join(to.path, p.basename(entity.path));
      if (entity is Link) {
        await Link(target).create(await entity.target());
      } else if (entity is Directory) {
        await copyTree(entity, Directory(target));
      } else if (entity is File) {
        await entity.copy(target);
      }
    }
  }

  /// macOS: shared_preferences is the app's defaults domain. `defaults`
  /// goes through cfprefsd, which caches domains — copying the plist file
  /// by hand is not reliably seen. The new domain is only written when it
  /// holds no `flutter.` key yet (the system may have created it with its
  /// own window keys before Dart runs); the old domain is left in place.
  static Future<void> _migrateDefaults({
    required String current,
    required List<String> legacy,
    required ProcessRunner runProcess,
    required List<AppIdMigrationFailure> failures,
  }) async {
    try {
      final now = await runProcess('defaults', ['export', current, '-']);
      if (now.exitCode == 0 && '${now.stdout}'.contains('<key>flutter.')) {
        return;
      }
      for (final id in legacy) {
        final old = await runProcess('defaults', ['export', id, '-']);
        if (old.exitCode != 0 || !'${old.stdout}'.contains('<key>flutter.')) {
          continue;
        }
        final tmp = await Directory.systemTemp.createTemp('flumael-defaults');
        try {
          final plist = File(p.join(tmp.path, 'prefs.plist'));
          await plist.writeAsString('${old.stdout}');
          final imported = await runProcess('defaults', [
            'import',
            current,
            plist.path,
          ]);
          if (imported.exitCode != 0) {
            throw ProcessException(
              'defaults',
              ['import', current],
              '${imported.stderr}',
              imported.exitCode,
            );
          }
        } finally {
          try {
            await tmp.delete(recursive: true);
          } catch (_) {
            // Best effort: a temp file.
          }
        }
        return;
      }
    } catch (e, s) {
      failures.add(
        AppIdMigrationFailure(e, s, 'copying the preferences to $current'),
      );
    }
  }
}

/// Where a desktop platform keeps an application's per-id directories.
@immutable
class DesktopDataLayout {
  const DesktopDataLayout({required this.roots, this.defaultsDomains = false});

  /// Linux: `$XDG_DATA_HOME` (support, with `shared_preferences.json`
  /// inside) and `$XDG_CACHE_HOME`, as path_provider_linux resolves them.
  factory DesktopDataLayout.linux({
    required String home,
    Map<String, String> environment = const {},
  }) {
    String xdg(String name, String fallback) {
      final value = environment[name];
      return value != null && p.isAbsolute(value)
          ? value
          : p.join(home, fallback);
    }

    return DesktopDataLayout(
      roots: [
        xdg('XDG_DATA_HOME', '.local/share'),
        xdg('XDG_CACHE_HOME', '.cache'),
      ],
    );
  }

  /// macOS (not sandboxed): Application Support and Caches, each with a
  /// bundle-id subdirectory (path_provider_foundation appends it), plus the
  /// bundle id's defaults domain.
  factory DesktopDataLayout.macos({required String home}) => DesktopDataLayout(
    roots: [
      p.join(home, 'Library', 'Application Support'),
      p.join(home, 'Library', 'Caches'),
    ],
    defaultsDomains: true,
  );

  /// Parent directories holding one `<id>` directory each.
  final List<String> roots;

  /// Whether the preferences are a `defaults` domain named after the id.
  final bool defaultsDomains;
}

/// The two filesystem steps of a move, injectable so tests can make a rename
/// fail the way it does across filesystems, or a copy fail half way.
class DirectoryOps {
  const DirectoryOps();

  Future<void> rename(String from, String to) => Directory(from).rename(to);

  Future<void> copy(String from, String to) =>
      AppIdMigration.copyTree(Directory(from), Directory(to));
}
