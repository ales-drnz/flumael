import 'dart:convert';
import 'dart:io' as io;
import 'dart:math' as math;

import 'package:flumael/infrastructure/servers/shared/file_reads.dart';
import 'package:flumael/infrastructure/servers/shared/flac_blocks.dart';
import 'package:flumael/infrastructure/servers/shared/id3_frames.dart';
import 'package:flumael/infrastructure/servers/shared/mp4_atoms.dart';
import 'package:flumael/infrastructure/servers/shared/ogg_packets.dart';
import 'package:flumael/infrastructure/servers/shared/tag_chunks.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';

/// Reads embedded artwork from audio files using minimal I/O.
///
/// Instead of downloading the entire file, reads only atom/tag headers
/// to locate the artwork, then reads just the image bytes.
class ArtworkExtractor {
  ArtworkExtractor._();

  /// Extract artwork from a local file. Returns image bytes or null.
  static Future<Uint8List?> fromLocalFile(String path) async {
    final file = await io.File(path).open();
    try {
      final length = await file.length();
      Future<Uint8List> reader(int offset, int len) async {
        await file.setPosition(offset);
        return await file.read(len);
      }

      return await _extract(reader, length, path);
    } finally {
      await file.close();
    }
  }

  /// Extract artwork from a pre-read buffer.
  ///
  /// Use when the bytes have already been fetched (e.g. via [Smb2Pool]).
  /// The buffer should contain at least the first 256KB of the file.
  ///
  /// If [fallbackRead] is provided, it is used to fetch bytes that lie beyond
  /// the buffer (e.g. large artwork data). Without it, reads beyond the buffer
  /// return empty bytes and the extraction will return null.
  static Future<Uint8List?> fromBytes(
    Uint8List buffer,
    int fileSize,
    String fileName, {
    Future<Uint8List> Function(int offset, int length)? fallbackRead,
  }) async {
    // Reads past [buffer] go to [fallbackRead] — over SMB, one network
    // round trip each. The parsers walk atoms / blocks with 4–8 byte header
    // reads, so a tag that sits past the prefetched head (an M4A whose
    // `moov` is at the end of the file, a FLAC with a large block first)
    // would cost one round trip *per header*: dozens per cover. A miss
    // fetches a whole window and serves the following reads from it.
    Uint8List? window;
    var windowStart = 0;

    Future<Uint8List> reader(int offset, int len) async {
      if (offset + len <= buffer.length) {
        return Uint8List.sublistView(buffer, offset, offset + len);
      }
      final w = window;
      if (w != null &&
          offset >= windowStart &&
          offset + len <= windowStart + w.length) {
        return Uint8List.sublistView(
          w,
          offset - windowStart,
          offset - windowStart + len,
        );
      }
      if (fallbackRead == null) return Uint8List(0);
      final fetch = math.min(
        math.max(len, _readAheadWindow),
        math.max(0, fileSize - offset),
      );
      if (fetch < len) return fallbackRead(offset, len);
      final fetched = await fallbackRead(offset, fetch);
      if (fetched.length < len) return fetched;
      window = fetched;
      windowStart = offset;
      return Uint8List.sublistView(fetched, 0, len);
    }

    final name = fileName.contains('/')
        ? fileName.substring(fileName.lastIndexOf('/') + 1)
        : fileName;
    return await _extract(reader, fileSize, name);
  }

  /// Bytes fetched per [fromBytes] miss past the prefetched head.
  static const int _readAheadWindow = 128 * 1024;

