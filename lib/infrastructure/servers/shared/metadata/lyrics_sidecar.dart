/// `.lrc` files beside the audio: finding, decoding and ranking them.
///
/// Pure Dart: the file system (local or SMB) comes in as a
/// [LyricsSidecarReader], so the rules here are tested without either.
///
/// **Precedence** ([chooseLyrics]): synced lyrics beat unsynced ones, and
/// between two synced texts the sidecar wins — a `.lrc` beside the file is
/// something the user (or a tool of theirs) put there on purpose and
/// can edit without retagging, so it is the likelier to be current; a
/// synced text inside the tags is rare and usually what a ripper found
/// once. Between two unsynced texts the tags win: they travel with the
/// file and were chosen by whoever tagged it. So: synced sidecar › synced
/// embedded › unsynced embedded › unsynced sidecar.
///
/// **Names**: `<basename>.lrc`, then `<basename>.LRC`. `<basename>.txt` is
/// not looked for: a `.txt` beside a track is as often a rip log or notes as
/// lyrics, and every extra name is another round trip on SMB.
library;

import 'dart:collection';
import 'dart:convert';

import 'package:flumael/infrastructure/domain/lyrics.dart';
import 'package:flutter/foundation.dart';

/// The largest sidecar read. A real `.lrc` is a few KB; anything this big is
/// not lyrics, and reading it would cost an SMB transfer for nothing.
const int lyricsSidecarMaxBytes = 256 * 1024;

/// Reads the file at [path] for a sidecar lookup.
///
/// Answers `null` when there is no such file, empty bytes when it exists
/// but is not to be read (larger than [maxBytes], empty), and throws for
/// anything else (a dropped connection): that is not "no sidecar".
typedef LyricsSidecarReader =
    Future<Uint8List?> Function(String path, int maxBytes);

/// The sidecar names to try for [audioPath], in order: the same basename
/// with `.lrc`, then `.LRC`. A path with no extension gets them appended.
List<String> lyricsSidecarPaths(String audioPath) {
  final stem = lyricsSidecarStem(audioPath);
  return ['$stem.lrc', '$stem.LRC'];
}

/// [audioPath] without its extension (`/` and `\` both end a directory).
String lyricsSidecarStem(String audioPath) {
  final slash = audioPath.lastIndexOf(RegExp(r'[/\\]'));
  final dot = audioPath.lastIndexOf('.');
  return dot > slash + 1 ? audioPath.substring(0, dot) : audioPath;
}

/// Whether [text] has at least one timestamped line, as the player's
/// parser reads it.
bool isSyncedLyrics(String? text) => parseLyrics(text).isSynced;

/// The lyrics to show, given a sidecar's text and the embedded one. See the
/// library comment for the order.
String? chooseLyrics({String? sidecar, String? embedded}) {
  if (sidecar != null && isSyncedLyrics(sidecar)) return sidecar;
  if (embedded != null && embedded.trim().isNotEmpty) return embedded;
  return sidecar;
}

/// Looks for the sidecar first and reads the tags only when it is not
/// synced — a synced sidecar wins whatever the tags say, and on SMB the
/// audio file's read is three round trips saved.
Future<String?> resolveLyrics({
  required Future<String?> Function() sidecar,
  required Future<String?> Function() embedded,
}) async {
  final fromSidecar = await sidecar();
  if (fromSidecar != null && isSyncedLyrics(fromSidecar)) return fromSidecar;
  return chooseLyrics(sidecar: fromSidecar, embedded: await embedded());
}

/// Decodes a lyrics file: UTF-8 with or without a BOM, UTF-16 LE/BE with a
/// BOM (or without one, when every other byte is zero), else Windows-1252 —
/// what Windows tools save "ANSI" text as, latin1 with printable characters
/// in 0x80–0x9F. Null for a file with no text.
String? decodeLyricsText(Uint8List bytes) {
  final String text;
  if (_startsWith(bytes, const [0xEF, 0xBB, 0xBF])) {
    text = utf8.decode(Uint8List.sublistView(bytes, 3), allowMalformed: true);
  } else if (_startsWith(bytes, const [0xFF, 0xFE])) {
    text = _utf16(Uint8List.sublistView(bytes, 2), littleEndian: true);
  } else if (_startsWith(bytes, const [0xFE, 0xFF])) {
    text = _utf16(Uint8List.sublistView(bytes, 2), littleEndian: false);
  } else if (_bomlessUtf16(bytes) case final littleEndian?) {
    text = _utf16(bytes, littleEndian: littleEndian);
  } else {
    text = _utf8OrWindows1252(bytes);
  }
  return text.trim().isEmpty ? null : text;
}

