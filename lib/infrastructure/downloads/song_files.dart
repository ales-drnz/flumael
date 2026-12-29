import 'dart:io';
import 'dart:isolate';

import 'package:flumael/infrastructure/downloads/download_transfer.dart';
import 'package:flumael/infrastructure/downloads/stale_parts.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';

/// A download as far as its file goes.
typedef SongFile = ({String itemId, String ext, int? size});

/// How the files of a server's downloads compare with the index.
typedef SongCheck = ({
  /// The index has songs, and none of their folders is there: a disk not
  /// mounted, most likely. Nothing may be concluded from it.
  bool away,

  /// The songs with no file, or with one that is empty or a web page.
  List<String> missing,

  /// The songs whose file is not of the size recorded, with its own.
  Map<String, int> sizes,

  /// Files where the songs go that no song of the index has.
  List<String> strangers,

  /// What a copy that ended with the app left.
  List<String> leftovers,
});

/// Compares [songs] of [serverId] with the files under [root], in an isolate:
/// tens of thousands of files hold a frame however they are read. It only
/// looks. With [everything] it also lists what the index does not know.
///
/// What is younger than [settled] is left alone: a download may be between its
/// file and its row.
Future<SongCheck> checkSongs(
  String root,
  String serverId,
  List<SongFile> songs, {
  bool everything = false,
  Duration settled = const Duration(hours: 1),
}) => Isolate.run(
  () => _check(root, serverId, songs, everything: everything, settled: settled),
);

Future<SongCheck> _check(
  String root,
  String serverId,
  List<SongFile> songs, {
  required bool everything,
  required Duration settled,
}) async {
  final known = <String>{};
  final folders = <String, bool>{};
  final missing = <String>[];
  final sizes = <String, int>{};
  for (final (:itemId, :ext, :size) in songs) {
    final path = ServerStoragePaths.songPathUnder(root, serverId, itemId, ext);
    known.add(path);
    folders[File(path).parent.path] ??= File(path).parent.existsSync();
    final stat = FileStat.statSync(path);
    if (stat.type != FileSystemEntityType.file) {
      missing.add(itemId);
      continue;
    }
    // An earlier version could save a network's sign-in page as a song.
    if (stat.size <= 512 * 1024) {
      try {
        if (await looksLikePage(File(path))) {
          missing.add(itemId);
          continue;
        }
      } on FileSystemException {
        // Unreadable right now is not gone.
      }
    }
    if (stat.size != size) sizes[itemId] = stat.size;
  }
  final away = songs.isNotEmpty && !folders.containsValue(true);

  final strangers = <String>[];
  final leftovers = <String>[];
  final server = Directory('$root/$serverId');
  if (everything && !away && server.existsSync()) {
    bool old(File file) {
      final stat = file.statSync();
      return stat.type == FileSystemEntityType.file &&
          DateTime.now().difference(stat.modified) >= settled;
    }

    for (final folder in server.listSync(followLinks: false)) {
      if (folder is! Directory) continue;
      final shard = _nameOf(folder);
      if (shard == ServerStoragePaths.offlineCoversDirName) {
        for (final file in folder.listSync(
          recursive: true,
          followLinks: false,
        )) {
          if (file is File && file.path.endsWith('.tmp') && old(file)) {
            leftovers.add(file.path);
          }
        }
        continue;
      }
      if (!ServerStoragePaths.isSongShard(shard)) continue;
      for (final file in folder.listSync(followLinks: false)) {
        if (file is! File) continue;
        final name = _nameOf(file);
        if (isDownloadPart(name)) {
          if (old(file)) leftovers.add(file.path);
        } else if (!known.contains('$root/$serverId/$shard/$name') &&
            ServerStoragePaths.isSongName(shard, name) &&
            old(file)) {
          strangers.add(file.path);
        }
      }
    }
  }
  return (
    away: away,
    missing: missing,
    sizes: sizes,
    strangers: strangers,
    leftovers: leftovers,
  );
}

String _nameOf(FileSystemEntity entity) =>
    entity.path.split(Platform.pathSeparator).last;

/// When each of [paths] was last played, which is its date, and its size; null
/// for one that is not there. In an isolate, as [checkSongs].
Future<List<({DateTime played, int size})?>> readPlayed(List<String> paths) =>
    Isolate.run(
      () => [
        for (final path in paths)
          switch (FileStat.statSync(path)) {
            FileStat(
              type: FileSystemEntityType.file,
              :final modified,
              :final size,
            ) =>
              (played: modified, size: size),
            _ => null,
          },
      ],
    );
