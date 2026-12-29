import 'dart:io';
import 'dart:isolate';

import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/servers/shared/audio_extensions.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_images.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_names.dart';
import 'package:path/path.dart' as p;

/// Input passed to the background discovery isolate.
class LocalDiscoveryInput {
  final String rootPath;
  final SendPort sendPort;

  LocalDiscoveryInput(this.rootPath, this.sendPort);
}

const _audioExtensions = audioExtensionsWithDot;

/// Entry point for the file-discovery isolate.
/// Traverses [input.rootPath] recursively, batches audio and playlist files with
/// their modification time and size, and sends them back via
/// [input.sendPort]. The stat happens here, off the UI isolate: the indexer
/// decides from it which files changed without touching the disk itself.
///
/// Messages sent to the port:
///   `{'type': 'files', 'paths': [String], 'modified': [int],
///     'sizes': [int]}`                             — batch of up to 50
///     (`modified` in ms since epoch, -1 / -1 when the stat failed)
///   `{'type': 'done',  'total': int, 'unlisted': [String],
///     'albums': {folder: path}, 'artists': {folder: path}}` — scan over;
///     `unlisted` are the folders that could not be listed (their files
///     were not seen, so the indexer must not treat them as deleted)
///   `{'type': 'error', 'message': String}`        — unrecoverable error
///
/// A missing root is an error, not an empty library: an unmounted drive
/// must never look like every file was deleted.
void localDiscoveryEntry(LocalDiscoveryInput input) async {
  final batch = _Batch();
  var total = 0;

  void send() {
    if (batch.paths.isEmpty) return;
    input.sendPort.send({
      'type': 'files',
      'paths': List<String>.of(batch.paths),
      'modified': List<int>.of(batch.modified),
      'sizes': List<int>.of(batch.sizes),
    });
    total += batch.paths.length;
    batch.clear();
  }

  try {
    if (!Directory(input.rootPath).existsSync()) {
      input.sendPort.send({
        'type': 'error',
        'message': 'Library folder not found: ${input.rootPath}',
      });
      return;
    }
    final walk = _Walk(batch, send);
    await walk.dir(input.rootPath);
    if (walk.unlisted.contains(input.rootPath)) {
      input.sendPort.send({
        'type': 'error',
        'message': 'Library folder not readable: ${input.rootPath}',
      });
      return;
    }
    send();
    input.sendPort.send({
      'type': 'done',
      'total': total,
      'unlisted': walk.unlisted,
      'albums': walk.images.albums,
      'artists': walk.images.artists,
    });
  } catch (e) {
    input.sendPort.send({'type': 'error', 'message': e.toString()});
  }
}

class _Batch {
  final paths = <String>[];
  final modified = <int>[];
  final sizes = <int>[];

  void clear() {
    paths.clear();
    modified.clear();
    sizes.clear();
  }
}

class _Walk {
  final _Batch batch;
  final void Function() send;
  final images = FolderImages();
  final unlisted = <String>[];

  _Walk(this.batch, this.send);

  Future<void> dir(String dirPath) async {
    try {
      await for (final entity in Directory(dirPath).list(followLinks: false)) {
        if (entity is Directory) {
          if (isSystemFolder(p.basename(entity.path))) continue;
          await dir(entity.path);
        } else if (entity is File) {
          _file(entity);
          images.offer(dirPath, p.basename(entity.path), entity.path);
        }
      }
    } on FileSystemException {
      // The walk goes on: only what is in here is not known.
      unlisted.add(dirPath);
    }
  }

  void _file(File entity) {
    final name = entity.path;
    final dotIndex = name.lastIndexOf('.');
    if (dotIndex < 0) return;
    final ext = name.substring(dotIndex).toLowerCase();
    if (!_audioExtensions.contains(ext) && !M3u.extensions.contains(ext)) {
      return;
    }
    var modified = -1;
    var size = -1;
    try {
      final stat = entity.statSync();
      modified = stat.modified.millisecondsSinceEpoch;
      size = stat.size;
    } catch (_) {
      // Unreadable stat: the indexer treats the file as changed.
    }
    batch.paths.add(entity.path);
    batch.modified.add(modified);
    batch.sizes.add(size);
    if (batch.paths.length >= 50) send();
  }
}
