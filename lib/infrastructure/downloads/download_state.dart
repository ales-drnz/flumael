import 'package:flumael/infrastructure/downloads/download_failure.dart';

export 'package:flumael/infrastructure/downloads/download_failure.dart'
    show DownloadFailure, DownloadProblem;

/// What a download that was begun is waiting for, to go on by itself.
enum DownloadWait {
  /// The network, or the server.
  network,

  /// A connection that is not mobile data: it was not asked for on one.
  wifi,

  /// The server answers, but not with the songs.
  server,

  /// Room on the device.
  room,
}

/// A download that has no room on the device: it did not start, or stopped to
/// wait for it.
typedef DownloadNoRoom = ({
  /// The collection's or the song's name; null for several songs.
  String? name,
  int neededBytes,

  /// What there is for it, with what must stay free taken off.
  int freeBytes,
});

/// Something large asked for on mobile data, waiting for the user to say when.
typedef DownloadAskMobile = ({
  /// The collection's or the song's name; null for several songs.
  String? name,

  /// What it should take: an estimate, unless the server says the sizes.
  int bytes,
});

/// What the UI watches of `DownloadService`: the downloads running and
/// waiting, and what is on this device.
class DownloadState {
  final Map<String, double> progress;

  /// Every album / playlist download that is running or waiting, in the
  /// order they run: batch id → its track ids. The first one is running,
  /// the rest are queued behind it.
  final Map<String, Set<String>> batches;

  /// What each batch is called on the Downloads page: the
  /// album's, playlist's or mix's name. A batch started without one has no
  /// entry.
  final Map<String, String> batchNames;
  final Set<String> fullyDownloadedIds;

  /// Bumped when what is on disk changes — a track or album snapshot added
  /// or removed — and never by download progress.
  final int lastChange;

  /// Set when a download fails, so the UI has something to show. Callers
  /// fire downloads without awaiting them, so a thrown error has nowhere to
  /// go — this is the channel that replaces it. Consumers should `ref.listen`
  /// for a non-null value, surface it once, then call
  /// `DownloadService.clearLastError`.
  final DownloadFailure? lastError;

  /// Set while the first batch waits to go on by itself.
  final DownloadWait? waiting;

  /// Set when something has no room, until `DownloadService.closeNoRoom`.
  final DownloadNoRoom? noRoom;

  /// Set while the app must ask whether to use mobile data; the answer goes to
  /// `DownloadService.answerMobile`.
  final DownloadAskMobile? askMobile;

  /// How many songs of a playlist kept up to date had no room here, by its id.
  /// One with all its songs has no entry.
  final Map<String, int> leftOut;

  DownloadState({
    required this.progress,
    this.batches = const {},
    this.batchNames = const {},
    this.fullyDownloadedIds = const {},
    this.lastChange = 0,
    this.lastError,
    this.waiting,
    this.noRoom,
    this.askMobile,
    this.leftOut = const {},
  });

  /// Whether [batchId] is downloading or queued — what a Download / Stop
  /// button for that album should read.
  bool hasBatch(String batchId) => batches.containsKey(batchId);

  /// How far the collection [batchId] is: its tracks on this device, all of
  /// them, and its share in whole percents, 0 while it waits. Null when it is
  /// not being downloaded.
  ///
  /// The track on the wire counts with its own share; one of an unknown
  /// length (-1) as not started.
  ({int done, int total, int percent})? collectionProgress(String batchId) {
    final tracks = batches[batchId];
    if (tracks == null) return null;
    var done = 0;
    var share = 0.0;
    for (final id in tracks) {
      if (fullyDownloadedIds.contains(id)) {
        done++;
      } else {
        share += (progress[id] ?? 0).clamp(0.0, 1.0);
      }
    }
    return (
      done: done,
      total: tracks.length,
      percent: tracks.isEmpty
          ? 0
          : ((done + share) / tracks.length * 100).floor(),
    );
  }

  /// The share of what is being downloaded as [id], a collection or one
  /// track, in whole percents: what a ring selects, to rebuild for its own
  /// steps alone. Null when it is not; -1 for a track of an unknown length.
  int? percentOf(String id) {
    if (collectionProgress(id) case final collection?) {
      return collection.percent;
    }
    final part = progress[id];
    if (part == null) return null;
    return part < 0 ? -1 : (part.clamp(0.0, 1.0) * 100).floor();
  }

  DownloadState copyWith({
    Map<String, double>? progress,
    Map<String, Set<String>>? batches,
    Map<String, String>? batchNames,
    Set<String>? fullyDownloadedIds,
    int? lastChange,
    DownloadFailure? lastError,
    bool clearLastError = false,
    DownloadWait? Function()? waiting,
    DownloadNoRoom? Function()? noRoom,
    DownloadAskMobile? Function()? askMobile,
    Map<String, int>? leftOut,
  }) {
    return DownloadState(
      progress: progress ?? this.progress,
      batches: batches ?? this.batches,
      batchNames: batchNames ?? this.batchNames,
      fullyDownloadedIds: fullyDownloadedIds ?? this.fullyDownloadedIds,
      lastChange: lastChange ?? this.lastChange,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      waiting: waiting == null ? this.waiting : waiting(),
      noRoom: noRoom == null ? this.noRoom : noRoom(),
      askMobile: askMobile == null ? this.askMobile : askMobile(),
      leftOut: leftOut ?? this.leftOut,
    );
  }

  /// What a consumer of the *contents* of the offline store should watch
  /// (`.select((s) => s.contentRevision)`), instead of the whole state.
  /// The whole state changes on every progress step of every download; this
  /// changes only when tracks or snapshots are added or removed.
  Object get contentRevision => (lastChange, fullyDownloadedIds);
}