bool _startsWith(Uint8List bytes, List<int> prefix) {
  if (bytes.length < prefix.length) return false;
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[i] != prefix[i]) return false;
  }
  return true;
}

/// UTF-16 with no BOM: Latin text has a zero in every high byte. True for
/// little endian, false for big endian, null when it does not look so.
bool? _bomlessUtf16(Uint8List bytes) {
  if (bytes.length < 4 || bytes.length.isOdd) return null;
  var zeroEven = 0, zeroOdd = 0;
  for (var i = 0; i < bytes.length; i++) {
    if (bytes[i] == 0) i.isEven ? zeroEven++ : zeroOdd++;
  }
  final half = bytes.length ~/ 2;
  if (zeroOdd * 10 >= half * 9 && zeroEven * 10 < half) return true;
  if (zeroEven * 10 >= half * 9 && zeroOdd * 10 < half) return false;
  return null;
}

String _utf16(Uint8List bytes, {required bool littleEndian}) {
  final units = <int>[];
  for (var i = 0; i + 1 < bytes.length; i += 2) {
    units.add(
      littleEndian
          ? bytes[i] | (bytes[i + 1] << 8)
          : (bytes[i] << 8) | bytes[i + 1],
    );
  }
  // Code units: surrogate pairs come back together as one character.
  return String.fromCharCodes(units);
}

String _utf8OrWindows1252(Uint8List bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    final out = StringBuffer();
    for (final b in bytes) {
      out.writeCharCode(b >= 0x80 && b < 0xA0 ? _windows1252High[b - 0x80] : b);
    }
    return out.toString();
  }
}

/// Windows-1252 for 0x80–0x9F; the five bytes it leaves undefined keep
/// their latin1 meaning.
const List<int> _windows1252High = [
  0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F,
  0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178,
];

/// Finds and decodes the sidecar of an audio file, remembering for the
/// session which tracks have none.
///
/// A miss is remembered per audio path (at most [capacity], oldest
/// forgotten), so a track without a sidecar costs its round trips once per
/// session — on a NAS where most tracks have none, a lookup per track start
/// would otherwise be one or two failed opens each time. A sidecar added
/// while the app runs is therefore seen from the next launch (or a server
/// switch, which builds a new service). A failed read (a throw) is not a
/// miss and is not remembered.
class LyricsSidecarLookup {
  LyricsSidecarLookup({
    required this.read,
    Future<List<String>> Function(String audioPath)? candidates,
    this.capacity = 4096,
  }) : _candidates = candidates ?? ((p) async => lyricsSidecarPaths(p));

  final LyricsSidecarReader read;
  final Future<List<String>> Function(String audioPath) _candidates;
  final int capacity;

  final LinkedHashSet<String> _misses = LinkedHashSet<String>();

  /// Whether [audioPath] is remembered as having no sidecar.
  @visibleForTesting
  bool knownMissing(String audioPath) => _misses.contains(audioPath);

  /// The sidecar's text, or null when there is none worth reading.
  Future<String?> find(String audioPath) async {
    if (_misses.contains(audioPath)) return null;
    for (final path in await _candidates(audioPath)) {
      final bytes = await read(path, lyricsSidecarMaxBytes);
      if (bytes == null || bytes.isEmpty) continue;
      if (bytes.length > lyricsSidecarMaxBytes) continue;
      final text = decodeLyricsText(bytes);
      if (text != null) return text;
    }
    _misses.add(audioPath);
    if (_misses.length > capacity) _misses.remove(_misses.first);
    return null;
  }
}
