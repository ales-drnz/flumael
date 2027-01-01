import 'dart:async';
import 'dart:io';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/downloads/download_failure.dart';
import 'package:flumael/infrastructure/downloads/stale_parts.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flutter/foundation.dart';

/// One track of one server. Two servers can mint the same item id, so a
/// download is never named by the item alone.
typedef DownloadKey = ({String serverId, String itemId});

/// A track's audio file, in its place.
typedef DownloadedFile = ({String path, String extension, int size});

/// Brings a track's audio to its place on disk, over HTTP or from a share.
///
/// Owns what a copy needs while it runs: the cancel tokens, the partial
/// files and their clean-up. What a download means (the index, the cover,
/// the progress the UI watches) stays in `DownloadService`, which runs at
/// most one transfer of a [DownloadKey] at a time.
class DownloadTransfer {
  /// No connection within this, and the download fails.
  static const _connectTimeout = Duration(seconds: 20);

  /// No bytes within this, and the transfer is dead: a server that stops
  /// answering must fail the download, not hold its batch forever.
  static const _stallTimeout = Duration(seconds: 60);

  /// The cancel tokens of the SMB copies running: a stop cancels the copy
  /// at once instead of at its next chunk.
  final Map<DownloadKey, Smb2CancelToken> _smbTokens = {};

  /// The connections of the HTTP copies running, for the same.
  final Map<DownloadKey, HttpClient> _clients = {};

  /// The target paths of the transfers running: their partial files
  /// (`<target>.part`, `<target>.part-<hex>`) are not stale
  /// ([removeStaleDownloadParts]).
  final Set<String> _activeTargets = {};

  /// How much came of the copies that seemed cut short.
  final Map<DownloadKey, int> _short = {};

  /// Whether [path] is a partial file a running transfer writes.
  bool isActivePart(String path) =>
      _activeTargets.any((target) => isPartOf(path, target));

  /// Stops the copy of [key] at once.
  void cancel(DownloadKey key) {
    _smbTokens[key]?.cancel();
    _clients.remove(key)?.close(force: true);
  }

  /// Copies [url] to the place of [key] with [extension], or with the one
  /// the server's answer declares. Returns null when [isCanceled] stopped
  /// it, throws when it failed; either way nothing is left on disk.
  ///
  /// [expected] bytes should come: it is how a conversion that stopped midway
  /// is told, since the server ends its answer as if it were whole.
  Future<DownloadedFile?> run(
    DownloadKey key, {
    required String url,
    required String extension,
    required MusicService service,
    required void Function(double progress) onProgress,
    required bool Function() isCanceled,
    int? expected,
  }) async {
    debugPrint(
      'DownloadTransfer: starting download for ${key.itemId} ($extension)',
    );
    // The per-server, sharded path; its folder is created with it.
    final target = await ServerStoragePaths.songPath(
      key.serverId,
      key.itemId,
      extension,
    );
    _activeTargets.add(target);
    try {
      // What an earlier, killed download of this song left.
      await removeStaleDownloadParts(
        File(target).parent,
        inUse: (_) => false,
        partsOf: target,
        recursive: false,
      );
      final (path, ext) = url.startsWith('smb2://')
          ? (
              await _copyFromShare(
                key,
                target,
                service,
                onProgress,
                isCanceled,
              ),
              extension,
            )
          : await _copyFromHttp(
              key,
              url,
              target,
              extension,
              onProgress,
              isCanceled,
              expected,
            );
      // iOS and macOS: the backup skips the file, which can be fetched again.
      await ServerStoragePaths.markSongExcludedFromBackup(path);
      debugPrint('DownloadTransfer: downloaded ${key.itemId}');
      return (path: path, extension: ext, size: await File(path).length());
    } catch (_) {
      if (isCanceled()) return null;
      rethrow;
    } finally {
      _activeTargets.remove(target);
    }
  }

  /// Copies straight to [target]: dart_smb2 writes `<target>.part-<hex>`
  /// itself and renames it once complete.
  Future<String> _copyFromShare(
    DownloadKey key,
    String target,
    MusicService service,
    void Function(double progress) onProgress,
    bool Function() isCanceled,
  ) async {
    final Object copier = service;
    if (copier is! ShareFileCopier) {
      throw StateError(
        'smb2:// URL but the music service copies no share files',
      );
    }
    final token = _smbTokens[key] = Smb2CancelToken();
    if (isCanceled()) token.cancel();
    try {
      await copier.downloadTrackToFile(
        key.itemId,
        target,
        onProgress: onProgress,
        cancelToken: token,
      );
    } finally {
      _smbTokens.remove(key);
    }
    // Stopped after the copy's last check: the copy is not kept.
    if (isCanceled()) {
      await _deleteQuietly(target);
      throw const _Stopped();
    }
    return target;
  }

