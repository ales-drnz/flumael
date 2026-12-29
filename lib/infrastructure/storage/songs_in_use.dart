import 'package:flumael/infrastructure/downloads/download_transfer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The songs that play or wait in a queue, which the app never lets go by
/// itself. The player says which: what is under it cannot ask it.
class SongsInUse {
  final List<Iterable<DownloadKey> Function()> _live = [];
  final List<Future<Iterable<DownloadKey>> Function(String serverId)> _saved =
      [];

  /// Adds the queues in memory that [source] knows. Answers with what takes it
  /// away again.
  VoidCallback register(Iterable<DownloadKey> Function() source) {
    _live.add(source);
    return () => _live.remove(source);
  }

  /// The same for the queues on disk, which a server has for its next time.
  VoidCallback registerSaved(
    Future<Iterable<DownloadKey>> Function(String serverId) source,
  ) {
    _saved.add(source);
    return () => _saved.remove(source);
  }

  /// Those in memory, as they are now.
  Set<DownloadKey> get live => {for (final source in _live) ...source()};

  /// Whether [key] is in one of them now.
  bool holds(DownloadKey key) => _live.any((source) => source().contains(key));

  Future<Set<DownloadKey>> savedOf(Iterable<String> serverIds) async => {
    for (final id in serverIds)
      for (final source in _saved) ...await source(id),
  };
}

final songsInUseProvider = Provider<SongsInUse>((_) => SongsInUse());
