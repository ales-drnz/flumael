part of 'metadata_extractor.dart';

// ─── M4A / MP4 ─────────────────────────────────────────────────────────────

/// Read moov atom header and build a memory-backed reader when possible.
/// Returns null if moov is not found.
Future<(_Reader mRead, int moovPos, int moovEnd, int moovSize)?> _openMoov(
  _Reader read,
  int fileSize,
) async {
  final moovPos = await findAtom(read, 0, fileSize, 'moov');
  if (moovPos == null) return null;

  final moovHeader = await read(moovPos, 8);
  int moovSize = readUint32(moovHeader, 0);
  if (moovSize == 1 && moovPos + 16 <= fileSize) {
    final ext = await read(moovPos + 8, 8);
    moovSize = readUint64(ext, 0);
  }
  if (moovSize < 8) return null;

  // Small moov (≤1MB): read all in one I/O and parse from memory.
  // Large moov (embedded artwork): use targeted reads.
  _Reader mRead;
  if (moovSize <= 1024 * 1024) {
    final moovData = await read(moovPos, moovSize);
    mRead = (int offset, int len) async {
      final local = offset - moovPos;
      if (local >= 0 && local + len <= moovData.length) {
        return moovData.sublist(local, local + len);
      }
      return read(offset, len);
    };
  } else {
    mRead = read;
  }
  return (mRead, moovPos, moovPos + moovSize, moovSize);
}

/// Locate ilst inside moov, searching udta→meta→ilst then trak fallbacks.
Future<int?> _locateIlst(_Reader mRead, int moovPos, int moovEnd) async {
  int? ilstPos = await findIlst(mRead, moovPos, moovEnd);
  if (ilstPos != null) return ilstPos;

  // Fallback: search inside trak atoms
  int trakSearch = moovPos + 8;
  while (trakSearch + 8 <= moovEnd) {
    final trakPos = await findAtom(mRead, trakSearch, moovEnd, 'trak');
    if (trakPos == null) break;
    final trakSize = readUint32(await mRead(trakPos, 4), 0);
    ilstPos = await findIlst(mRead, trakPos, trakPos + trakSize);
    if (ilstPos != null) return ilstPos;
    trakSearch = trakPos + trakSize;
  }
  return null;
}

Future<AudioMetadata> _extractM4a(_Reader read, int fileSize) async {
  final moov = await _openMoov(read, fileSize);
  if (moov == null) return const AudioMetadata();
  final (mRead, moovPos, moovEnd, moovSize) = moov;

  // ── Duration from mvhd ────────────────────────────────────────────────
  int? durationMs;
  final mvhdPos = await findAtom(mRead, moovPos + 8, moovEnd, 'mvhd');
  if (mvhdPos != null) {
    durationMs = await _parseMvhd(mRead, mvhdPos);
  }

  // ── Audio properties from trak → mdia → minf → stbl → stsd ───────────
  int? m4aSampleRate, m4aBitDepth, m4aChannels;
  final trakPos = await findAtom(mRead, moovPos + 8, moovEnd, 'trak');
  if (trakPos != null) {
    final props = await _parseStsd(mRead, trakPos);
    if (props != null) {
      (m4aSampleRate, m4aBitDepth, m4aChannels) = props;
    }
  }

  // ── Tags from ilst ───────────────────────────────────────────────────
  final ilstPos = await _locateIlst(mRead, moovPos, moovEnd);
  if (ilstPos == null) {
    return AudioMetadata(
      durationMs: durationMs,
      sampleRate: m4aSampleRate,
      bitDepth: m4aBitDepth,
      channels: m4aChannels,
    );
  }

  final ilstRead = await _buildIlstReader(mRead, ilstPos, moovSize);
  final ilstSize = readUint32(await ilstRead(ilstPos, 4), 0);
  final ilstEnd = ilstPos + ilstSize;

  String? title, artist, albumArtist, album, genre, lyrics, composer, dateStr;
  int? year, trackNumber, discNumber;
  var compilation = false;

  int offset = ilstPos + 8;
  while (offset + 8 <= ilstEnd) {
    final header = await ilstRead(offset, 8);
    final size = readUint32(header, 0);
    final type = String.fromCharCodes(header.sublist(4, 8));
    if (size < 8) break;

    switch (type) {
      case '©nam':
        title = await _readIlstString(ilstRead, offset, size);
      case '©ART':
        artist = await _readIlstString(ilstRead, offset, size);
      case 'aART':
        albumArtist = await _readIlstString(ilstRead, offset, size);
      case '©alb':
        album = await _readIlstString(ilstRead, offset, size);
      case '©gen':
        genre = await _readIlstString(ilstRead, offset, size);
      case '©wrt':
        composer = await _readIlstString(ilstRead, offset, size);
      case '©day':
        dateStr = await _readIlstString(ilstRead, offset, size);
        if (dateStr != null) year = _parseYear(dateStr);
      case 'trkn':
        trackNumber = await _readIlstUint16(ilstRead, offset, size);
      case 'disk':
        discNumber = await _readIlstUint16(ilstRead, offset, size);
      case 'cpil':
        compilation = await _readIlstFlag(ilstRead, offset, size);
      case '©lyr':
        lyrics = await _readIlstString(ilstRead, offset, size);
    }
    offset += size;
  }

  return AudioMetadata(
    title: title,
    artist: artist,
    albumArtist: albumArtist,
    album: album,
    genre: genre,
    year: year,
    releaseDate: _parseDate(dateStr),
    composer: composer,
    trackNumber: trackNumber,
    discNumber: discNumber,
    durationMs: durationMs,
    sampleRate: m4aSampleRate,
    bitDepth: m4aBitDepth,
    channels: m4aChannels,
    bitrate: _computeBitrate(fileSize, durationMs),
    lyrics: lyrics,
    compilation: compilation,
  );
}

