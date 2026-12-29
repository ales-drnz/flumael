import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'storage_picker_providers.g.dart';

/// Per-server storage, in MB.
class ServerStorageUsage {
  final String serverId;
  final double sizeMb;
  final int count;

  const ServerStorageUsage({
    required this.serverId,
    required this.sizeMb,
    required this.count,
  });

  static List<ServerStorageUsage> _of(Iterable<(String, FilesUsage)> servers) =>
      [
        for (final (id, files) in servers)
          if (files.count > 0)
            ServerStorageUsage(
              serverId: id,
              sizeMb: files.bytes / (1024 * 1024),
              count: files.count,
            ),
      ];
}

/// The space downloaded songs take, server by server.
@Riverpod(keepAlive: true)
Future<List<ServerStorageUsage>> offlineSizesByServer(Ref ref) async {
  final usage = await ref.watch(storageUsageProvider.future);
  return ServerStorageUsage._of([
    for (final s in usage.servers)
      (
        s.serverId,
        (
          bytes: s.asked.bytes + s.automatic.bytes,
          count: s.asked.count + s.automatic.count,
        ),
      ),
  ]);
}

/// The space covers take, server by server.
@Riverpod(keepAlive: true)
Future<List<ServerStorageUsage>> imageSizesByServer(Ref ref) async {
  final usage = await ref.watch(storageUsageProvider.future);
  return ServerStorageUsage._of([
    for (final s in usage.servers) (s.serverId, s.covers),
  ]);
}
