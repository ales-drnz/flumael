import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'downloads_providers.g.dart';

/// Every snapshot on the device — albums, and the playlists and mixes that
/// were downloaded as a whole — in no particular order. The Downloads
/// page splits them by the snapshot entity's type.
@riverpod
Future<List<AlbumSnapshot>> downloadedAlbums(Ref ref) async {
  // Refresh when an album is added or removed — not on download progress,
  // which would re-read the snapshot store on every chunk.
  ref.watch(downloadServiceProvider.select((s) => s.contentRevision));
  return ref.read(downloadServiceProvider.notifier).getAllAlbumSnapshots();
}

/// Snapshot for a specific album. Null when no snapshot was saved (e.g. the
/// album was never downloaded). The album's page renders every track from it,
/// greying out the ones whose files are missing.
@riverpod
Future<AlbumSnapshot?> downloadedAlbum(Ref ref, String albumId) async {
  ref.watch(downloadServiceProvider.select((s) => s.contentRevision));
  return ref.read(downloadServiceProvider.notifier).getAlbumSnapshot(albumId);
}

/// Every downloaded track on this server, from the download index — the
/// Downloads page's Songs tab. Singles, an artist's tracks and
/// auto-downloads belong to no downloaded album or playlist, and this is
/// the only place they can be found from.
@riverpod
List<MediaEntity> downloadedTracks(Ref ref) {
  ref.watch(downloadServiceProvider.select((s) => s.contentRevision));
  return ref.read(downloadServiceProvider.notifier).downloadedTracksSync();
}
