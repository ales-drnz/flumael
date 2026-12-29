import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/shared/providers/retry_policy.dart';

/// Whether [error] is a read that was not answered, which says nothing of the
/// file: the parsers' own failures are tags that cannot be understood.
bool wasNotRead(Object error) =>
    error is FileSystemException ||
    error is Smb2Exception ||
    isNetworkFailure(error) ||
    isServerError(error) ||
    isRequestCancelled(error);

/// [read] kept to the [fileSize] bytes there are: a length written in a file is
/// anything, gigabytes too, and a reader makes room for what it is asked.
Future<Uint8List> Function(int offset, int length) withinFile(
  Future<Uint8List> Function(int offset, int length) read,
  int fileSize,
) => (offset, length) async {
  if (offset < 0 || offset >= fileSize || length <= 0) return Uint8List(0);
  return read(offset, math.min(length, fileSize - offset));
};
