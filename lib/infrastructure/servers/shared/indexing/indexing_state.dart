import 'dart:async';
import 'dart:convert';

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_service.dart';
import 'package:flumael/infrastructure/storage/cache_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalIndexingState {
  final bool isIndexing;

  /// It is the first reading of a library that held nothing yet.
  final bool first;
  final int scanned;
  final int total;
  final String? currentFile;
  final String? activeServerId;
  final Map<String, DateTime> lastIndexedAt; // serverId → timestamp

  /// Moves on when what the lists show may have changed: a run ended or was
  /// stopped, or a quiet one found something without reading a file.
  final int revision;

  const LocalIndexingState({
    this.isIndexing = false,
    this.first = false,
    this.scanned = 0,
    this.total = 0,
    this.currentFile,
    this.activeServerId,
    this.lastIndexedAt = const {},
    this.revision = 0,
  });

  double get progress => total > 0 ? scanned / total : 0.0;

  LocalIndexingState copyWith({
    bool? isIndexing,
    bool? first,
    int? scanned,
    int? total,
    String? currentFile,
    String? activeServerId,
    Map<String, DateTime>? lastIndexedAt,
    int? revision,
  }) {
    return LocalIndexingState(
      isIndexing: isIndexing ?? this.isIndexing,
      first: first ?? this.first,
      scanned: scanned ?? this.scanned,
      total: total ?? this.total,
      currentFile: currentFile ?? this.currentFile,
      activeServerId: activeServerId ?? this.activeServerId,
      lastIndexedAt: lastIndexedAt ?? this.lastIndexedAt,
      revision: revision ?? this.revision,
    );
  }
}

class LocalIndexingNotifier extends Notifier<LocalIndexingState> {
  /// When each server last finished indexing, as `{serverId: ISO-8601}`.
  /// Persisted so the server page can say "indexed yesterday" after a
  /// restart.
  static const lastRunKey = 'indexing_last_run';

  SharedPreferences? get _prefs {
    try {
      return ref.read(sharedPreferencesProvider);
    } catch (_) {
      // Not overridden (unit tests): nothing to persist to.
      return null;
    }
  }

  @override
  LocalIndexingState build() {
    final raw = _prefs?.getString(lastRunKey);
    if (raw == null) return const LocalIndexingState();
    try {
      final map = (jsonDecode(raw) as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, DateTime.parse(v as String)),
      );
      return LocalIndexingState(lastIndexedAt: map);
    } catch (_) {
      // A malformed value is only a lost timestamp; start clean.
      return const LocalIndexingState();
    }
  }

  /// Whether [serverId] was ever read whole.
  bool everIndexed(String serverId) =>
      state.lastIndexedAt.containsKey(serverId);

  final _runs = <String, Future<void>>{};
  final _failed = <String>{};

  /// Whether the last run on [serverId] could not do its work. One that was
  /// stopped did not fail.
  bool hasFailed(String serverId) => _failed.contains(serverId);

  /// Starts [run] once every one before it on [serverId] has ended: a run that
  /// was stopped still writes what it read, and its folder may be another.
  Future<void> inTurn(String serverId, Future<void> Function() run) {
    _failed.remove(serverId);
    final before = _runs[serverId];
    final mine = before == null ? run() : before.then((_) => run());
    late final Future<void> ended;
    ended = mine.then((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_runs[serverId], ended)) _runs.remove(serverId);
    });
    _runs[serverId] = ended;
    return mine;
  }

  /// When nothing reads [serverId] any more.
  Future<void> whenIdle(String serverId) => _runs[serverId] ?? Future.value();

  void startIndexing(String serverId, {bool first = false}) {
    state = state.copyWith(
      isIndexing: true,
      first: first,
      scanned: 0,
      total: 0,
      activeServerId: serverId,
    );
  }

  void updateProgress({
    required int scanned,
    required int total,
    String? currentFile,
  }) {
    // A quiet run looks and tells nobody.
    if (!state.isIndexing) return;
    state = state.copyWith(
      scanned: scanned,
      total: total,
      currentFile: currentFile,
    );
  }

  /// A run of [serverId] ended. One that found nothing new moves only the time
  /// it was made at.
  void finishIndexing(
    String serverId, [
    IndexingOutcome outcome = const IndexingOutcome(),
  ]) {
    if (outcome.failed) _failed.add(serverId);
    if (outcome.covers.isNotEmpty) {
      unawaited(renewCovers(ref, serverId, outcome.covers));
    }
    if (outcome.moved) {
      // They hold their rows in memory. Through the container: they depend on
      // the service this run belongs to.
      final container = ref.container..invalidate(collectionProvider);
      unawaited(
        container.read(downloadServiceProvider.notifier).rowsChanged(serverId),
      );
      unawaited(container.read(pinsProvider.notifier).rowsChanged(serverId));
      final db = container.read(localMusicDatabaseProvider);
      db.markTablesUpdated([db.recentFound, db.playEvents]);
    }
    final last = {
      ...state.lastIndexedAt,
      if (!outcome.failed) serverId: DateTime.now(),
    };
    state = LocalIndexingState(
      lastIndexedAt: last,
      revision: state.isIndexing || outcome.changed
          ? state.revision + 1
          : state.revision,
    );
    if (outcome.failed) return;
    _prefs?.setString(
      lastRunKey,
      jsonEncode(last.map((k, v) => MapEntry(k, v.toIso8601String()))),
    );
  }

  void cancelIndexing() {
    if (!state.isIndexing) return;
    state = state.copyWith(isIndexing: false, revision: state.revision + 1);
  }
}

final localIndexingProvider =
    NotifierProvider<LocalIndexingNotifier, LocalIndexingState>(
      LocalIndexingNotifier.new,
    );
