import 'dart:io';

import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/database_location.dart';
import 'package:flumael/infrastructure/storage/app_secure_storage.dart';
import 'package:flumael/infrastructure/storage/secure_credential_store.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/player/audio/services/home_widget.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Erases everything the app keeps on this device and starts it again as new.
/// Given by `main`, which alone can close what is open.
final eraseLocalDataProvider = Provider<Future<void> Function()>(
  (ref) => throw UnimplementedError('overridden in main'),
);

/// All the app keeps on this device.
abstract final class LocalData {
  /// Deletes it: the servers' secrets, the files, the database, the settings.
  /// Nothing of it may be open. What belongs to the user, a server's music or
  /// the files of their folders, is not kept here and is never touched.
  ///
  /// The settings go last: they name the servers, so an erasing that was cut
  /// short can be asked for again. Answers whether all of it is gone.
  static Future<bool> erase(
    SharedPreferences prefs, {
    required Iterable<String> serverIds,
    FlutterSecureStorage storage = appSecureStorage,
  }) async {
    final failures = <Object>[];
    // By name, never `deleteAll`: on macOS the login keychain is shared.
    for (final key in [
      for (final id in serverIds) ...SecureCredentialStore.keysOf(id),
      RoomIdentity.storageKey,
      DiscordAccount.storageKey,
    ]) {
      try {
        await storage.delete(key: key);
      } catch (e) {
        failures.add(e);
      }
    }
    try {
      await HomeWidget.forget();
    } catch (e) {
      failures.add(e);
    }
    ArtworkCacheService.forgetMissing();
    await ErrorReporter.clear();
    failures.addAll(await ServerStoragePaths.deleteAll());
    await _deleteOldDatabase(failures);
    await prefs.clear();
    // After the log was deleted, so that it says what is left.
    for (final e in failures) {
      ErrorReporter.report(e, null, source: 'storage', context: 'erasing all');
    }
    return failures.isEmpty;
  }

  /// One left where the first versions kept it would be taken up again.
  static Future<void> _deleteOldDatabase(List<Object> failures) async {
    final Directory old;
    try {
      old = await getApplicationDocumentsDirectory();
    } catch (_) {
      // Best effort: no such directory here, so nothing in it.
      return;
    }
    for (final suffix in ['', ...DatabaseLocation.siblingSuffixes]) {
      final file = File(
        p.join(old.path, '${DatabaseLocation.fileName}$suffix'),
      );
      try {
        if (await file.exists()) await file.delete();
      } on FileSystemException catch (e) {
        failures.add(e);
      }
    }
  }
}
