import 'dart:io';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'offline_songs_controller.g.dart';

/// Per-server view of downloaded songs grouped by artist → album.
///
/// The controller is a family keyed by serverId so the storage settings
/// page can show one server's downloads at a time (current OR any other
/// registered server). Switching the family key gives a fresh load
/// from that server's rows of the `downloads` table — Riverpod caches
/// each per-server result independently so navigating back and forth
/// between server tiles in the picker is instant after the first load.
@Riverpod(keepAlive: true)
class OfflineSongsController extends _$OfflineSongsController {
  @override
  Future<List<ArtistGroup>> build(String serverId) async {
    return _loadOfflineTracks(serverId);
  }

  Future<List<ArtistGroup>> _loadOfflineTracks(String serverId) async {
    final downloadService = ref.read(downloadServiceProvider.notifier);
    final tracks = await downloadService.getAllOfflineTracksForServer(serverId);
    debugPrint(
      'OfflineSongsController[$serverId]: loaded ${tracks.length} tracks',
    );

    // Resolve each track's on-disk size in parallel. The cached path
    // resolver in ServerStoragePaths means the per-shard syscall cost
    // is paid at most once per shard prefix.
    final sizes = await Future.wait(
      tracks.map((t) async {
        try {
          final ext = t.format ?? 'mp3';
          final path = await ServerStoragePaths.songPath(
            serverId,
            t.metadata.id,
            ext,
          );
          final file = File(path);
          if (await file.exists()) {
            return await file.length();
          }
        } catch (_) {
          // Per-file errors shouldn't block the whole page from loading.
        }
        return 0;
      }),
    );

    // Grouping: artistName -> {albumKey -> List<OfflineTrack>}
    final Map<String, Map<String, List<OfflineTrack>>> grouped = {};
    final Map<String, String> artistNameMap = {};
    final Map<String, String> albumNameMap = {};

    for (var i = 0; i < tracks.length; i++) {
      final offlineTrackItem = tracks[i];
      final track = offlineTrackItem.metadata;
      final artistName = track.artist ?? 'Unknown Artist';
      final albumName = track.album ?? 'Unknown Album';

      // Use artistName instead of artistId to avoid splitting albums
      // when track-level artist IDs differ for features or collaborations.
      final artistKey = artistName;
      final albumKey = track.albumId ?? albumName;

      artistNameMap[artistKey] = artistName;
      albumNameMap[albumKey] = albumName;

      final offlineTrack = OfflineTrack(
        metadata: track,
        sizeBytes: sizes[i],
        format: offlineTrackItem.format,
        bitrate: offlineTrackItem.bitrate,
        qualityLabel: offlineTrackItem.qualityLabel,
      );

      grouped.putIfAbsent(artistKey, () => {});
      grouped[artistKey]!.putIfAbsent(albumKey, () => []);
      grouped[artistKey]![albumKey]!.add(offlineTrack);
    }

    final artistGroups = grouped.entries.map((artistEntry) {
      final artistKey = artistEntry.key;
      final albumGroups = artistEntry.value.entries.map((albumEntry) {
        final albumKey = albumEntry.key;
        final tracksList = albumEntry.value;
        tracksList.sort(
          (a, b) => (a.metadata.indexNumber ?? 0).compareTo(
            b.metadata.indexNumber ?? 0,
          ),
        );

        return AlbumGroup(
          name: albumNameMap[albumKey] ?? 'Unknown Album',
          id: albumKey,
          tracks: tracksList,
        );
      }).toList();

      albumGroups.sort((a, b) => a.name.compareTo(b.name));
      return ArtistGroup(
        name: artistNameMap[artistKey] ?? 'Unknown Artist',
        albums: albumGroups,
      );
    }).toList();

    artistGroups.sort((a, b) => a.name.compareTo(b.name));
    return artistGroups;
  }

  Future<void> deleteTrack(String trackId) async {
    // Optimistic update on the per-server state.
    final previousState = state.value;
    if (previousState != null) {
      final newState = <ArtistGroup>[];
      for (final artist in previousState) {
        final newAlbums = <AlbumGroup>[];
        for (final album in artist.albums) {
          final newTracks = album.tracks
              .where((t) => t.metadata.id != trackId)
              .toList();
          if (newTracks.isNotEmpty) {
            newAlbums.add(
              AlbumGroup(name: album.name, id: album.id, tracks: newTracks),
            );
          }
        }
        if (newAlbums.isNotEmpty) {
          newState.add(ArtistGroup(name: artist.name, albums: newAlbums));
        }
      }
      state = AsyncData(newState);
    }

    await _delete([trackId]);
  }

  /// One the system holds stays, and is shown again.
  Future<void> _delete(Iterable<String> trackIds) async {
    final downloads = ref.read(downloadServiceProvider.notifier);
    var held = false;
    for (final id in trackIds) {
      try {
        await downloads.deleteTrackForServer(serverId, id);
      } catch (e, s) {
        held = true;
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'downloads',
          key: 'delete',
          context: 'deleting a downloaded song',
        );
      }
    }
    if (held && ref.mounted) ref.invalidateSelf();
  }

  Future<void> deleteAlbum(AlbumGroup album) async {
    final previousState = state.value;
    if (previousState != null) {
      final newState = <ArtistGroup>[];
      for (final artist in previousState) {
        final newAlbums = artist.albums.where((a) => a.id != album.id).toList();
        if (newAlbums.isNotEmpty) {
          newState.add(ArtistGroup(name: artist.name, albums: newAlbums));
        }
      }
      state = AsyncData(newState);
    }

    await _delete([for (final t in album.tracks) t.metadata.id]);
  }
}
