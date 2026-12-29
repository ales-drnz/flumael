// The database moved out of the documents directory (`~/Documenti` here,
// OneDrive's Documents on Windows) into application support. The move runs
// before the database opens and must never lose the old file.

import 'dart:io';

import 'package:flumael/infrastructure/servers/shared/database/database_location.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late Directory docs;
  late Directory support;

  setUp(() {
    ErrorReporter.resetForTest();
    root = Directory.systemTemp.createTempSync('flumael_db_location_');
    docs = Directory(p.join(root.path, 'Documenti'))..createSync();
    // Not created: the first launch after the update may find no support
    // directory at all.
    support = Directory(p.join(root.path, 'support', 'com.flumael'));
  });

  tearDown(() {
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });

  File inDocs(String suffix) =>
      File(p.join(docs.path, '${DatabaseLocation.fileName}$suffix'));
  File inSupport(String suffix) =>
      File(p.join(support.path, '${DatabaseLocation.fileName}$suffix'));

  test('a fresh install opens in support and touches nothing', () async {
    final path = await DatabaseLocation.resolve(
      support: () async => support,
      legacy: () async => docs,
    );
    expect(path, inSupport('').path);
    expect(docs.listSync(), isEmpty);
  });

  test('the old database moves with its WAL, shm and journal', () async {
    inDocs('').writeAsStringSync('main');
    inDocs('-wal').writeAsStringSync('wal');
    inDocs('-shm').writeAsStringSync('shm');
    inDocs('-journal').writeAsStringSync('journal');

    final path = await DatabaseLocation.resolve(
      support: () async => support,
      legacy: () async => docs,
    );

    expect(path, inSupport('').path);
    for (final (suffix, body) in [
      ('', 'main'),
      ('-wal', 'wal'),
      ('-shm', 'shm'),
      ('-journal', 'journal'),
    ]) {
      expect(inSupport(suffix).readAsStringSync(), body);
      expect(inDocs(suffix).existsSync(), isFalse);
    }
    expect(ErrorReporter.recent, isEmpty);
  });

  test('when both exist the new one wins and the old is left alone', () async {
    support.createSync(recursive: true);
    inSupport('').writeAsStringSync('new');
    inDocs('').writeAsStringSync('old');
    inDocs('-wal').writeAsStringSync('old wal');

    final path = await DatabaseLocation.resolve(
      support: () async => support,
      legacy: () async => docs,
    );

    expect(path, inSupport('').path);
    expect(inSupport('').readAsStringSync(), 'new');
    expect(inSupport('-wal').existsSync(), isFalse);
    expect(inDocs('').readAsStringSync(), 'old');
    expect(inDocs('-wal').readAsStringSync(), 'old wal');
  });

  test('a second launch does nothing more', () async {
    inDocs('').writeAsStringSync('main');
    await DatabaseLocation.relocate(from: docs, to: support);
    final again = await DatabaseLocation.relocate(from: docs, to: support);
    expect(again, inSupport('').path);
    expect(inSupport('').readAsStringSync(), 'main');
  });

  test('a failed move opens the old file where it is, siblings put back, '
      'and reports', () async {
    inDocs('').writeAsStringSync('main');
    inDocs('-wal').writeAsStringSync('wal');
    // The target name is taken by a directory: neither rename nor copy can
    // put a file there, after the WAL has already moved.
    support.createSync(recursive: true);
    Directory(inSupport('').path).createSync();
    // …but then "new file present" must not count a directory.
    final path = await DatabaseLocation.relocate(from: docs, to: support);

    expect(path, inDocs('').path);
    expect(inDocs('').readAsStringSync(), 'main');
    expect(inDocs('-wal').readAsStringSync(), 'wal');
    expect(inSupport('-wal').existsSync(), isFalse);
    expect(ErrorReporter.recent.map((r) => r.source), contains('database'));
  });

  test('no documents directory on this platform is not an error', () async {
    final path = await DatabaseLocation.resolve(
      support: () async => support,
      legacy: () async => throw UnsupportedError('no documents'),
    );
    expect(path, inSupport('').path);
    expect(ErrorReporter.recent, isEmpty);
  });

  test('the same directory for both is a no-op', () async {
    inDocs('').writeAsStringSync('main');
    final path = await DatabaseLocation.relocate(from: docs, to: docs);
    expect(path, inDocs('').path);
    expect(inDocs('').readAsStringSync(), 'main');
  });
}
