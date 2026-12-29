import 'dart:io';

import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flutter_test/flutter_test.dart';

/// The arguments of every call of [name] in [source].
Iterable<String> _calls(String source, String name) sync* {
  for (final m in RegExp('\\b${RegExp.escape(name)}\\(').allMatches(source)) {
    var depth = 1;
    var i = m.end;
    while (i < source.length && depth > 0) {
      if (source[i] == '(') depth++;
      if (source[i] == ')') depth--;
      i++;
    }
    yield source.substring(m.end, i - 1);
  }
}

void main() {
  test('every cover that is not in a row has the same corner', () {
    for (final side in [96.0, 148.0, 224.0, 320.0, 600.0]) {
      expect(artworkBorderRadius(side), FlumaelShape.cover);
    }
  });

  test('a small cover is never rounder than a larger one', () {
    var last = 0.0;
    for (var side = 12.0; side < 400; side += 4) {
      final corner = artworkBorderRadius(side);
      expect(corner, greaterThanOrEqualTo(last));
      expect(corner, lessThan(side / 2));
      last = corner;
    }
  });

  test('no screen gives a cover a corner of its own', () {
    final own = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final source = f.readAsStringSync();
      for (final (name, argument) in [
        ('CommonImage', 'borderRadius'),
        ('ArtworkImage', 'borderRadius'),
        ('TrackCover', 'radius'),
        ('TrackCover.playing', 'radius'),
        ('PlayingCover', 'radius'),
        ('FriendCover', 'radius'),
        ('LoadingCover', 'radius'),
      ]) {
        for (final call in _calls(source, name)) {
          final value = RegExp(
            '\\b$argument:\\s*([^,]+),',
          ).firstMatch(call)?.group(1);
          if (value == null) continue;
          final literal =
              RegExp(r'FlumaelShape\.(?!cover\b)').hasMatch(value) ||
              RegExp(r'^[1-9]').hasMatch(value);
          if (literal) own.add('${f.path}: $name($argument: $value)');
        }
      }
    }
    expect(own, isEmpty);
  });
}