  /// Stages to `<target>.part` and renames it once complete. Returns the
  /// path and the extension the file ended with.
  Future<(String, String)> _copyFromHttp(
    DownloadKey key,
    String url,
    String target,
    String extension,
    void Function(double progress) onProgress,
    bool Function() isCanceled,
    int? expected,
  ) async {
    final part = File('$target.part');
    final client = HttpClient()
      ..connectionTimeout = _connectTimeout
      ..idleTimeout = const Duration(seconds: 15);
    _clients[key] = client;
    try {
      // Stopped before there was a connection to close.
      if (isCanceled()) throw const _Stopped();
      final request = await client
          .getUrl(Uri.parse(url))
          .timeout(_stallTimeout);
      final response = await request.close().timeout(_stallTimeout);
      if (response.statusCode != HttpStatus.ok) {
        throw DownloadStatusException(response.statusCode);
      }
      // The Content-Type says what was really sent: a sign-in page, or a Plex
      // transcode that fell back (opus → mp3) and must not be saved under
      // the wrong extension.
      final type = response.headers.contentType;
      if (_isPage(type)) throw NotMusicException('${type?.mimeType}');

      final total = response.contentLength;
      if (total <= 0) onProgress(-1);
      var received = 0;
      // Each chunk is written before the next is asked for, so a disk
      // slower than the network holds the network back, not the memory.
      final out = await part.open(mode: FileMode.write);
      try {
        await for (final chunk in response.timeout(_stallTimeout)) {
          if (isCanceled()) throw const _Stopped();
          await out.writeFrom(chunk);
          received += chunk.length;
          if (total > 0) onProgress(received / total);
        }
        // On the disk before it has its name: a power cut must not leave a
        // song with nothing in it.
        await out.flush();
      } on IOException catch (e) {
        // The disk's own failure stays what it is.
        if (e is FileSystemException) rethrow;
        throw InterruptedCopyException(e);
      } on TimeoutException catch (e) {
        throw InterruptedCopyException(e);
      } finally {
        await out.close();
      }
      // The last moment before the file is kept: a server removed or
      // switched meanwhile must not get its folder back.
      if (isCanceled()) throw const _Stopped();
      if (received == 0) throw const NotMusicException('nothing');
      // A page sent as something else, or as nothing in particular.
      if (await looksLikePage(part, text: type?.primaryType == 'text')) {
        throw const NotMusicException('a page');
      }
      // Under half of it, and no length said. A quiet song can take that
      // little: it ends at the same byte twice, and a broken one does not.
      if (total < 0 && expected != null && received * 2 < expected) {
        if (_short[key] != received) {
          _short[key] = received;
          throw InterruptedCopyException('$received bytes of about $expected');
        }
      }
      _short.remove(key);

      final mimeType = type?.mimeType;
      final sent = extensionFromMimeType(mimeType) ?? extension;
      var path = target;
      if (sent != extension) {
        debugPrint(
          'DownloadTransfer: server returned $mimeType for ${key.itemId}, '
          'adjusting extension $extension → $sent',
        );
        path = await ServerStoragePaths.songPath(
          key.serverId,
          key.itemId,
          sent,
        );
      }
      await part.rename(path);
      return (path, sent);
    } catch (_) {
      await _deleteQuietly(part.path);
      rethrow;
    } finally {
      _clients.remove(key);
      client.close(force: true);
    }
  }

  /// Whether an answer of [type] is a page and not a file. A server that does
  /// not know the format sends `application/octet-stream`, `text/plain` or
  /// nothing: there the file itself says ([looksLikePage]).
  static bool _isPage(ContentType? type) =>
      type != null &&
      (type.primaryType == 'text' && type.subType != 'plain' ||
          type.primaryType == 'application' &&
              RegExp(r'(^|\+)(json|xml|xhtml)').hasMatch(type.subType));

  static Future<void> _deleteQuietly(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Best effort: the next sweep or a wipe removes it.
    }
  }
}

/// Whether [file] is a web page or an error saved in a song's place, by how
/// it starts: `<` or `{`, which no audio file does. Only a small file is
/// read, since no page is as large as a song. With [text], words alone are
/// enough.
Future<bool> looksLikePage(File file, {bool text = false}) async {
  final length = await file.length();
  if (length == 0) return true;
  if (length > 512 * 1024) return false;
  final head = await file.openRead(0, 64).expand((b) => b).toList();
  // Past a byte order mark and blanks.
  final first = head
      .where((b) => !const {0xEF, 0xBB, 0xBF, 0x20, 9, 10, 13}.contains(b))
      .firstOrNull;
  return first == 0x3C ||
      first == 0x7B ||
      text && head.every((b) => b >= 0x20 && b < 0x7F || b >= 9 && b <= 13);
}

/// The container a [codec] is saved in, when the server names no extension.
String containerForCodec(String codec) => switch (codec.toLowerCase()) {
  'aac' || 'alac' || 'mp4' => 'm4a',
  'opus' => 'opus',
  'vorbis' => 'ogg',
  _ => codec,
};

/// Maps an HTTP Content-Type MIME type to a file extension.
/// Returns null if the MIME type is unknown or doesn't need correction.
String? extensionFromMimeType(String? mimeType) =>
    switch (mimeType?.toLowerCase()) {
      'audio/mpeg' || 'audio/mp3' => 'mp3',
      'audio/aac' || 'audio/x-aac' => 'aac',
      'audio/mp4' || 'audio/x-m4a' => 'm4a',
      'audio/ogg' || 'application/ogg' => 'ogg',
      'audio/opus' => 'opus',
      'audio/flac' || 'audio/x-flac' => 'flac',
      _ => null,
    };

/// Maps a file extension back to a codec name (for metadata).
String codecFromExtension(String ext) => switch (ext.toLowerCase()) {
  'mp3' => 'mp3',
  'aac' => 'aac',
  'm4a' => 'aac',
  'ogg' => 'vorbis',
  'opus' => 'opus',
  'flac' => 'flac',
  _ => ext,
};

class _Stopped implements Exception {
  const _Stopped();
}
