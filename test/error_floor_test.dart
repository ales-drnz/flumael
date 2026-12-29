import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The error floor: a `catch` whose only signal is `debugPrint` produces
/// nothing in a release build, where `debugPrint` is a no-op. Every such block
/// reports through `ErrorReporter.report` / `ErrorReporter.reportOnce`, or says
/// nothing at all (`catch (_) {}` with a comment saying why).
///
/// Checked on the sources: every `catch (...) { … }` block under `lib/`
/// (generated parts and comment lines excluded) that mentions `debugPrint`
/// must also mention `ErrorReporter.report`. A block that truly needs a
/// debug-only line goes in [_allowed] with its reason; an allowance no block
/// needs any more fails too.
void main() {
  test('no catch block in lib/ reports only through debugPrint', () {
    final found = <String>[];
    final used = <String>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('.g.dart') || f.path.endsWith('.freezed.dart')) {
        continue;
      }
      for (final block in catchBlocks(f.readAsStringSync())) {
        if (!block.body.contains('debugPrint')) continue;
        if (block.body.contains('ErrorReporter.report')) continue;
        final id = '${f.path}:${block.line}';
        final allowance = _allowed.keys.where(id.startsWith).firstOrNull;
        if (allowance != null) {
          used.add(allowance);
          continue;
        }
        found.add(id);
      }
    }
    expect(found, isEmpty, reason: 'catch blocks with only debugPrint');
    expect(
      _allowed.keys.where((k) => !used.contains(k)),
      isEmpty,
      reason: 'allowances no catch block uses',
    );
  });

  test('the scan finds what it looks for', () {
    const src = '''
void f() {
  try {
    a();
  } on FooException catch (e) {
    debugPrint('x \$e');
  } catch (e, s) {
    if (e is Bar) { debugPrint('y'); }
    ErrorReporter.report(e, s);
  }
  /// A doc comment: catch (e) { debugPrint(e) }
}
''';
    final blocks = catchBlocks(src);
    expect(blocks, hasLength(2));
    expect(blocks[0].line, 4);
    expect(blocks[0].body, contains('debugPrint'));
    expect(blocks[1].body, contains('ErrorReporter.report'));
  });
}

/// `file path:` → reason, for a catch block that keeps a debug-only line.
/// A key matches every catch block of that file.
const Map<String, String> _allowed = {};

final _catch = RegExp(r'\bcatch\s*\([^)]*\)\s*\{');

/// The body and the 1-based line of every `catch` block in [source], with
/// `//` comment lines blanked first (doc comments quote the bad pattern).
List<({int line, String body})> catchBlocks(String source) {
  final code = source
      .split('\n')
      .map((l) => l.trimLeft().startsWith('//') ? '' : l)
      .join('\n');
  final out = <({int line, String body})>[];
  for (final m in _catch.allMatches(code)) {
    var depth = 1;
    var i = m.end;
    while (depth > 0 && i < code.length) {
      final c = code[i];
      if (c == '{') depth++;
      if (c == '}') depth--;
      i++;
    }
    out.add((
      line: '\n'.allMatches(code.substring(0, m.start)).length + 1,
      body: code.substring(m.end, i - 1),
    ));
  }
  return out;
}
