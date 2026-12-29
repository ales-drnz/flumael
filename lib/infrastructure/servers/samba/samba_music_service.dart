import 'dart:async';
import 'dart:math' as math;

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/servers/samba/on_demand_connection.dart';
import 'package:flumael/infrastructure/servers/samba/samba_indexing_service.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_extractor.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/db_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/lyrics_sidecar.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/metadata_extractor.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// MusicService for SMB2/3 network shares.
///
/// Indexing: `dart_smb2` FFI package (libsmb2, LGPL).
/// Playback: native `smb2://` URLs via libmpv (LGPL libsmb2).
class SambaMusicService extends DbMusicService implements ShareFileCopier {
  final String _serverName;
  final String _host;
  final String _share;
  final String _rootPath;
  final String _username;
  final String _password;

  /// The connections to the share for covers, lyrics, downloads and rooms.
  /// Nothing is checked here: the pool reconnects a dropped worker itself.
  late final OnDemandConnection<Smb2Pool> _pool = OnDemandConnection(
    connect: () => Smb2Pool.connect(
      host: _host,
      share: _share,
      user: _username,
      password: _password,
    ),
    close: (pool) => pool.disconnect(),
  );

  SambaMusicService({
    required super.db,
    required super.serverId,
    required String serverName,
    required String host,
    required String share,
    required String rootPath,
    required String username,
    required String password,
    required super.indexingNotifier,
    super.indexingOptions,
  }) : _serverName = serverName,
       _host = host,
       _share = share,
       _rootPath = rootPath,
       _username = username,
       _password = password;

  @override
  Future<OriginalTrackFile> originalFile(String itemId) async =>
      SmbTrackFile(_pool.use, await trackFilePath(itemId));

  /// The URL the player opens. Paths in the database already include the
  /// root folder ("Music/Artist/Album/Track.mp3").
  String _playbackUrl(String path) => sambaPlaybackUrl(
    host: _host,
    share: _share,
    path: path,
    username: _username,
    password: _password,
  );

  // ─── Indexing ─────────────────────────────────────────────────────────────

  @override
  SambaIndexingService createIndexingService() => SambaIndexingService(
    db: db,
    serverId: serverId,
    host: _host,
    share: _share,
    rootPath: _rootPath,
    username: _username,
    password: _password,
    firstTime: firstTime,
    onProgress: onIndexingProgress,
    onFound: onIndexingFound,
    onDone: onIndexingDone,
  );

  // ─── Identity ─────────────────────────────────────────────────────────────

  @override
  String get name => _serverName;

  @override
  bool get isAuthenticated => true;

  @override
  Future<void> connect({
    required String name,
    required String url,
    required String username,
    required String password,
  }) async {
    final ok = await SambaIndexingService.testConnection(
      host: _host,
      share: _share,
      username: _username,
      password: _password,
    );
    if (!ok) throw Exception('Cannot connect to SMB share $_host/$_share');
    await startIndexing();
  }

  @override
  Future<void> logout() async {
    cancelIndexing();
    unawaited(_pool.closeIfUnused());
  }

  // How much of a file comes with its opening, in the same round trip.
  static const _tagsHead = 512 * 1024;
  static const _coverHead = 256 * 1024;
  static const _lyricsHead = 32 * 1024;

  // ─── I/O: metadata extraction ─────────────────────────────────────────────

  @override
  Future<AudioMetadata> extractMetadata(LocalTrack track) => _pool.use(
    (pool) => pool.withFile(track.filePath, (file) async {
      final readSize = math.min(file.size, _tagsHead);
      final header = await file.read(length: readSize);
      return MetadataExtractor.fromBytes(
        header,
        file.size,
        track.filePath,
        fallbackRead: (offset, len) => file.read(offset: offset, length: len),
      );
    }, head: _tagsHead),
  );

  // ─── I/O: artwork ─────────────────────────────────────────────────────────

  @override
  Future<Uint8List?> readImage(String path) async {
    try {
      return await _pool.use((pool) => pool.readFile(path));
    } on Smb2Exception catch (e) {
      if (e.isNetworkFailure) {
        throw ArtworkTransientException('SMB image read failed', e);
      }
      // Gone since the walk, or not to be read: there is another cover.
      return null;
    }
  }