/// Navigate trak → mdia → minf → stbl → stsd to extract audio properties.
Future<(int sampleRate, int bitDepth, int channels)?> _parseStsd(
  _Reader mRead,
  int trakPos,
) async {
  final trakSize = readUint32(await mRead(trakPos, 4), 0);
  final trakEnd = trakPos + trakSize;

  final mdiaPos = await findAtom(mRead, trakPos + 8, trakEnd, 'mdia');
  if (mdiaPos == null) return null;
  final mdiaSize = readUint32(await mRead(mdiaPos, 4), 0);

  final minfPos = await findAtom(
    mRead,
    mdiaPos + 8,
    mdiaPos + mdiaSize,
    'minf',
  );
  if (minfPos == null) return null;
  final minfSize = readUint32(await mRead(minfPos, 4), 0);

  final stblPos = await findAtom(
    mRead,
    minfPos + 8,
    minfPos + minfSize,
    'stbl',
  );
  if (stblPos == null) return null;
  final stblSize = readUint32(await mRead(stblPos, 4), 0);

  final stsdPos = await findAtom(
    mRead,
    stblPos + 8,
    stblPos + stblSize,
    'stsd',
  );
  if (stsdPos == null) return null;
  final stsdSize = readUint32(await mRead(stsdPos, 4), 0);
  if (stsdSize < 24) return null;

  final entryOffset = stsdPos + 16;
  if (entryOffset + 36 > stsdPos + stsdSize) return null;

  final entry = await mRead(entryOffset, 36);
  final entrySize = readUint32(entry, 0);
  final codecType = String.fromCharCodes(entry.sublist(4, 8));
  final channels = (entry[24] << 8) | entry[25];
  var bitDepth = (entry[26] << 8) | entry[27];
  final sampleRate = (entry[32] << 8) | entry[33];

  // ALAC: generic sampleSize is unreliable (often 16 for 24-bit).
  // Read real bitDepth from ALACSpecificConfig.
  if (codecType == 'alac' && entryOffset + entrySize <= stsdPos + stsdSize) {
    final alacPos = await findAtom(
      mRead,
      entryOffset + 36,
      entryOffset + entrySize,
      'alac',
    );
    if (alacPos != null) {
      // Config layout: 4 size + 4 type + 4 version + 4 frameLen + 1 compat + 1 bitDepth
      final cfg = await mRead(alacPos + 12, 6);
      if (cfg[5] > 0) bitDepth = cfg[5];
    }
  }

  return (sampleRate, bitDepth, channels);
}

