import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;

import 'package:ffi/ffi.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The disk the downloads are on, in bytes.
@immutable
class DeviceSpace {
  const DeviceSpace({
    required this.free,
    required this.total,
    int? freeForAutomatic,
  }) : freeForAutomatic = freeForAutomatic ?? free;

  /// For what the user asks for.
  final int free;

  /// For what the app saves by itself: Apple's systems give it less. The same
  /// as [free] elsewhere.
  final int freeForAutomatic;
  final int total;

  static const int _gb = 1024 * 1024 * 1024;

  /// What always stays free: a twentieth of the disk, between 1 and 10 GB. A
  /// full disk stops the rest of the device, not only this app.
  int get reserve => (total ~/ 20).clamp(_gb, 10 * _gb);

  /// What downloads may take.
  int get room => math.max(0, free - reserve);
  int get roomForAutomatic =>
      math.max(0, math.min(free, freeForAutomatic) - reserve);

  @override
  bool operator ==(Object other) =>
      other is DeviceSpace &&
      other.free == free &&
      other.freeForAutomatic == freeForAutomatic &&
      other.total == total;

  @override
  int get hashCode => Object.hash(free, freeForAutomatic, total);

  @override
  String toString() => 'DeviceSpace($free of $total)';
}

/// Reads the disk now: what a download asks before it writes. Null when it
/// cannot be known, and then nothing is held back.
final deviceSpaceReaderProvider = Provider<Future<DeviceSpace?> Function()>(
  (_) => readDeviceSpace,
);

/// The disk, for the interface to show; read again with
/// `CacheController.refresh`.
final deviceSpaceProvider = FutureProvider.autoDispose<DeviceSpace?>(
  (ref) => ref.watch(deviceSpaceReaderProvider)(),
);

const _channel = MethodChannel('flumael/device_space');

/// The disk of the folder the downloads are in.
Future<DeviceSpace?> readDeviceSpace() async {
  try {
    final path = (await ServerStoragePaths.persistentRoot()).path;
    if (Platform.isWindows) return _windows(path);
    if (Platform.isLinux && sizeOf<IntPtr>() == 8) return _linux(path);
    if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
      // The free bytes for what was asked for, for the rest, and all of them.
      final read = await _channel.invokeListMethod<int>('read', path);
      if (read == null || read.length != 3) return null;
      return _checked(read[0], read[2], read[1]);
    }
    return null;
  } catch (e, s) {
    ErrorReporter.reportOnce(
      e,
      s,
      source: 'storage',
      key: 'device-space',
      context: 'reading the free space of the device',
    );
    return null;
  }
}

DeviceSpace? _checked(int free, int total, [int? automatic]) =>
    free < 0 || total <= 0 || (automatic ?? 0) < 0
    ? null
    : DeviceSpace(free: free, total: total, freeForAutomatic: automatic);

/// `statvfs`, whose structure is the same on every 64 bit Linux: two unsigned
/// longs (the block, the fragment), then the blocks, those free and those free
/// to who is not root.
DeviceSpace? _linux(String path) {
  final statvfs = DynamicLibrary.process()
      .lookupFunction<
        Int32 Function(Pointer<Utf8>, Pointer<Uint64>),
        int Function(Pointer<Utf8>, Pointer<Uint64>)
      >('statvfs');
  return using((arena) {
    // 112 bytes, and room to spare.
    final buffer = arena<Uint64>(64);
    if (statvfs(path.toNativeUtf8(allocator: arena), buffer) != 0) return null;
    final fragment = buffer[1];
    return _checked(buffer[4] * fragment, buffer[2] * fragment);
  });
}

/// The bytes free to this user, whose quota may be less than the disk.
DeviceSpace? _windows(String path) {
  final read = DynamicLibrary.open('kernel32.dll')
      .lookupFunction<
        Int32 Function(
          Pointer<Utf16>,
          Pointer<Uint64>,
          Pointer<Uint64>,
          Pointer<Uint64>,
        ),
        int Function(
          Pointer<Utf16>,
          Pointer<Uint64>,
          Pointer<Uint64>,
          Pointer<Uint64>,
        )
      >('GetDiskFreeSpaceExW');
  return using((arena) {
    final free = arena<Uint64>();
    final total = arena<Uint64>();
    final done = read(
      path.toNativeUtf16(allocator: arena),
      free,
      total,
      nullptr,
    );
    return done == 0 ? null : _checked(free.value, total.value);
  });
}