  @override
  Future<Uint8List?> readEmbeddedArtwork(LocalTrack track) async {
    try {
      return await _pool.use((pool) => _embeddedArtwork(pool, track));
    } on Smb2Exception catch (e) {
      // Connection errors on the audio-file read are transient. A
      // genuine "file missing" is also Smb2Exception but with a
      // different type — those legitimately mean "no artwork
      // recoverable" and are memoised as null.
      if (e.isNetworkFailure) {
        throw ArtworkTransientException('SMB extract failed: ${e.message}', e);
      }
      return null;
    } catch (e, s) {
      if (isNetworkFailure(e)) {
        throw ArtworkTransientException('SMB extract failed', e);
      }
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'artwork',
        key: 'smb-extract',
        context: 'extracting the cover of ${track.filePath}',
      );
      return null;
    }
  }

  static Future<Uint8List?> _embeddedArtwork(Smb2Pool pool, LocalTrack track) =>
      pool.withFile(track.filePath, (file) async {
        if (file.size <= 0) return null;
        final readSize = math.min(file.size, _coverHead);
        final header = await file.read(length: readSize);
        return ArtworkExtractor.fromBytes(
          header,
          file.size,
          track.filePath,
          fallbackRead: (offset, len) => file.read(offset: offset, length: len),
        );
      }, head: _coverHead);

  /// From the library's folder, where the list is to be put: a share has
  /// another address on every computer.
  @override
  String exportedPath(String path) =>
      _rootPath.isNotEmpty && path.startsWith('$_rootPath/')
      ? path.substring(_rootPath.length + 1)
      : path;

  // ─── I/O: URLs ────────────────────────────────────────────────────────────

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) async {
    final track = await getTrackOrThrow(itemId);
    return _playbackUrl(track.filePath);
  }

  @override
  Future<(String, String)> getDownloadUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
  }) async {
    final track = await getTrackOrThrow(itemId);
    return (_playbackUrl(track.filePath), track.container ?? track.codec ?? '');
  }

  /// Downloads the track file over SMB to [destPath]. Thin wrapper around
  /// [Smb2Pool.downloadToFile], which writes atomically, that looks up the
  /// track's server-relative path via the local DB first.
  @override
  Future<int> downloadTrackToFile(
    String itemId,
    String destPath, {
    void Function(double progress)? onProgress,
    Smb2CancelToken? cancelToken,
  }) async {
    final track = await getTrackOrThrow(itemId);
    return _pool.use(
      (pool) => pool.downloadToFile(
        track.filePath,
        destPath,
        // 1 MiB, less than the default: progress in finer steps, and at most
        // two chunks in memory per copy.
        chunkSize: 1024 * 1024,
        onProgress: onProgress == null
            ? null
            : (received, total) {
                if (total > 0) onProgress(received / total);
              },
        cancelToken: cancelToken,
      ),
    );
  }

  /// The `.lrc` beside each track (see `lyrics_sidecar.dart`), with the
  /// session's memo of tracks that have none. On SMB every name tried is a
  /// round trip, so no directory is listed: `<basename>.lrc`, then `.LRC`
  /// (a Samba share is usually case-insensitive and finds either with the
  /// first). A track with no sidecar costs one or two failed opens, once.
  late final LyricsSidecarLookup _sidecars = LyricsSidecarLookup(
    read: _readSidecar,
  );

  Future<Uint8List?> _readSidecar(String path, int maxBytes) =>
      _pool.use((pool) async {
        // Only the read is judged here: a share that cannot be opened throws,
        // it is not a missing sidecar.
        try {
          // Open + size, one read, close: the size check needs no extra trip.
          return await pool.withFile(path, (file) async {
            if (file.size <= 0 || file.size > maxBytes) return Uint8List(0);
            return file.read(length: file.size);
          });
        } on Smb2Exception catch (e) {
          final absence = smbSidecarAbsence(e.type);
          if (absence == null) rethrow;
          return absence == SmbSidecarAbsence.missing ? null : Uint8List(0);
        }
      });

  @override
  Future<String?> getLyrics(String itemId) async {
    final track = await findTrack(itemId);
    if (track == null) return null;
    final path = track.filePath;
    try {
      return await resolveLyrics(
        sidecar: () => _sidecars.find(path),
        embedded: () => _pool.use(
          (pool) => pool.withFile(path, (file) async {
            // Small initial read — lyrics metadata is typically in the first
            // 32KB. Falls back to ranged reads only if the atom/tag is beyond
            // this window.
            final readSize = math.min(file.size, _lyricsHead);
            final header = await file.read(length: readSize);
            return MetadataExtractor.lyricsFromBytes(
              header,
              file.size,
              path,
              fallbackRead: (offset, length) =>
                  file.read(offset: offset, length: length),
            );
          }, head: _lyricsHead),
        ),
      );
    } on Smb2Exception catch (e, s) {
      // A dropped session is not "no lyrics": the player asks again.
      if (e.isNetworkFailure) rethrow;
      // The audio file is gone since indexing: it has no lyrics.
      if (e.isNotFound) return null;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'metadata',
        key: 'smb-lyrics',
        context: 'reading the lyrics of $path',
      );
      return null;
    }
  }
}

/// Why a sidecar read on a share found nothing to read.
enum SmbSidecarAbsence {
  /// No such file: try the next name.
  missing,

  /// There, but not ours to read: no sidecar either.
  unreadable,
}

/// How a failed sidecar open on SMB is read: a missing file (or a path
/// through something that is not a directory) is no sidecar, as is one the
/// share refuses; anything else — a dropped connection above all — is a
/// failure and not remembered as "none" (null).
SmbSidecarAbsence? smbSidecarAbsence(Smb2ErrorType type) => switch (type) {
  Smb2ErrorType.notFound ||
  Smb2ErrorType.notADirectory => SmbSidecarAbsence.missing,
  Smb2ErrorType.accessDenied => SmbSidecarAbsence.unreadable,
  _ => null,
};
