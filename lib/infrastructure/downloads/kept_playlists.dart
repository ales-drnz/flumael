import 'dart:async';

import 'package:flumael/infrastructure/downloads/download_failure.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the downloaded playlists that ask for it up to date: at launch, when
/// the app comes back, and when one changes on the server or here. Watched by
/// the shell (`AppNavigation`).
final keptPlaylistsProvider = Provider<KeptPlaylists>((ref) {
  final kept = KeptPlaylists(ref);
  ref
    // Another server, or the same connected anew: there and then it answers.
    ..listen(
      ownMusicServiceProvider,
      (_, _) => kept.lookAtAll(),
      fireImmediately: true,
    )
    ..listen(libraryLiveChangesProvider, (_, event) {
      final change = event?.change;
      if (change == null) return;
      if (change.listsChanged) {
        kept.lookAtAll();
      } else {
        change.updated.forEach(kept.changed);
        if (change.favourites.isNotEmpty) kept.changed(favouriteSongsId);
      }
    });
  final listener = AppLifecycleListener(onResume: kept.cameBack);
  ref
    ..onDispose(listener.dispose)
    ..onDispose(kept.close);
  return kept;
});

/// Reads the playlists that follow their changes, one at a time, and hands
/// them to `DownloadService.followPlaylist`. Nobody asked for it now, so it
/// says nothing, waits for the network without a word, and does nothing at
/// all on mobile data.
class KeptPlaylists {
  KeptPlaylists(this._ref);

  final Ref _ref;

  /// How long after a change it looks: several come together, and one made
  /// here can be undone.
  @visibleForTesting
  static Duration settle = const Duration(seconds: 10);

  bool _all = false;
  final Set<String> _changed = {};
  Timer? _timer;
  bool _looking = false;
  StreamSubscription<void>? _connections;

  /// The last look at them all that began.
  DateTime? _lastLook;

  /// The app is in front again, which on a computer is each time its window is
  /// chosen: often enough is once in a while.
  @visibleForTesting
  static const Duration every = Duration(minutes: 15);

  void cameBack() {
    final last = _lastLook;
    if (_changed.isNotEmpty) _soon();
    if (last == null || DateTime.now().difference(last) >= every) lookAtAll();
  }

  void lookAtAll() {
    _all = true;
    _soon();
  }

  /// Playlist [id] may hold other songs than before.
  void changed(String id) {
    _changed.add(id);
    _soon();
  }

  void _soon() {
    _timer?.cancel();
    _timer = Timer(settle, () => unawaited(look()));
  }

  void close() {
    _timer?.cancel();
    unawaited(_connections?.cancel());
  }

  @visibleForTesting
  Future<void> look() async {
    // What came meanwhile is seen to at the end of it.
    if (_looking) return;
    _looking = true;
    try {
      while (_ref.mounted && (_all || _changed.isNotEmpty)) {
        if (!await _pass()) break;
      }
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'downloads',
        key: 'kept-playlists',
        context: 'bringing the downloaded playlists up to date',
      );
    } finally {
      _looking = false;
    }
  }

  /// One look at what is due; false when it has to wait for a connection.
  Future<bool> _pass() async {
    final server = _ref.read(ownServerIdProvider);
    final service = _ref.read(ownMusicServiceProvider);
    if (server == null || !service.isAuthenticated) {
      // Signing in looks at them all.
      _all = false;
      _changed.clear();
      return false;
    }
    final downloads = _ref.read(downloadServiceProvider.notifier);
    final followed = await downloads.followedPlaylists();
    if (!_ref.mounted) return false;
    final due = [
      for (final id in followed)
        if (_all || _changed.contains(id)) id,
    ];
    if (_all) _lastLook = DateTime.now();
    _all = false;
    _changed.clear();
    if (due.isEmpty) return true;
    while (due.isNotEmpty) {
      final id = due.first;
      if (await _ref.read(deviceNetworkProvider).onMobileData()) {
        return _wait(due);
      }
      if (!_ref.mounted || _ref.read(ownServerIdProvider) != server) {
        return _ref.mounted;
      }
      try {
        final now = id == favouriteSongsId
            ? await readFavouriteSongs(_ref.read(favouritingServiceProvider))
            : await service.getPlaylistTracks(id);
        if (!_ref.mounted || _ref.read(ownServerIdProvider) != server) {
          return _ref.mounted;
        }
        await downloads.followPlaylist(id, now);
      } catch (e, s) {
        switch (downloadProblemOf(e)) {
          case DownloadProblem.away:
            return _wait(due);
          // Gone from the server: what is here stays.
          case DownloadProblem.missing:
            break;
          default:
            ErrorReporter.reportOnce(
              e,
              s,
              source: 'downloads',
              key: 'kept-playlist',
              context: 'reading a downloaded playlist again',
            );
        }
      }
      due.remove(id);
    }
    return true;
  }

  /// Keeps [due] for the next connection.
  bool _wait(List<String> due) {
    if (!_ref.mounted) return false;
    _changed.addAll(due);
    _connections ??= _ref
        .read(deviceNetworkProvider)
        .connections
        .listen(
          (_) => _changed.isEmpty ? null : _soon(),
          // A system that cannot say: coming back to the app looks again.
          onError: (Object _) {},
        );
    return false;
  }
}
