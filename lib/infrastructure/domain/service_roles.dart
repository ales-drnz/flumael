import 'dart:typed_data';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/domain/library_changes.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/plex/plex_transcode_session_manager.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart'
    show largeArtworkSize;
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';

/// Roles: what a `MusicService` does beyond the shared contract, asked for
/// by role (`service is IndexedLibrary`) and never by backend type.
///
/// A [ServiceCapabilities] flag says *whether* something works; a role is
/// for the few things that need their own API to be done at all.

/// A library this app indexes itself, from files it reads: an SMB share or
/// a local folder (`DbMusicService`).
abstract interface class IndexedLibrary {
  /// Walks the library and updates the index ("Update library"); [override]
  /// re-reads every file ("Rebuild from scratch").
  Future<void> startIndexing({bool force = false, bool override = false});

  /// The same as "Update library" with nobody told, until there are files to
  /// read. Files that did not change are not opened.
  Future<void> lookForChanges();

  /// Stops a running walk; what it read so far is kept.
  void cancelIndexing();

  /// Stops it for good, whatever asks it to read again: another service has
  /// this library now, or none. Whether a run was cut short by it.
  bool retire();

  /// The options the next walk runs with.
  void updateIndexingOptions(IndexingOptions options);

  /// Reads [trackId]'s technical details from its file into the index, when a
  /// walk could not. This is a write; `fetchTrackDetails` only ever reads.
  Future<void> enrichTrack(String trackId);

  /// [tracks], saved some time ago, under the artist and the album the index
  /// has them under now: those ids are made of names, which are corrected.
  Future<List<MediaEntity>> filedNow(List<MediaEntity> tracks);

  /// Where [itemId]'s original file is, for a listening room to serve.
  Future<OriginalTrackFile> originalFile(String itemId);
}

/// A server with more than one library, of which one is played (`MusicLibrary`).
abstract interface class SeveralLibraries {
  /// Albums of the library [libraryId], the most played first, whichever is
  /// played now.
  Future<List<MediaEntity>> albumsIn(String libraryId, {int limit = 50});
}

/// A library that knows where its songs' files are, so a playlist of it can be
/// written as a file (the indexed ones).
abstract interface class TrackPaths {
  /// The path of each of [trackIds] that is in the library, as a playlist's
  /// file has it: whole on this device, and from the library's folder on a
  /// share.
  Future<Map<String, String>> pathsOf(Iterable<String> trackIds);
}

/// A library that knows where each letter starts in its songs by name, without
/// their being read.
///
/// The indexed ones, from their database. Plex answers its letters without
/// how many songs each has (`firstCharacters` in dart_plex), and Jellyfin's
/// `/Items` in dart_jellyfin cannot count what comes before one.
abstract interface class LetteredLibrary {
  /// The letters of `getSongs` by [SortField.name], ascending, one entry for
  /// each run of names under the same one ([letterOf]).
  Future<List<LetterRun>> songLetters();
}

/// [count] names in a row that start with [letter].
typedef LetterRun = ({String letter, int count});

final RegExp _aLetter = RegExp(r'^\p{L}', unicode: true);

/// What a name is filed under: its first letter without the accent, or # for
/// anything else.
String letterOf(String name) {
  final key = nameKey(name);
  if (!_aLetter.hasMatch(key)) return '#';
  return String.fromCharCode(key.runes.first).toUpperCase();
}

/// [names]' letters, already in order, as runs.
List<LetterRun> letterRuns(Iterable<(String name, int count)> names) {
  final runs = <LetterRun>[];
  for (final (name, count) in names) {
    final letter = letterOf(name);
    if (runs.isNotEmpty && runs.last.letter == letter) {
      runs.last = (letter: letter, count: runs.last.count + count);
    } else {
      runs.add((letter: letter, count: count));
    }
  }
  return runs;
}

/// An original audio file the app can read by byte range.
sealed class OriginalTrackFile {
  const OriginalTrackFile(this.path);

  /// A path on this device, or on the share.
  final String path;
}

/// A file on this device.
final class LocalTrackFile extends OriginalTrackFile {
  const LocalTrackFile(super.path);
}

/// A file on an SMB share, read through the service's connection pool.
final class SmbTrackFile extends OriginalTrackFile {
  const SmbTrackFile(this.withPool, String path) : super(path);

  /// Runs a read with the pool, which stays open until the read ends.
  final Future<void> Function(Future<void> Function(Smb2Pool pool) read)
  withPool;
}

/// A library whose downloads are copies of files on a share, made by the
/// app itself rather than over HTTP (SMB: `getDownloadUrl` answers an
/// `smb2://` URL).
abstract interface class ShareFileCopier {
  /// Copies [itemId]'s file to [destPath], whole or not at all; returns
  /// the bytes written. A cancellation through [cancelToken] throws an
  /// `Smb2Exception` whose `isCancelled` is true.
  Future<int> downloadTrackToFile(
    String itemId,
    String destPath, {
    void Function(double progress)? onProgress,
    Smb2CancelToken? cancelToken,
  });
}

/// A server whose transcodes are sessions the app keeps alive and resolves
/// lazily (Plex: `plex-transcode://` markers, pinged while queued).
abstract interface class TranscodeSessionOwner {
  PlexTranscodeSessionManager get transcodes;
}

/// A server whose streams open with what holds at that moment: its address and
/// its session may have changed since a track was queued (Plex, Jellyfin).
abstract interface class StreamingServer {
  /// [url], a stream of this server made some time ago, as it opens now.
  /// [again]: it was just refused, so the session is tried first.
  Future<String> openable(String url, {bool again = false});
}

/// A server that counts plays itself, and can be told later of one it did not
/// hear of (Plex, Jellyfin).
abstract interface class LatePlays {
  /// Whether the reports of the play of [itemId] that has just stopped all
  /// arrived. Asked once, right after `reportPlaybackStopped`.
  Future<bool> heardOf(String itemId);

  /// [itemId] as the server has it at this moment, past every cache, or null
  /// when it is not there: its last play says what was counted already.
  Future<MediaEntity?> itemNow(String itemId);

  /// Whether [countPlay] keeps the day of the play: Jellyfin does, Plex counts
  /// it as of now.
  bool get datesLatePlays;

  /// Counts one more play of [itemId], heard at [startedAt]. Not answered, it
  /// throws, and may have been counted all the same.
  Future<void> countPlay(String itemId, DateTime startedAt);
}

/// A server that makes its covers in any size, so one that is drawn large can be
/// asked for sharper than the kept one (Plex, Jellyfin).
abstract interface class LargeCovers {
  /// [itemId]'s cover as a JPEG that fits [largeArtworkSize], or null when there
  /// is none. Throws as `fetchArtworkBytes` does.
  Future<Uint8List?> fetchLargeArtwork(String itemId, {String? version});
}

/// A server that says when its library changes (Plex's and Jellyfin's
/// notification sockets), so a change made elsewhere shows without a
/// refresh (`liveLibraryUpdatesProvider`).
abstract interface class LiveLibrary {
  /// The library's changes as the server sends them, one per message, after
  /// an empty one that says the socket is open.
  /// Listening opens the server's socket and cancelling closes it; the
  /// stream ends, or errors, when the socket drops — reconnecting is the
  /// caller's (`LibraryChangeFeed`). Only the library in use, and only
  /// what concerns this user.
  Stream<LibraryChange> libraryChanges();
}
