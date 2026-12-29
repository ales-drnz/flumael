import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/download_index.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_extractor.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// The covers kept beside the downloads: one file per album, which every
/// track of it shares (the same promotion `toArtworkRef` does).
class OfflineCovers {
  OfflineCovers(this._index, {required String? Function() activeServerId})
    : _activeServerId = activeServerId;

  final DownloadIndex _index;
  final String? Function() _activeServerId;

  /// Copies the album cover of [track] into the store of [serverId], once
  /// per album. Goes through [ArtworkCacheService] rather than fetching
  /// bytes itself, so it shares the in-app cache's single-flight, transcode
  /// (a 512 px JPEG, whatever the source shipped) and negative cache — and a
  /// cover already on screen costs no request at all.
  Future<void> save(
    String serverId,
    MediaEntity track,
    MusicService service,
  ) async {
    if (_index.isPurged(serverId)) return;
    final key = track.albumId ?? track.id;
    try {
      final target = File(
        await ServerStoragePaths.offlineCoverPath(serverId, key),
      );
      if (await target.exists()) return;
      final cached = await ArtworkCacheService.getOrFetch(
        service: service,
        serverId: serverId,
        itemId: key,
        // A download is a deliberate action; a stale "no artwork" memo from
        // a list scroll shouldn't leave the album coverless offline.
        skipNegativeCache: true,
      );
      if (cached == null) return;
      await _writeAtomically(target, await File(cached).readAsBytes());
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'saving offline cover for ${track.id}',
      );
    }
  }

  int _tmpCounter = 0;

  Future<void> _writeAtomically(File target, Uint8List bytes) async {
    // A per-call suffix: two tracks of one album finishing together must
    // not contend for a single temp file.
    final tmp = File('${target.path}.${_tmpCounter++}.tmp');
    await tmp.parent.create(recursive: true);
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(target.path);
  }

  /// The file of downloaded track [trackId]'s cover (active server), when
  /// there is one. Call after [read], which fills the store from an older
  /// download's embedded cover.
  Future<String?> pathFor(String trackId) async {
    final serverId = _activeServerId();
    if (serverId == null) return null;
    if (!_index.isLoaded) await _index.load();
    return ServerStoragePaths.existingOfflineCoverPath(
      serverId,
      _index[trackId]?.coverKey ?? trackId,
    );
  }

  /// The cover of downloaded track [trackId] on the active server, or null.
  ///
  /// Reads the store first. A download older than the store has its cover
  /// embedded in the file instead; that is read once and copied into the
  /// store, so the file is parsed at most once per album.
  Future<Uint8List?> read(String trackId) async {
    try {
      final serverId = _activeServerId();
      if (serverId == null) return null;
      if (!_index.isLoaded) await _index.load();
      final entry = _index[trackId];

      final cover = File(
        await ServerStoragePaths.offlineCoverPath(
          serverId,
          entry?.coverKey ?? trackId,
        ),
      );
      if (await cover.exists()) return await cover.readAsBytes();

      final audio = await ServerStoragePaths.songPath(
        serverId,
        trackId,
        entry?.ext ?? 'mp3',
      );
      if (!await File(audio).exists()) return null;
      final embedded = await ArtworkExtractor.fromLocalFile(audio);
      if (embedded == null || embedded.isEmpty) return null;
      if (!_index.isPurged(serverId)) await _writeAtomically(cover, embedded);
      return embedded;
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'downloads',
        context: 'reading offline cover for $trackId',
      );
      return null;
    }
  }

  /// Deletes the cover [coverKey] of [serverId] unless a download of that
  /// server (the one just removed already gone) still uses it.
  Future<void> deleteIfOrphaned(String serverId, String coverKey) async {
    try {
      if (await _index.usesCover(serverId, coverKey)) return;
    } catch (_) {
      // Unknown: keep the cover. A wipe of the server's offline data removes
      // it later; deleting one still in use would not come back.
      return;
    }
    try {
      final cover = File(
        await ServerStoragePaths.offlineCoverPath(serverId, coverKey),
      );
      if (await cover.exists()) await cover.delete();
    } catch (_) {
      // Orphaned covers are small and a later wipe of the server's offline
      // data removes them; failing to delete one early is not worth a report.
    }
  }
}
