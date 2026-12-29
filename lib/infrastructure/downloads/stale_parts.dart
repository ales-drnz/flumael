import 'dart:io';

import 'package:path/path.dart' as p;

/// A partial download: the app's own `<song>.part` (HTTP), dart_smb2's
/// `<song>.part-<hex>`, and the `<song>.part.part-<hex>` that earlier builds
/// may have left.
final RegExp _partName = RegExp(r'\.part(-[0-9a-f]+)?$');

/// Whether [path] names a partial download (see [_partName]).
bool isDownloadPart(String path) => _partName.hasMatch(path);

/// Whether [path] is one of the files a download of [target] writes beside
/// it (`<target>.part`, `<target>.part-<hex>`, ...).
///
/// Compares the folder and the name rather than the raw strings: a target
/// is built with `/` over a platform root, and on Windows that root and a
/// listed file use `\`, so the same file can be spelled with either
/// separator. [context] is for tests (`p.windows`); it defaults to the
/// platform's.
bool isPartOf(String path, String target, {p.Context? context}) {
  final ctx = context ?? p.context;
  return ctx.basename(path).startsWith('${ctx.basename(target)}.') &&
      ctx.equals(ctx.dirname(path), ctx.dirname(target));
}

/// Deletes the partial downloads under [dir] that no running download
/// writes, and returns how many went.
///
/// A download killed with the app (or crashed) leaves its partial file
/// behind, and nothing else removes it: the cache controller counts and
/// evicts audio extensions only. [inUse] answers for a running download's
/// files; [partsOf], when given, limits the sweep to the files a download
/// of that target writes ([isPartOf]: one song's leftovers). Never throws: a
/// file that cannot be listed or deleted stays for the next sweep.
Future<int> removeStaleDownloadParts(
  Directory dir, {
  required bool Function(String path) inUse,
  String? partsOf,
  bool recursive = true,
}) async {
  var removed = 0;
  try {
    if (!await dir.exists()) return 0;
    await for (final entity in dir.list(
      recursive: recursive,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      final path = entity.path;
      if (partsOf != null && !isPartOf(path, partsOf)) continue;
      if (!isDownloadPart(path) || inUse(path)) continue;
      try {
        await entity.delete();
        removed++;
      } catch (_) {}
    }
  } catch (_) {}
  return removed;
}
