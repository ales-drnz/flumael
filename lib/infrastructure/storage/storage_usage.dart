import 'dart:io';
import 'dart:isolate';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_limit.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Some files: what they take, and how many they are.
typedef FilesUsage = ({int bytes, int count});

const FilesUsage _none = (bytes: 0, count: 0);

/// What one server's music takes on this device.
@immutable
class ServerUsage {
  const ServerUsage({
    required this.serverId,
    this.asked = _none,
    this.automatic = _none,
    this.covers = _none,
  });

  final String serverId;

  /// The songs the user asked for, and those the app saved by itself.
  final FilesUsage asked;
  final FilesUsage automatic;

  /// A cover kept large as well is one, with the bytes of both.
  final FilesUsage covers;
}

/// What the app keeps on this device, in bytes.
@immutable
class StorageUsage {
  const StorageUsage({this.servers = const [], this.coversKnown = true});

  /// Those with something here, the one with the most songs first.
  final List<ServerUsage> servers;

  /// False while the covers are being measured: theirs are zeros until then.
  /// The songs are known at once.
  final bool coversKnown;

  int get asked => servers.fold(0, (sum, s) => sum + s.asked.bytes);
  int get automatic => servers.fold(0, (sum, s) => sum + s.automatic.bytes);
  int get covers => servers.fold(0, (sum, s) => sum + s.covers.bytes);
}

/// The downloads as the index has them, read again as they change.
final downloadUsageProvider = FutureProvider<List<DownloadUsage>>((ref) {
  ref.watch(downloadServiceProvider.select((s) => s.contentRevision));
  return ref.read(downloadServiceProvider.notifier).usage();
});

/// The covers of each server. There is no index of them, so the files are
/// counted, in an isolate, and again only with `CacheController.refresh` or
/// after a clear.
final coversUsageProvider = FutureProvider<Map<String, FilesUsage>>((
  ref,
) async {
  final ids = ref.watch(_serverIdsProvider);
  if (ids.isEmpty) return const {};
  final Directory root;
  try {
    root = await ServerStoragePaths.cacheRoot();
  } catch (_) {
    // A platform without that root has no covers to count.
    return const {};
  }
  return _measureCovers(root.path, ids.split(' '));
});

/// The registered servers, as one string so that it compares by value.
final _serverIdsProvider = Provider<String>(
  (ref) => ref.watch(
    musicServiceControllerProvider.select(
      (s) => [...?s.value?.servers.map((s) => s.id)].join(' '),
    ),
  ),
);

/// What the app takes on this device.
final storageUsageProvider = FutureProvider<StorageUsage>((ref) async {
  final covers = ref.watch(coversUsageProvider).value;
  final downloads = await ref.watch(downloadUsageProvider.future);
  final songs = {for (final d in downloads) d.serverId: d};
  final servers = [
    for (final id in {...songs.keys, ...?covers?.keys})
      ServerUsage(
        serverId: id,
        asked: songs[id]?.asked ?? _none,
        automatic: songs[id]?.automatic ?? _none,
        covers: covers?[id] ?? _none,
      ),
  ];
  int bytes(ServerUsage s) => s.asked.bytes + s.automatic.bytes;
  servers.sort((a, b) => bytes(b).compareTo(bytes(a)));
  return StorageUsage(servers: servers, coversKnown: covers != null);
});

Future<Map<String, FilesUsage>> _measureCovers(String root, List<String> ids) =>
    Isolate.run(() {
      final out = <String, FilesUsage>{};
      for (final id in ids) {
        var bytes = 0;
        var count = 0;
        final dir = Directory('$root/$id');
        if (!dir.existsSync()) continue;
        try {
          for (final file in dir.listSync(
            recursive: true,
            followLinks: false,
          )) {
            if (file is! File) continue;
            final ext = file.path.split('.').last.toLowerCase();
            if (!ArtworkCacheLimit.imageExtensions.contains(ext)) continue;
            final stat = file.statSync();
            // Gone since it was listed.
            if (stat.type != FileSystemEntityType.file) continue;
            bytes += stat.size;
            if (!ServerStoragePaths.isLargeArtwork(file.path)) count++;
          }
        } on FileSystemException {
          // The folder went away: what was found so far counts.
        }
        if (count > 0) out[id] = (bytes: bytes, count: count);
      }
      return out;
    });
