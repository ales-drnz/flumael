import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The layers of `lib/`, checked on the sources' import lines.
///
/// Only direct imports are checked: `lib/navigation` is the composition
/// layer and knows the pages (`openPage`, `pushAdvancedSettings`), so a
/// widget in `lib/shared` may open a page through it without naming one.
void main() {
  test('lib/shared imports nothing from lib/views', () {
    expect(_violations('lib/shared', const ['views/']), isEmpty);
  });

  test('lib/infrastructure imports nothing from lib/player or lib/views', () {
    expect(
      _violations(
        'lib/infrastructure',
        const ['player/', 'views/'],
        allowed: const {
          // Room mode: `currentServerIdProvider` / `musicServiceProvider`
          // are the library being browsed, which is the room host's while
          // a guest browses it — state owned by `RoomGuest`, which drives
          // the player. Inverting it means a root override of a seam
          // provider in every container (app, shots, tests), and one
          // forgotten override silently browses the own library instead.
          'lib/infrastructure/music_service_controller/providers/'
                  'music_service_provider.dart → '
                  'player/room/room_library.dart':
              'room mode',
          // A download is made at the quality and with the transcoding the user
          // chose under Playback; those are the player's settings (one
          // controller, one prefs list shared with the engine).
          'lib/infrastructure/downloads/download_service.dart → '
                  'player/providers/playback_settings_provider.dart':
              'download quality',
        },
      ),
      isEmpty,
    );
  });

  // The For You engine: layers 2 and 4 are pure Dart, which is what makes the
  // ranking rules testable. The whole folder runs without Riverpod, Drift or
  // Flutter (`foundation` alone, for `@immutable` and `debugPrint`); the pure
  // layers do no I/O either.
  test('the For You engine depends on no framework', () {
    const dir = 'lib/infrastructure/for_you';
    const frameworks = [
      'package:flutter/',
      'package:flutter_riverpod/',
      'package:riverpod',
      'package:hooks_riverpod/',
      'package:drift',
      'package:material_ui/',
      'package:flumael/',
    ];
    const allowedFlumael = [
      'package:flumael/infrastructure/models/',
      'package:flumael/infrastructure/domain/',
      'package:flumael/infrastructure/for_you/',
      'package:flumael/infrastructure/storage/server_storage_paths.dart',
      // The error floor: `foundation` and `server_storage_paths` only.
      'package:flumael/shared/services/error_reporter.dart',
    ];
    const pure = [
      'taste_profile.dart',
      'taste_answers.dart',
      'taste_questions.dart',
      'mix_spec.dart',
      'mix_builder.dart',
      'for_you_feed.dart',
    ];
    final found = <String>[];
    final files = Directory(dir).listSync().whereType<File>().toList();
    expect(files.map((f) => f.uri.pathSegments.last), containsAll(pure));
    for (final f in files) {
      final name = f.uri.pathSegments.last;
      for (final m in _anyImport.allMatches(f.readAsStringSync())) {
        final uri = m.group(1)!;
        final framework =
            frameworks.any(uri.startsWith) &&
            uri != 'package:flutter/foundation.dart' &&
            !allowedFlumael.any(uri.startsWith);
        final io =
            pure.contains(name) &&
            (uri == 'dart:io' ||
                uri == 'package:flumael/shared/services/error_reporter.dart' ||
                uri ==
                    'package:flumael/infrastructure/storage/'
                        'server_storage_paths.dart');
        if (framework || io) found.add('$name → $uri');
      }
    }
    expect(found, isEmpty);
  });
}

final _anyImport = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

final _import = RegExp(
  r'''^\s*(?:import|export)\s+['"]package:flumael/([^'"]+)['"]''',
  multiLine: true,
);

/// `file → imported path` for every Dart source under [dir] (generated parts
/// excluded: they carry no imports of their own) importing a `package:flumael/`
/// path that starts with one of [forbidden], minus [allowed] (`'file → path'`
/// strings, each with its reason beside it). An allowance no import uses is
/// reported too, so it is removed.
List<String> _violations(
  String dir,
  List<String> forbidden, {
  Map<String, String> allowed = const {},
}) {
  final found = <String>[];
  final used = <String>{};
  for (final f in Directory(dir).listSync(recursive: true)) {
    if (f is! File || !f.path.endsWith('.dart')) continue;
    if (f.path.endsWith('.g.dart') || f.path.endsWith('.freezed.dart')) {
      continue;
    }
    for (final m in _import.allMatches(f.readAsStringSync())) {
      final target = m.group(1)!;
      if (!forbidden.any(target.startsWith)) continue;
      final edge = '${f.path} → $target';
      if (allowed.containsKey(edge)) {
        used.add(edge);
      } else {
        found.add(edge);
      }
    }
  }
  for (final edge in allowed.keys) {
    if (!used.contains(edge)) found.add('unused allowance: $edge');
  }
  return found..sort();
}
