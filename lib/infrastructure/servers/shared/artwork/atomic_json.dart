import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Writes [json] to [path] through a file beside it and a rename, so a reader
/// never finds half of it. Synchronous: call it off the UI isolate.
void writeJsonAtomically(String path, Object json) {
  final tmp = File('$path.${pid}_${Random().nextInt(1 << 30)}.tmp');
  tmp.writeAsStringSync(jsonEncode(json));
  tmp.renameSync(path);
}
