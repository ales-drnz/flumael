part of 'metadata_extractor.dart';

// ─── Shared helpers ───────────────────────────────────────────────────────

/// Parse "2017", "2017-03-03", "2017/03/03" into 2017.
int? _parseYear(String s) {
  if (s.isEmpty) return null;
  final match = RegExp(r'(\d{4})').firstMatch(s);
  return match != null ? int.tryParse(match.group(1)!) : null;
}

/// Extract a full date string (e.g. "2024-11-25") from a date tag value.
/// Returns null if the string doesn't contain a full YYYY-MM-DD date.
String? _parseDate(String? s) {
  if (s == null || s.isEmpty) return null;
  final match = RegExp(r'(\d{4}[-/]\d{2}[-/]\d{2})').firstMatch(s);
  return match?.group(1)?.replaceAll('/', '-');
}

int? _computeBitrate(int fileSize, int? durationMs) {
  if (durationMs == null || durationMs <= 0) return null;
  return fileSize * 8 * 1000 ~/ durationMs;
}

int _readUint32LE(Uint8List data, int offset) =>
    data[offset] |
    (data[offset + 1] << 8) |
    (data[offset + 2] << 16) |
    (data[offset + 3] << 24);

int _readSynchsafe(Uint8List data, int offset) =>
    (data[offset] << 21) |
    (data[offset + 1] << 14) |
    (data[offset + 2] << 7) |
    data[offset + 3];

/// Whether a flag written as a word is on.
bool _saysYes(String? s) =>
    s != null && const {'1', 'true', 'yes'}.contains(s.trim().toLowerCase());
