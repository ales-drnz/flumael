import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

/// Pictures friends exchange: the covers of what they play and their
/// avatars. Small square JPEGs (256 px a side), named by an opaque key
/// ([isFriendImageKey]) — a cover's key is a hash of the sender's artwork
/// reference, an avatar's a hash of its bytes — so no server or item id
/// ever leaves a device.
///
/// Pure Dart + dart:io, like the rest of the friends protocol.

/// The most a received picture may weigh. A 256 px JPEG is
/// ~10–30 KB; anything far over it is not one of ours and is dropped.
const int friendImageMaxBytes = 128 * 1024;

final RegExp _keyPattern = RegExp(r'^[0-9a-f]{16}$');

/// Whether [key] is a picture key: 16 lower-case hex digits. Keys become
/// file names, so nothing else is accepted from the network.
bool isFriendImageKey(Object? key) =>
    key is String && _keyPattern.hasMatch(key);

/// The key of [s]: the first 16 hex digits of its SHA-1.
String friendImageKeyOf(String s) => friendImageKeyOfBytes(utf8.encode(s));

/// The key of a picture's bytes (an avatar is named by its content, so a
/// receiver can check it got what it asked for).
String friendImageKeyOfBytes(List<int> bytes) =>
    crypto.sha1.convert(bytes).toString().substring(0, 16);

/// The most pixels a side a received picture may have. The weight says
/// nothing about them: 30 KB of PNG can unfold into a gigabyte.
const int friendImageMaxSide = 1024;

/// Whether [bytes] are a JPEG or a PNG that says how large it is, and is no
/// larger than [friendImageMaxSide].
bool looksLikeFriendImage(Uint8List bytes) {
  if (bytes.length < 8) return false;
  final jpeg = bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
  final png =
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47;
  final size = png
      ? _pngSize(bytes)
      : jpeg
      ? _jpegSize(bytes)
      : null;
  return size != null &&
      size.$1 > 0 &&
      size.$2 > 0 &&
      size.$1 <= friendImageMaxSide &&
      size.$2 <= friendImageMaxSide;
}

(int, int)? _pngSize(Uint8List b) {
  if (b.length < 24) return null;
  final d = ByteData.sublistView(b);
  return (d.getUint32(16), d.getUint32(20));
}

/// From the first frame header. A picture may hold several, and a decoder
/// might read another: one that does is refused.
(int, int)? _jpegSize(Uint8List b) {
  (int, int)? size;
  var i = 2;
  while (i + 4 <= b.length) {
    if (b[i] != 0xFF) return size;
    final marker = b[i + 1];
    if (marker == 0xFF) {
      i++;
      continue;
    }
    // The scan: what follows are the pixels.
    if (marker == 0xDA || marker == 0xD9) return size;
    final length = (b[i + 2] << 8) | b[i + 3];
    if (length < 2) return null;
    final frame =
        marker >= 0xC0 &&
        marker <= 0xCF &&
        marker != 0xC4 &&
        marker != 0xC8 &&
        marker != 0xCC;
    if (frame) {
      if (size != null || i + 9 > b.length) return null;
      size = ((b[i + 7] << 8) | b[i + 8], (b[i + 5] << 8) | b[i + 6]);
    }
    i += 2 + length;
  }
  return size;
}

/// A picture as it arrives (base64), or null when it is not one: too
/// large, not base64, not a JPEG or PNG.
Uint8List? decodeFriendImage(Object? b64) {
  if (b64 is! String) return null;
  // Base64 is 4 characters per 3 bytes: refuse before decoding.
  if (b64.length > (friendImageMaxBytes * 4 / 3).ceil() + 4) return null;
  final Uint8List bytes;
  try {
    bytes = base64Decode(b64);
  } catch (_) {
    return null; // Not base64: not a picture.
  }
  if (bytes.length > friendImageMaxBytes) return null;
  return looksLikeFriendImage(bytes) ? bytes : null;
}

/// An avatar as it arrives (base64) for [key], or null: not a picture
/// ([decodeFriendImage]), or not the picture [key] names — an avatar's key
/// is a hash of its bytes, so a peer cannot pass off other bytes under it.
Uint8List? decodeFriendAvatar(String key, Object? b64) {
  final bytes = decodeFriendImage(b64);
  if (bytes == null || friendImageKeyOfBytes(bytes) != key) return null;
  return bytes;
}

/// Whether [bytes], fetched as [key]'s avatar, are it: small, a JPEG or
/// PNG, and hashing to [key].
bool isFriendAvatar(String key, Uint8List bytes) =>
    bytes.length <= friendImageMaxBytes &&
    looksLikeFriendImage(bytes) &&
    friendImageKeyOfBytes(bytes) == key;

