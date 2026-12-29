// An in-memory `LocalMusicDatabase` for suites that build the real
// `DownloadService` (or anything else reading `localMusicDatabaseProvider`):
// left unoverridden, the provider opens the on-disk file through
// drift_flutter.

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// A fresh in-memory database, closed when the current test ends.
LocalMusicDatabase memoryDatabase() {
  // Several suites hold more than one at a time (an old container's and a
  // new one's); each is its own in-memory database, nothing is shared.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}
