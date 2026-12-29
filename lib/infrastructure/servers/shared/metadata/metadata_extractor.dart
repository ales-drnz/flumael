import 'dart:convert';
import 'dart:io' as io;
import 'dart:math' as math;

import 'package:crypto/crypto.dart' show md5;
import 'package:flumael/infrastructure/servers/shared/file_reads.dart';
import 'package:flumael/infrastructure/servers/shared/flac_blocks.dart';
import 'package:flumael/infrastructure/servers/shared/id3_frames.dart';
import 'package:flumael/infrastructure/servers/shared/mp4_atoms.dart';
import 'package:flumael/infrastructure/servers/shared/ogg_packets.dart';
import 'package:flumael/infrastructure/servers/shared/tag_chunks.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

part 'metadata_chunks.dart';
part 'metadata_helpers.dart';
part 'metadata_id3.dart';
part 'metadata_m4a.dart';
part 'metadata_vorbis.dart';

/// Async random-access reader: returns [len] bytes starting at [offset].
typedef _Reader = Future<Uint8List> Function(int offset, int len);

/// Lightweight metadata extracted from audio file headers.
class AudioMetadata {
  final String? title;
  final String? artist;
  final String? albumArtist;
  final String? album;
  final String? genre;
  final int? year;
  final String? releaseDate;
  final String? composer;
  final int? trackNumber;
  final int? discNumber;
  final int? durationMs;
  final int? sampleRate;
  final int? bitDepth;
  final int? channels;
  final int? bitrate;
  final String? lyrics;

  /// The file says that its album is one of several artists.
  final bool compilation;

  const AudioMetadata({
    this.title,
    this.artist,
    this.albumArtist,
    this.album,
    this.genre,
    this.year,
    this.releaseDate,
    this.composer,
    this.trackNumber,
    this.discNumber,
    this.durationMs,
    this.sampleRate,
    this.bitDepth,
    this.channels,
    this.bitrate,
    this.lyrics,
    this.compilation = false,
  });

  bool get isEmpty =>
      title == null && artist == null && album == null && durationMs == null;

  /// These words, with what the sound itself says of the file.
  AudioMetadata withStream({
    int? durationMs,
    int? sampleRate,
    int? bitDepth,
    int? channels,
    int? bitrate,
  }) => AudioMetadata(
    title: title,
    artist: artist,
    albumArtist: albumArtist,
    album: album,
    genre: genre,
    year: year,
    releaseDate: releaseDate,
    composer: composer,
    trackNumber: trackNumber,
    discNumber: discNumber,
    durationMs: durationMs,
    sampleRate: sampleRate,
    bitDepth: bitDepth,
    channels: channels,
    bitrate: bitrate,
    lyrics: lyrics,
    compilation: compilation,
  );

  /// These words, and those of [other] where there are none.
  AudioMetadata orElse(AudioMetadata other) => AudioMetadata(
    title: title ?? other.title,
    artist: artist ?? other.artist,
    albumArtist: albumArtist ?? other.albumArtist,
    album: album ?? other.album,
    genre: genre ?? other.genre,
    year: year ?? other.year,
    releaseDate: releaseDate ?? other.releaseDate,
    composer: composer ?? other.composer,
    trackNumber: trackNumber ?? other.trackNumber,
    discNumber: discNumber ?? other.discNumber,
    lyrics: lyrics ?? other.lyrics,
    compilation: compilation || other.compilation,
  );
}

/// Extracts metadata from audio files using minimal I/O.
///
/// Reads only atom/tag headers (typically <64KB) to extract metadata
/// without downloading the entire file.
///
/// This file is the public API and the dispatch; each format's parser is a
/// part of this library: `metadata_m4a.dart` (MP4 atoms),
/// `metadata_id3.dart` (ID3v2: MP3 and raw ADTS), `metadata_vorbis.dart`
/// (FLAC, Ogg, Vorbis comments), `metadata_chunks.dart` (WAV, AIFF, DSF,
/// WavPack) and `metadata_helpers.dart`.
class MetadataExtractor {
  MetadataExtractor._();

  // ─── Public API ─────────────────────────────────────────────────────────

  static Future<AudioMetadata> fromLocalFile(String path) =>
      _withLocalFile(path, (read, len) => _extract(read, len, path));

  /// The first bytes of a file, which hold its tags or say where they are.
  static const int headBytes = 16384;

  /// The tags of a file whose [head] was read, and what tells the file from
  /// every other: its size, and that head.
  static Future<({AudioMetadata meta, String fingerprint})> identify(
    Uint8List head,
    int fileSize,
    String fileName, {
    required Future<Uint8List> Function(int offset, int length) read,
  }) async => (
    meta: await fromBytes(head, fileSize, fileName, fallbackRead: read),
    fingerprint: '$fileSize-${md5.convert(head)}',
  );