/// Pictures on disk, by key: `<dir>/<key>.jpg`, written atomically, at most
/// [maxFiles] of them (the least recently used go first), with the last
/// [memory] read kept in memory for widgets that ask synchronously.
class FriendImageStore {
  FriendImageStore(this.dir, {this.maxFiles = 400, this.memory = 64});

  final Directory dir;
  final int maxFiles;
  final int memory;

  final LinkedHashMap<String, Uint8List> _mem = LinkedHashMap();
  final Map<String, Future<Uint8List?>> _reads = {};
  int _tmp = 0;
  int? _count;

  File _file(String key) => File('${dir.path}/$key.jpg');

  /// The picture, if it is in memory.
  Uint8List? peek(String key) {
    final b = _mem.remove(key);
    if (b != null) _mem[key] = b;
    return b;
  }

  /// The picture, from memory or disk; null when there is none.
  Future<Uint8List?> read(String key) {
    if (!isFriendImageKey(key)) return Future.value();
    final m = peek(key);
    if (m != null) return Future.value(m);
    // A block body: `=> _reads.remove(key)` would hand back this very
    // future, and `whenComplete` would wait on itself for ever.
    return _reads[key] ??= _readDisk(key).whenComplete(() {
      _reads.remove(key);
    });
  }

  Future<Uint8List?> _readDisk(String key) async {
    final f = _file(key);
    try {
      final stat = await f.stat();
      if (stat.type != FileSystemEntityType.file) return null;
      final bytes = await f.readAsBytes();
      _remember(key, bytes);
      // Eviction goes by last use: move the time on, at most once a day.
      if (DateTime.now().difference(stat.modified) > const Duration(days: 1)) {
        f.setLastModified(DateTime.now()).ignore();
      }
      return bytes;
    } catch (_) {
      return null; // Gone or unreadable: no picture.
    }
  }

  /// Whether the picture is in memory or on disk.
  Future<bool> contains(String key) async {
    if (!isFriendImageKey(key)) return false;
    if (_mem.containsKey(key)) return true;
    try {
      return await _file(key).exists();
    } catch (_) {
      return false;
    }
  }

  /// Keeps [bytes] as [key]. Refuses a bad key or an oversized picture.
  Future<bool> put(String key, Uint8List bytes) async {
    if (!isFriendImageKey(key) || bytes.length > friendImageMaxBytes) {
      return false;
    }
    _remember(key, bytes);
    await dir.create(recursive: true);
    final target = _file(key);
    final existed = await target.exists();
    final tmp = File('${target.path}.${_tmp++}.tmp');
    await tmp.writeAsBytes(bytes);
    await tmp.rename(target.path);
    if (!existed) {
      _count = (_count ?? await _countFiles()) + 1;
      if (_count! > maxFiles) await prune();
    }
    return true;
  }

  /// Deletes [key]'s picture.
  Future<void> remove(String key) async {
    if (!isFriendImageKey(key)) return;
    _mem.remove(key);
    try {
      await _file(key).delete();
      if (_count != null) _count = _count! - 1;
    } catch (_) {
      // Not there: nothing to delete.
    }
  }

  /// Deletes the least recently used pictures down to [maxFiles].
  Future<void> prune() async {
    final files = <(File, DateTime)>[];
    try {
      await for (final e in dir.list()) {
        if (e is File && e.path.endsWith('.jpg')) {
          files.add((e, (await e.stat()).modified));
        }
      }
    } catch (_) {
      return; // No directory yet: nothing to prune.
    }
    _count = files.length;
    if (files.length <= maxFiles) return;
    files.sort((a, b) => a.$2.compareTo(b.$2));
    for (final (f, _) in files.take(files.length - maxFiles)) {
      final name = f.uri.pathSegments.last;
      _mem.remove(name.substring(0, name.length - 4));
      try {
        await f.delete();
      } catch (_) {
        // Already gone.
      }
    }
    _count = maxFiles;
  }

  Future<int> _countFiles() async {
    var n = 0;
    try {
      await for (final e in dir.list()) {
        if (e is File && e.path.endsWith('.jpg')) n++;
      }
    } catch (_) {
      return 0; // No directory yet.
    }
    return n;
  }

  void _remember(String key, Uint8List bytes) {
    _mem.remove(key);
    _mem[key] = bytes;
    while (_mem.length > memory) {
      _mem.remove(_mem.keys.first);
    }
  }
}
