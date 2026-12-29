import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:dart_smb2/dart_smb2.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift/native.dart' show SqliteException;
import 'package:flumael/shared/providers/retry_policy.dart';

/// Why a track did not come, as far as what to do about it goes.
enum DownloadProblem {
  /// The server cannot be reached: the download waits, however long.
  away,

  /// The server answered that it cannot now, or broke off: worth a few more
  /// tries.
  busy,

  /// What came is not music: a network's sign-in page, or nothing at all.
  /// Worth a few more tries.
  notMusic,

  /// The device has no room left: the download waits.
  diskFull,

  /// The server no longer has the track.
  missing,

  /// The server does not let this user have it.
  refused,

  /// Anything else.
  other;

  /// Whether the same track is asked for again, a few times.
  bool get worthRetrying => this == busy || this == notMusic;
}

/// What the user is told of downloads that did not come: the words are the
/// interface's.
class DownloadFailure {
  const DownloadFailure({
    required this.problem,
    required this.name,
    this.count = 1,
    this.detail = '',
  });

  final DownloadProblem problem;

  /// The track, the first one of them with a [count] over one.
  final String name;
  final int count;

  /// The technical side, for *Copy details*: stripped of addresses.
  final String detail;

  @override
  String toString() => 'DownloadFailure($problem, $count, $name: $detail)';
}

/// The server's answer has no music in it.
class NotMusicException implements Exception {
  const NotMusicException(this.what);

  final String what;

  @override
  String toString() => 'the answer is not music ($what)';
}

/// The server answered with an HTTP status that is not a file.
class DownloadStatusException implements Exception {
  const DownloadStatusException(this.status);

  final int status;

  @override
  String toString() => 'the server answered $status';
}

/// The copy began and broke off.
class InterruptedCopyException implements Exception {
  const InterruptedCopyException(this.cause);

  final Object cause;

  @override
  String toString() => 'the copy broke off: $cause';
}

DownloadProblem downloadProblemOf(Object error) => switch (error) {
  // The database runs in an isolate of its own.
  DriftRemoteException(:final remoteCause) => downloadProblemOf(remoteCause),
  SqliteException(resultCode: _databaseFull) => DownloadProblem.diskFull,
  NotMusicException() => DownloadProblem.notMusic,
  InterruptedCopyException() => DownloadProblem.busy,
  DownloadStatusException(:final status) => _ofStatus(status),
  FileSystemException(:final osError) when _noRoom(osError) =>
    DownloadProblem.diskFull,
  _ when isNetworkFailure(error) => DownloadProblem.away,
  _ when isServerError(error) => DownloadProblem.busy,
  PlexException(:final statusCode?) => _ofStatus(statusCode),
  JellyfinException(:final statusCode?) => _ofStatus(statusCode),
  Smb2Exception(isNotFound: true) => DownloadProblem.missing,
  _ => DownloadProblem.other,
};

DownloadProblem _ofStatus(int status) => switch (status) {
  401 || 403 => DownloadProblem.refused,
  404 || 410 => DownloadProblem.missing,
  408 || 429 => DownloadProblem.busy,
  >= 500 => DownloadProblem.busy,
  _ => DownloadProblem.other,
};

/// SQLITE_FULL.
const int _databaseFull = 13;

/// ENOSPC and EDQUOT, and what Windows says for a full disk.
bool _noRoom(OSError? error) => switch (error?.errorCode) {
  28 => true,
  122 when !Platform.isWindows => true,
  69 when Platform.isMacOS || Platform.isIOS => true,
  39 || 112 when Platform.isWindows => true,
  _ => false,
};