  /// [identify] for a file of this device.
  static Future<({AudioMetadata meta, String fingerprint})> identifyLocal(
    String path,
  ) => _withLocalFile(
    path,
    (read, length) async => identify(
      await read(0, length < headBytes ? length : headBytes),
      length,
      path,
      read: read,
    ),
  );

  static Future<AudioMetadata> fromBytes(
    Uint8List buffer,
    int fileSize,
    String fileName, {
    Future<Uint8List> Function(int offset, int length)? fallbackRead,
  }) {
    final name = _basename(fileName);
    return _extract(_bufferReader(buffer, fallbackRead), fileSize, name);
  }

  /// Extract only lyrics from a local file, skipping all other metadata.
  static Future<String?> lyricsFromLocalFile(String path) =>
      _withLocalFile(path, (read, len) => _extractLyrics(read, len, path));

  /// Extract only lyrics from a pre-read buffer.
  static Future<String?> lyricsFromBytes(
    Uint8List buffer,
    int fileSize,
    String fileName, {
    Future<Uint8List> Function(int offset, int length)? fallbackRead,
  }) {
    final name = _basename(fileName);
    return _extractLyrics(_bufferReader(buffer, fallbackRead), fileSize, name);
  }

  // ─── Reader helpers ───────────────────────────────────────────────────────

  static Future<T> _withLocalFile<T>(
    String path,
    Future<T> Function(_Reader read, int length) body,
  ) async {
    final file = await io.File(path).open();
    try {
      final length = await file.length();
      Future<Uint8List> reader(int offset, int len) async {
        await file.setPosition(offset);
        return await file.read(len);
      }

      return await body(reader, length);
    } finally {
      await file.close();
    }
  }

  static _Reader _bufferReader(Uint8List buffer, _Reader? fallback) {
    return (int offset, int len) async {
      if (offset + len <= buffer.length) {
        return buffer.sublist(offset, offset + len);
      }
      if (fallback != null) return fallback(offset, len);
      return Uint8List(0);
    };
  }

  static String _basename(String path) {
    final i = path.lastIndexOf('/');
    return i >= 0 ? path.substring(i + 1) : path;
  }

  // ─── Format dispatch ──────────────────────────────────────────────────────

  static Future<AudioMetadata> _extract(
    _Reader read,
    int fileSize,
    String fileName,
  ) async {
    final ext = _extension(fileName);
    try {
      return switch (ext) {
        '.aac' => await _extractAac(read, fileSize),
        '.m4a' ||
        '.m4b' ||
        '.mp4' ||
        '.alac' => await _extractM4a(read, fileSize),
        '.mp3' => await _extractMp3(read, fileSize),
        '.flac' => await _extractFlac(read, fileSize),
        '.ogg' || '.oga' || '.opus' => await _extractOgg(read, fileSize),
        '.wav' => await _extractWav(read, fileSize),
        '.aiff' || '.aif' => await _extractAiff(read, fileSize),
        '.dsf' => await _extractDsf(read, fileSize),
        '.wv' => await _extractWavPack(read, fileSize),
        _ => const AudioMetadata(),
      };
    } catch (e, s) {
      if (wasNotRead(e)) rethrow;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'metadata',
        key: 'tags $ext',
        context: 'reading the tags of $fileName',
      );
      return const AudioMetadata();
    }
  }

  static Future<String?> _extractLyrics(
    _Reader read,
    int fileSize,
    String fileName,
  ) async {
    final ext = _extension(fileName);
    try {
      return switch (ext) {
        '.aac' =>
          await _isId3(read, fileSize)
              ? await _extractMp3Lyrics(read, fileSize)
              : await _extractM4aLyrics(read, fileSize),
        '.m4a' ||
        '.m4b' ||
        '.mp4' ||
        '.alac' => await _extractM4aLyrics(read, fileSize),
        '.mp3' => await _extractMp3Lyrics(read, fileSize),
        '.flac' => await _extractFlacLyrics(read, fileSize),
        '.ogg' || '.oga' || '.opus' => await _extractOggLyrics(read, fileSize),
        '.wav' ||
        '.aiff' ||
        '.aif' ||
        '.dsf' ||
        '.wv' => (await _extract(read, fileSize, fileName)).lyrics,
        _ => null,
      };
    } catch (e, s) {
      if (wasNotRead(e)) rethrow;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'metadata',
        key: 'lyrics $ext',
        context: 'reading the lyrics of $fileName',
      );
      return null;
    }
  }

  static String _extension(String fileName) {
    final i = fileName.lastIndexOf('.');
    return i >= 0 ? fileName.substring(i).toLowerCase() : '';
  }
}
