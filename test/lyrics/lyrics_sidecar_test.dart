import 'dart:convert';
import 'dart:typed_data';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/servers/samba/samba_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/metadata/lyrics_sidecar.dart';
import 'package:flutter_test/flutter_test.dart';

/// The `.lrc` sidecar rules shared by the local and SMB backends: names,
/// decoding, precedence and the session's memo of tracks without one.
const _synced = '[00:01.00]Prima riga\n[00:03.50]Seconda riga';
const _unsynced = 'Prima riga\nSeconda riga';

Uint8List _bytes(List<int> b) => Uint8List.fromList(b);

Uint8List _utf16(String s, {required bool littleEndian, bool bom = true}) {
  final out = <int>[];
  if (bom) out.addAll(littleEndian ? [0xFF, 0xFE] : [0xFE, 0xFF]);
  for (final u in s.codeUnits) {
    out.addAll(littleEndian ? [u & 0xFF, u >> 8] : [u >> 8, u & 0xFF]);
  }
  return _bytes(out);
}

void main() {
  group('names', () {
    test('same basename, .lrc then .LRC', () {
      expect(lyricsSidecarPaths('Music/A.B/01 Song.flac'), [
        'Music/A.B/01 Song.lrc',
        'Music/A.B/01 Song.LRC',
      ]);
    });

    test('a dot in a directory is not an extension', () {
      expect(lyricsSidecarStem('Music/A.B/Song'), 'Music/A.B/Song');
      expect(lyricsSidecarStem(r'C:\Mu.sic\Song.mp3'), r'C:\Mu.sic\Song');
      expect(lyricsSidecarStem('Music/.hidden'), 'Music/.hidden');
    });
  });

  group('decoding', () {
    const text = '[00:01.00]Perché più — €5';

    test('UTF-8 with and without a BOM', () {
      final plain = _bytes(utf8.encode(text));
      expect(decodeLyricsText(plain), text);
      expect(decodeLyricsText(_bytes([0xEF, 0xBB, 0xBF, ...plain])), text);
    });

    test('UTF-16 LE and BE with a BOM, surrogate pairs whole', () {
      const emoji = '$text 🎵';
      expect(decodeLyricsText(_utf16(emoji, littleEndian: true)), emoji);
      expect(decodeLyricsText(_utf16(emoji, littleEndian: false)), emoji);
    });

    test('UTF-16 without a BOM, by its zero bytes', () {
      const latin = '[00:01.00]Ciao a tutti';
      expect(
        decodeLyricsText(_utf16(latin, littleEndian: true, bom: false)),
        latin,
      );
      expect(
        decodeLyricsText(_utf16(latin, littleEndian: false, bom: false)),
        latin,
      );
    });

    test('not UTF-8: Windows-1252, latin1 above 0x9F', () {
      // "Perché più — €5" as Windows "ANSI": é ù are latin1, — € are 0x97 0x80.
      final ansi = _bytes([
        ...ascii.encode('[00:01.00]Perch'),
        0xE9,
        ...ascii.encode(' pi'),
        0xF9,
        0x20,
        0x97,
        0x20,
        0x80,
        ...ascii.encode('5'),
      ]);
      expect(decodeLyricsText(ansi), text);
    });

    test('no text is no lyrics', () {
      expect(decodeLyricsText(Uint8List(0)), isNull);
      expect(decodeLyricsText(_bytes(utf8.encode(' \n\r\n '))), isNull);
      expect(decodeLyricsText(_bytes([0xEF, 0xBB, 0xBF])), isNull);
    });
  });

  group('precedence', () {
    test('synced beats unsynced, the sidecar wins a tie of synced', () {
      const embeddedSynced = '[00:02.00]Dal tag';
      expect(chooseLyrics(sidecar: _synced, embedded: _unsynced), _synced);
      expect(chooseLyrics(sidecar: _synced, embedded: embeddedSynced), _synced);
      expect(
        chooseLyrics(sidecar: _unsynced, embedded: embeddedSynced),
        embeddedSynced,
      );
    });

    test('between unsynced texts the tags win; either alone is used', () {
      const tags = 'Dal tag';
      expect(chooseLyrics(sidecar: _unsynced, embedded: tags), tags);
      expect(chooseLyrics(sidecar: _unsynced), _unsynced);
      expect(chooseLyrics(embedded: tags), tags);
      expect(chooseLyrics(sidecar: _unsynced, embedded: '  '), _unsynced);
      expect(chooseLyrics(), isNull);
    });

    test('a synced sidecar answers without reading the tags', () async {
      var tagReads = 0;
      final lyrics = await resolveLyrics(
        sidecar: () async => _synced,
        embedded: () async {
          tagReads++;
          return 'Dal tag';
        },
      );
      expect(lyrics, _synced);
      expect(tagReads, 0);

      expect(
        await resolveLyrics(
          sidecar: () async => _unsynced,
          embedded: () async {
            tagReads++;
            return 'Dal tag';
          },
        ),
        'Dal tag',
      );
      expect(tagReads, 1);
    });
  });

  group('LyricsSidecarLookup', () {
    late Map<String, Uint8List> files;
    late List<String> reads;
    late LyricsSidecarLookup lookup;

    Future<Uint8List?> read(String path, int maxBytes) async {
      reads.add(path);
      final bytes = files[path];
      if (bytes == null) return null;
      return bytes.length > maxBytes ? Uint8List(0) : bytes;
    }

    setUp(() {
      files = {};
      reads = [];
      lookup = LyricsSidecarLookup(read: read, capacity: 2);
    });

    test('tries .lrc, then .LRC', () async {
      files['M/Song.LRC'] = _bytes(utf8.encode(_synced));
      expect(await lookup.find('M/Song.mp3'), _synced);
      expect(reads, ['M/Song.lrc', 'M/Song.LRC']);
    });

    test('a miss costs its reads once per session', () async {
      expect(await lookup.find('M/Song.mp3'), isNull);
      expect(reads, hasLength(2));
      expect(lookup.knownMissing('M/Song.mp3'), isTrue);
      expect(await lookup.find('M/Song.mp3'), isNull);
      expect(reads, hasLength(2));
    });

    test('a hit is not remembered as a miss and is read again', () async {
      files['M/Song.lrc'] = _bytes(utf8.encode(_synced));
      await lookup.find('M/Song.mp3');
      files['M/Song.lrc'] = _bytes(utf8.encode(_unsynced));
      expect(await lookup.find('M/Song.mp3'), _unsynced);
    });

    test('a file over the cap, or empty, is no sidecar', () async {
      files['M/Big.lrc'] = Uint8List(lyricsSidecarMaxBytes + 1);
      files['M/Empty.lrc'] = Uint8List(0);
      expect(await lookup.find('M/Big.mp3'), isNull);
      expect(await lookup.find('M/Empty.mp3'), isNull);
    });

    test('a failed read is not remembered as a miss', () async {
      var fail = true;
      final flaky = LyricsSidecarLookup(
        read: (path, max) async {
          if (fail) throw const Smb2Exception('dropped');
          return read(path, max);
        },
      );
      await expectLater(flaky.find('M/Song.mp3'), throwsA(isA<Exception>()));
      expect(flaky.knownMissing('M/Song.mp3'), isFalse);
      fail = false;
      files['M/Song.lrc'] = _bytes(utf8.encode(_synced));
      expect(await flaky.find('M/Song.mp3'), _synced);
    });

    test('the memo is bounded, oldest forgotten', () async {
      await lookup.find('M/A.mp3');
      await lookup.find('M/B.mp3');
      await lookup.find('M/C.mp3');
      expect(lookup.knownMissing('M/A.mp3'), isFalse);
      expect(lookup.knownMissing('M/B.mp3'), isTrue);
      expect(lookup.knownMissing('M/C.mp3'), isTrue);
    });
  });

  test('SMB: what a failed sidecar open means', () {
    expect(
      smbSidecarAbsence(Smb2ErrorType.notFound),
      SmbSidecarAbsence.missing,
    );
    expect(
      smbSidecarAbsence(Smb2ErrorType.notADirectory),
      SmbSidecarAbsence.missing,
    );
    expect(
      smbSidecarAbsence(Smb2ErrorType.accessDenied),
      SmbSidecarAbsence.unreadable,
    );
    // A connection failure is a failure, never "no sidecar".
    for (final type in [
      Smb2ErrorType.connection,
      Smb2ErrorType.timeout,
      Smb2ErrorType.io,
      Smb2ErrorType.unknown,
    ]) {
      expect(smbSidecarAbsence(type), isNull, reason: '$type');
    }
  });
}
