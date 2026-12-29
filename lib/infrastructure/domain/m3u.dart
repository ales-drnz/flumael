import 'dart:convert';
import 'dart:typed_data';

/// Playlists as files: `.m3u` and `.m3u8`, a path a line.
abstract final class M3u {
  static const extensions = {'.m3u', '.m3u8'};

  /// One larger is not a playlist.
  static const maxBytes = 1024 * 1024;
  static const maxEntries = 10000;

  /// The paths in [bytes], as they are written. Addresses are left out.
  static List<String> entries(Uint8List bytes) {
    String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      text = latin1.decode(bytes);
    }
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final out = <String>[];
    for (final raw in const LineSplitter().convert(text)) {
      if (out.length == maxEntries) break;
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line.toLowerCase().startsWith('file:')) {
        try {
          out.add(Uri.parse(line).toFilePath(windows: false));
        } catch (_) {
          // Not a path after all: like any other line that names no song.
        }
      } else if (!line.contains('://')) {
        out.add(line);
      }
    }
    return out;
  }

  /// [tracks] as a playlist file.
  static Uint8List encode(
    Iterable<({String path, String title, String? artist, int? seconds})>
    tracks,
  ) {
    // A name with a line break in it would read as two lines.
    String plain(String s) => s.replaceAll(RegExp(r'[\r\n]+'), ' ');
    final out = StringBuffer('#EXTM3U\n');
    for (final t in tracks) {
      if (t.path.contains('\n') || t.path.contains('\r')) continue;
      final name = [?t.artist, t.title].map(plain).join(' - ');
      out
        ..write('#EXTINF:${t.seconds ?? -1},$name\n')
        ..write('${t.path}\n');
    }
    return utf8.encode('$out');
  }

  static const _idStart = 'm3u-';

  /// The id of the playlist a library's file is shown as.
  static String idOf(String hash) => '$_idStart$hash';

  /// Whether a playlist is a file of the library, which is only read.
  static bool isFile(String playlistId) => playlistId.startsWith(_idStart);
}