/// Build a memory-backed reader for ilst metadata, skipping covr (artwork).
Future<_Reader> _buildIlstReader(
  _Reader mRead,
  int ilstPos,
  int moovSize,
) async {
  if (moovSize <= 1024 * 1024) return mRead;

  final ilstSize = readUint32(await mRead(ilstPos, 4), 0);
  final ilstEnd = ilstPos + ilstSize;

  // Scan for covr to know which range to skip
  int covrStart = ilstEnd, covrEnd = ilstEnd;
  int scanOffset = ilstPos + 8;
  while (scanOffset + 8 <= ilstEnd) {
    final h = await mRead(scanOffset, 8);
    final s = readUint32(h, 0);
    if (s < 8) break;
    if (String.fromCharCodes(h.sublist(4, 8)) == 'covr') {
      covrStart = scanOffset;
      covrEnd = scanOffset + s;
      break;
    }
    scanOffset += s;
  }

  // Bulk-read the metadata portion (typically <2KB)
  final preLen = covrStart - ilstPos;
  if (preLen <= 0 || preLen >= 65536) return mRead;

  final preCovr = await mRead(ilstPos, preLen);
  final postLen = ilstEnd - covrEnd;
  final Uint8List? postCovr = postLen > 0 && postLen < 65536
      ? await mRead(covrEnd, postLen)
      : null;

  return (int offset, int len) async {
    final pre = offset - ilstPos;
    if (pre >= 0 && pre + len <= preCovr.length) {
      return preCovr.sublist(pre, pre + len);
    }
    if (postCovr != null) {
      final post = offset - covrEnd;
      if (post >= 0 && post + len <= postCovr.length) {
        return postCovr.sublist(post, post + len);
      }
    }
    return mRead(offset, len);
  };
}

/// Parse mvhd atom → duration in milliseconds.
Future<int?> _parseMvhd(_Reader read, int mvhdPos) async {
  final header = await read(mvhdPos, 8);
  final mvhdSize = readUint32(header, 0);
  if (mvhdSize < 20) return null;

  // The whole of it in one read: 108 bytes, or 120 in version 1.
  final mvhd = await read(mvhdPos, math.min(mvhdSize, 120));
  final version = mvhd[8];

  final int timeScale, duration;
  if (version == 0) {
    timeScale = readUint32(mvhd, 20);
    duration = readUint32(mvhd, 24);
  } else {
    timeScale = readUint32(mvhd, 28);
    duration = readUint64(mvhd, 32);
  }

  if (timeScale <= 0) return null;
  return ((duration / timeScale) * 1000).round();
}

/// Read a string from an ilst sub-atom (type → data → string).
Future<String?> _readIlstString(_Reader read, int atomPos, int atomSize) async {
  final dataPos = await findAtom(read, atomPos + 8, atomPos + atomSize, 'data');
  if (dataPos == null) return null;

  final dataHeader = await read(dataPos, 8);
  final dataSize = readUint32(dataHeader, 0);
  final strLen = dataSize - 16; // 8 header + 8 type/locale flags
  if (strLen <= 0 || strLen > 100000) return null;

  final bytes = await read(dataPos + 16, strLen);
  return utf8.decode(bytes, allowMalformed: true).trim();
}

/// Read uint16 pair from ilst sub-atom (trkn, disk).
Future<int?> _readIlstUint16(_Reader read, int atomPos, int atomSize) async {
  final dataPos = await findAtom(read, atomPos + 8, atomPos + atomSize, 'data');
  if (dataPos == null) return null;

  final dataHeader = await read(dataPos, 8);
  final dataSize = readUint32(dataHeader, 0);
  if (dataSize < 18) return null;

  // Layout after 16-byte header+flags: [2 pad] [2 value] [2 total] [2 pad]
  final v = await read(dataPos + 16, 4);
  final value = (v[2] << 8) | v[3];
  return value > 0 ? value : null;
}

/// Whether an ilst sub-atom that holds one number (cpil) says yes.
Future<bool> _readIlstFlag(_Reader read, int atomPos, int atomSize) async {
  final dataPos = await findAtom(read, atomPos + 8, atomPos + atomSize, 'data');
  if (dataPos == null || dataPos + 17 > atomPos + atomSize) return false;
  final value = await read(dataPos + 16, 1);
  return value.isNotEmpty && value[0] != 0;
}

/// M4A lyrics-only: moov → ilst → ©lyr.
Future<String?> _extractM4aLyrics(_Reader read, int fileSize) async {
  final moov = await _openMoov(read, fileSize);
  if (moov == null) return null;
  final (mRead, moovPos, moovEnd, _) = moov;

  final ilstPos = await _locateIlst(mRead, moovPos, moovEnd);
  if (ilstPos == null) return null;

  final ilstSize = readUint32(await mRead(ilstPos, 4), 0);
  final ilstEnd = ilstPos + ilstSize;

  int offset = ilstPos + 8;
  while (offset + 8 <= ilstEnd) {
    final header = await mRead(offset, 8);
    final size = readUint32(header, 0);
    if (size < 8) break;
    if (String.fromCharCodes(header.sublist(4, 8)) == '©lyr') {
      return _readIlstString(mRead, offset, size);
    }
    offset += size;
  }
  return null;
}
