import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// What one import found.
class LegacyImportResult {
  const LegacyImportResult({this.downloads = 0, this.snapshots = 0});
  final int downloads;
  final int snapshots;

  bool get isEmpty => downloads == 0 && snapshots == 0;
}

/// The one-shot move of a server's JSON sidecars into Drift (schema v9).
///
/// `<persistentRoot>/<serverId>/metadata.json` becomes rows of `downloads`,
/// `album_snapshots.json` rows of `album_snapshots` / `album_snapshot_tracks`,
/// in one transaction; then each file is renamed to `*.imported` — kept, not
/// deleted, so going back to a build that reads the files is a rename away.
///
/// Idempotent: rows already in the database win (`INSERT OR IGNORE`), so an
/// import that committed but could not rename its files runs again harmlessly
/// on the next launch. Tolerant: a torn, empty or wrongly shaped file imports
/// as nothing (and is still renamed, so it is not parsed on every launch).
abstract final class LegacyDownloadsImport {
  static const metadataFileName = 'metadata.json';
  static const snapshotsFileName = 'album_snapshots.json';
  static const importedSuffix = '.imported';

  /// Every name a sidecar of a server directory can have: the live files and
  /// their imported copies. The offline wipes delete them all, so a later
  /// import cannot resurrect what the user cleared.
  static const fileNames = [
    metadataFileName,
    snapshotsFileName,
    '$metadataFileName$importedSuffix',
    '$snapshotsFileName$importedSuffix',
  ];

  /// Imports the sidecars in [dir] (a server's `<persistentRoot>/<serverId>`)
  /// for [serverId]. Does nothing when neither file is there.
  static Future<LegacyImportResult> run(
    LocalMusicDatabase db,
    String serverId,
    Directory dir,
  ) async {
    final metadataFile = File('${dir.path}/$metadataFileName');
    final snapshotsFile = File('${dir.path}/$snapshotsFileName');
    final hasMetadata = await metadataFile.exists();
    final hasSnapshots = await snapshotsFile.exists();
    if (!hasMetadata && !hasSnapshots) return const LegacyImportResult();

    final metadata = hasMetadata
        ? await _readMap(metadataFile)
        : const <String, dynamic>{};
    final snapshots = hasSnapshots
        ? await _readMap(snapshotsFile)
        : const <String, dynamic>{};
    final mtime = hasMetadata
        ? await metadataFile.lastModified()
        : DateTime.now();

    var downloads = 0;
    var albums = 0;
    await db.transaction(() async {
      for (final e in metadata.entries) {
        final row = _downloadRow(serverId, e.key, e.value, mtime);
        if (row == null) continue;
        final inserted = await db
            .into(db.downloads)
            .insertReturningOrNull(row, mode: InsertMode.insertOrIgnore);
        if (inserted != null) downloads++;
      }
      for (final e in snapshots.entries) {
        if (await _importSnapshot(db, serverId, e.key, e.value)) albums++;
      }
    });

    for (final file in [
      if (hasMetadata) metadataFile,
      if (hasSnapshots) snapshotsFile,
    ]) {
      try {
        await file.rename('${file.path}$importedSuffix');
      } catch (e, s) {
        // The rows are in; the next launch imports again and ignores them.
        ErrorReporter.report(
          e,
          s,
          source: 'downloads',
          context: 'renaming ${file.path} after the import',
        );
      }
    }
    return LegacyImportResult(downloads: downloads, snapshots: albums);
  }

  static Future<Map<String, dynamic>> _readMap(File file) async {
    try {
      final raw = await file.readAsString();
      if (raw.isEmpty) return const {};
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      // A torn write or a hand edit: the worst case is a Downloads page with
      // fewer entries, never a failure to start.
      return const {};
    }
  }

  /// One `metadata.json` entry as a row, with the old loader's key repair
  /// (`Id` → `id` …, from an early schema). Mid-download markers and entries
  /// with no track are skipped.
  static DownloadsCompanion? _downloadRow(
    String serverId,
    String itemId,
    Object? value,
    DateTime downloadedAt,
  ) {
    if (value is! Map<String, dynamic>) return null;
    final track = value['track'];
    if (track is! Map<String, dynamic>) return null;
    final info = value['info'] is Map<String, dynamic>
        ? value['info'] as Map<String, dynamic>
        : const <String, dynamic>{};
    if (info['temporary'] == true) return null;
    final t = Map<String, dynamic>.from(track);
    void repair(String to, String from) {
      if (t[to] == null && t[from] != null) t[to] = t[from];
    }

    repair('id', 'Id');
    repair('name', 'Name');
    repair('indexNumber', 'IndexNumber');
    repair('parentIndexNumber', 'ParentIndexNumber');
    if (t['type'] == null && t['Type'] != null) {
      t['type'] = t['Type'].toString().toLowerCase();
    }
    final format = info['format'] is String ? info['format'] as String : 'mp3';
    final ext = info['extension'] is String
        ? info['extension'] as String
        : format.toLowerCase();
    return DownloadsCompanion.insert(
      serverId: serverId,
      itemId: itemId,
      trackJson: jsonEncode(t),
      albumId: Value(t['albumId'] is String ? t['albumId'] as String : null),
      format: format,
      ext: ext,
      bitrate: Value(info['bitrate'] is int ? info['bitrate'] as int : null),
      qualityLabel: Value(
        info['qualityLabel'] is String ? info['qualityLabel'] as String : null,
      ),
      codec: Value(info['codec'] is String ? info['codec'] as String : null),
      size: Value(t['size'] is int ? t['size'] as int : null),
      downloadedAt: downloadedAt,
    );
  }

  static Future<bool> _importSnapshot(
    LocalMusicDatabase db,
    String serverId,
    String albumId,
    Object? value,
  ) async {
    if (value is! Map<String, dynamic>) return false;
    final album = value['album'];
    final tracks = value['tracks'];
    if (album is! Map<String, dynamic> || tracks is! List) return false;
    final savedAt = value['savedAt'] is String
        ? DateTime.tryParse(value['savedAt'] as String)
        : null;
    final inserted = await db
        .into(db.albumSnapshots)
        .insertReturningOrNull(
          AlbumSnapshotsCompanion.insert(
            serverId: serverId,
            albumId: albumId,
            kind: album['type'] is String ? album['type'] as String : 'album',
            entityJson: jsonEncode(album),
            savedAt: savedAt ?? DateTime.now(),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    // Already there: the database's copy wins, tracks included.
    if (inserted == null) return false;
    var position = 0;
    for (final t in tracks) {
      if (t is! Map<String, dynamic>) continue;
      final id = t['id'];
      if (id is! String) continue;
      await db
          .into(db.albumSnapshotTracks)
          .insert(
            AlbumSnapshotTracksCompanion.insert(
              serverId: serverId,
              albumId: albumId,
              position: position++,
              trackId: id,
              trackJson: jsonEncode(t),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    return true;
  }
}
