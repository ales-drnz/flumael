/// Callback for indexing progress updates.
typedef IndexingProgressCallback =
    void Function({
      required int scanned,
      required int total,
      String? currentFile,
    });

/// What a run changed.
class IndexingOutcome {
  /// Files read, or tried.
  final int read;

  /// Tracks whose file is gone.
  final int removed;

  /// The albums and artists whose folder has another image now, or whose files
  /// changed.
  final Set<String> covers;

  /// Artists or albums have another id, and what names them was turned to it.
  final bool moved;

  /// A playlist file came, went or changed.
  final bool playlists;

  /// The library could not be reached, or not all of it read or written.
  final bool failed;

  const IndexingOutcome({
    this.read = 0,
    this.removed = 0,
    this.covers = const {},
    this.moved = false,
    this.playlists = false,
    this.failed = false,
  });

  bool get changed =>
      read > 0 || removed > 0 || covers.isNotEmpty || moved || playlists;
}

/// Callback when indexing completes; never after a cancel.
typedef IndexingDoneCallback = void Function(IndexingOutcome outcome);

/// Callback of a quiet run that has files to read, before the first of them.
typedef IndexingFoundCallback = void Function();

/// Common interface for indexing services (local filesystem or SMB).
abstract class IndexingService {
  bool get isRunning;

  /// Runs to its end. [quiet] is a run nobody asked for: a library that is
  /// away is not reported.
  Future<void> startIndexing({
    bool force = false,
    bool override = false,
    bool quiet = false,
  });
  void cancel();
}