  /// Null when the file has no cover, or one that cannot be understood. A read
  /// that was not answered throws: it says nothing of the file.
  static Future<Uint8List?> _extract(
    Future<Uint8List> Function(int offset, int length) source,
    int fileSize,
    String fileName,
  ) async {
    final read = withinFile(source, fileSize);
    final ext = fileName.contains('.')
        ? fileName.substring(fileName.lastIndexOf('.')).toLowerCase()
        : '';

    try {
      if (ext == '.aac') {
        // `.aac` is either an MP4 container (Jellyfin) or raw ADTS (a Plex
        // transcode), and ADTS carries its tags as a leading ID3v2 block.
        return await _extractMp3(read, fileSize) ??
            await _extractM4a(read, fileSize);
      } else if (ext == '.m4a' ||
          ext == '.m4b' ||
          ext == '.mp4' ||
          ext == '.alac') {
        return await _extractM4a(read, fileSize);
      } else if (ext == '.mp3') {
        return await _extractMp3(read, fileSize);
      } else if (ext == '.flac') {
        return await _extractFlac(read, fileSize);
      } else if (ext == '.ogg' || ext == '.oga' || ext == '.opus') {
        return await _extractOgg(read, fileSize);
      } else if (ext == '.wav' || ext == '.aiff' || ext == '.aif') {
        final ahead = readingAhead(read, fileSize);
        final chunks = await readChunks(ahead, fileSize);
        final tag = chunks == null ? null : id3ChunkOf(chunks);
        return tag == null
            ? null
            : await _id3PictureAt(ahead, fileSize, tag.offset);
      } else if (ext == '.dsf') {
        final at = await dsfTagOffset(read, fileSize);
        return at == null ? null : await _id3PictureAt(read, fileSize, at);
      } else if (ext == '.wv') {
        return await _extractWavPack(read, fileSize);
      }
    } catch (e, s) {
      if (wasNotRead(e)) rethrow;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'artwork',
        key: 'extract',
        context: 'reading the embedded cover of $fileName',
      );
    }
    return null;
  }

  // ─── M4A / MP4 ─────────────────────────────────────────────────────────────

  /// Finds artwork in M4A by scanning atoms: moov → udta → meta → ilst → covr → data
  static Future<Uint8List?> _extractM4a(
    Future<Uint8List> Function(int, int) read,
    int fileSize,
  ) async {
    // Find 'moov' atom at top level
    final moovPos = await findAtom(read, 0, fileSize, 'moov');
    if (moovPos == null) return null;

    final moovHeader = await read(moovPos, 8);
    final moovSize = readUint32(moovHeader, 0);
    final moovEnd = moovPos + moovSize;

    // Navigate: moov → udta → meta → ilst → covr
    // Fallback: moov → meta → ilst → covr (no udta wrapper)
    int? ilstPos;

    ilstPos = await findIlst(read, moovPos, moovEnd);

    // Fallback: search inside trak atoms
    if (ilstPos == null) {
      int trakSearch = moovPos + 8;
      while (trakSearch + 8 <= moovEnd && ilstPos == null) {
        final trakPos = await findAtom(read, trakSearch, moovEnd, 'trak');
        if (trakPos == null) break;
        final trakSize = readUint32(await read(trakPos, 4), 0);
        ilstPos = await findIlst(read, trakPos, trakPos + trakSize);
        trakSearch = trakPos + trakSize;
      }
    }

    if (ilstPos == null) return null;

    final ilstSize = readUint32(await read(ilstPos, 4), 0);
    int? pos = await findAtom(read, ilstPos + 8, ilstPos + ilstSize, 'covr');
    if (pos == null) return null;

    final covrSize = readUint32(await read(pos, 4), 0);
    pos = await findAtom(read, pos + 8, pos + covrSize, 'data');
    if (pos == null) return null;

    final dataSize = readUint32(await read(pos, 4), 0);
    // 'data' atom: 8 byte header + 8 bytes (type flags + locale) + image bytes
    final imageSize = dataSize - 16;
    if (imageSize <= 0 || imageSize > 10 * 1024 * 1024) {
      return null; // sanity: max 10MB
    }

    return await read(pos + 16, imageSize);
  }

  // ─── MP3 (ID3v2) ──────────────────────────────────────────────────────────

  static Future<Uint8List?> _extractMp3(
    Future<Uint8List> Function(int, int) read,
    int fileSize,
  ) async {
    if (fileSize < 10) return null;
    final header = await read(0, 10);

    // Check "ID3" marker
    if (header[0] != 0x49 || header[1] != 0x44 || header[2] != 0x33) {
      return null;
    }

    // Synchsafe integer for tag size (bytes 6-9)
    final tagSize =
        (header[6] << 21) | (header[7] << 14) | (header[8] << 7) | header[9];

    if (tagSize <= 0 || tagSize > fileSize) return null;

    // Read the entire ID3 tag
    final tagData = await read(10, tagSize);

    // Find APIC frame
    for (final (id, data) in id3Frames(
      tagData,
      version: header[3],
      flags: header[5],
    )) {
      if (id == 'APIC' || id == 'PIC') return _parseApicData(data, header[3]);
    }
    return null;
  }

  /// The cover of an ID3 tag that does not stand at the start of its file.
  static Future<Uint8List?> _id3PictureAt(
    Future<Uint8List> Function(int, int) read,
    int fileSize,
    int offset,
  ) async {
    final tag = await readId3At(read, fileSize, offset, limit: maxTagBytes);
    if (tag == null) return null;
    for (final (id, data) in id3Frames(
      tag.body,
      version: tag.header[3],
      flags: tag.header[5],
    )) {
      if (id == 'APIC' || id == 'PIC') {
        return _parseApicData(data, tag.header[3]);
      }
    }
    return null;
  }

  // ─── WavPack ──────────────────────────────────────────────────────────────

  static Future<Uint8List?> _extractWavPack(
    Future<Uint8List> Function(int, int) read,
    int fileSize,
  ) async {
    final items = await readApeItems(read, fileSize, limit: maxTagBytes);
    final cover = items['COVER ART (FRONT)']?.value;
    if (cover == null) return null;
    // The file's name stands before it, up to a zero.
    final name = cover.indexOf(0);
    if (name < 0 || name + 1 >= cover.length) return null;
    return Uint8List.sublistView(cover, name + 1);
  }

  static Uint8List? _parseApicData(Uint8List data, int version) {
    if (data.isEmpty) return null;
    final encoding = data[0];
    int pos;
    if (version >= 3) {
      // encoding(1) + MIME type (latin1, null-terminated whatever the
      // encoding) + picture type(1) + description
      pos = 1;
      while (pos < data.length && data[pos] != 0) {
        pos++;
      }
      pos++; // skip null
      pos++; // skip picture type byte
    } else {
      // v2.2: encoding(1) + image format(3) + pic type(1) + description
      pos = 1 + 3 + 1;
    }
    // The description is terminated in its own encoding: one zero byte for
    // latin1 / UTF-8, a two-byte zero code unit for UTF-16 (1, 2). Stopping
    // at the first zero byte of a UTF-16 description would leave part of it
    // in front of the image.
    if (encoding == 1 || encoding == 2) {
      while (pos + 1 < data.length && (data[pos] != 0 || data[pos + 1] != 0)) {
        pos += 2;
      }
      pos += 2;
    } else {
      while (pos < data.length && data[pos] != 0) {
        pos++;
      }
      pos++;
    }
    if (pos >= data.length) return null;
    return data.sublist(pos);
  }

  // ─── FLAC ─────────────────────────────────────────────────────────────────

  static Future<Uint8List?> _extractFlac(
    Future<Uint8List> Function(int, int) read,
    int fileSize,
  ) async {
    await for (final (:type, :offset, :size) in flacBlocks(read, fileSize)) {
      if (type == 6) return _parseFlacPicture(await read(offset, size));
    }
    return null;
  }

  static Uint8List? _parseFlacPicture(Uint8List data) {
    if (data.length < 32) return null;
    int pos = 4; // skip picture type (4 bytes)
    final mimeLen = readUint32(data, pos);
    pos += 4 + mimeLen;
    final descLen = readUint32(data, pos);
    pos += 4 + descLen;
    pos += 16; // width, height, depth, colors (4 bytes each)
    final picLen = readUint32(data, pos);
    pos += 4;
    if (pos + picLen > data.length) return null;
    return data.sublist(pos, pos + picLen);
  }

  // ─── Ogg (Vorbis / Opus) ───────────────────────────────────────────────────

  /// Finds the cover in the comment header of an Ogg Vorbis or Opus stream:
  /// a `METADATA_BLOCK_PICTURE` comment, base64 of a FLAC PICTURE block.
  ///
  /// The comment header is the stream's second packet, and with a cover in
  /// it that packet spans many pages ([readOggHeaderPackets] reassembles
  /// it). This reader reads ahead itself, so the packets are read as asked.
  static Future<Uint8List?> _extractOgg(
    Future<Uint8List> Function(int, int) read,
    int fileSize,
  ) async {
    final packets = await readOggHeaderPackets(read, fileSize, readAhead: 0);
    if (packets == null) return null;
    final flac =
        packets[0].length > 5 &&
        ascii.decode(packets[0].sublist(1, 5), allowInvalid: true) == 'FLAC';
    return _pictureFromOggComments(packets[1], flac: flac);
  }

  static Uint8List? _pictureFromOggComments(
    Uint8List packet, {
    required bool flac,
  }) {
    // Vorbis: "\x03vorbis"; Opus: "OpusTags"; FLAC: the four bytes of its
    // block. The comment list that follows always has the same layout.
    final int start;
    if (flac) {
      start = 4;
    } else if (packet.length >= 7 &&
        packet[0] == 3 &&
        ascii.decode(packet.sublist(1, 7), allowInvalid: true) == 'vorbis') {
      start = 7;
    } else if (packet.length >= 8 &&
        ascii.decode(packet.sublist(0, 8), allowInvalid: true) == 'OpusTags') {
      start = 8;
    } else {
      return null;
    }
    final view = ByteData.sublistView(packet);
    var pos = start;
    if (pos + 4 > packet.length) return null;
    pos += 4 + view.getUint32(pos, Endian.little); // vendor string
    if (pos + 4 > packet.length) return null;
    final count = view.getUint32(pos, Endian.little);
    pos += 4;
    for (var i = 0; i < count && pos + 4 <= packet.length; i++) {
      final len = view.getUint32(pos, Endian.little);
      pos += 4;
      if (pos + len > packet.length) return null;
      final comment = Uint8List.sublistView(packet, pos, pos + len);
      pos += len;
      final eq = comment.indexOf(0x3D); // '='
      if (eq <= 0) continue;
      final key = ascii
          .decode(comment.sublist(0, eq), allowInvalid: true)
          .toUpperCase();
      if (key != 'METADATA_BLOCK_PICTURE') continue;
      try {
        final block = base64.decode(
          ascii.decode(comment.sublist(eq + 1), allowInvalid: true).trim(),
        );
        return _parseFlacPicture(block);
      } on FormatException {
        return null;
      }
    }
    return null;
  }
}
