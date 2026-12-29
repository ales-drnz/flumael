import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/pins/pin_store.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The albums and playlists pinned of the user's own server, in their order;
/// null until they are read, and without a server. Whoever draws them reads
/// `shownPinsProvider`.
final pinsProvider = NotifierProvider<PinsController, List<MediaEntity>?>(
  PinsController.new,
);

class PinsController extends Notifier<List<MediaEntity>?> {
  PinStore? _store;

  /// Changes with the server: what was started for another shows nothing.
  Object _here = Object();

  /// The disk is written and read one at a time, in the order asked.
  Future<void> _writing = Future.value();

  /// How many are still to be done: until then what was asked last is shown.
  int _waiting = 0;

  static bool canPin(MediaEntity item) =>
      item.type == MediaItemType.album || item.type == MediaItemType.playlist;

  @override
  List<MediaEntity>? build() {
    final server = ref.watch(ownServerIdProvider);
    final here = _here = Object();
    final store = _store = server == null
        ? null
        : PinStore(ref.watch(localMusicDatabaseProvider), server);
    ref.onDispose(() {
      if (identical(_here, here)) _here = Object();
    });
    // What is still being written lands before the server's rows are deleted.
    ref.onDispose(ref.read(serverPurgeHooksProvider).register((_) => _writing));
    ref.listen(nameOverridesProvider, (_, names) => _renamed(names));
    if (store == null) return null;
    unawaited(_read(store, here));
    ref.listen(ownMusicServiceProvider, (_, service) {
      unawaited(_writing.then((_) => _follow(service, here)));
    }, fireImmediately: true);
    return null;
  }

  Future<void> _read(PinStore store, Object here) =>
      _inTurn(here, 'reading the pins', store.load);

  Future<void> _inTurn(
    Object here,
    String what,
    Future<List<MediaEntity>> Function() work,
  ) {
    _waiting++;
    return _writing = _writing.then((_) async {
      try {
        final now = await work();
        if (_waiting == 1 && identical(here, _here)) state = now;
      } catch (e, s) {
        ErrorReporter.report(e, s, source: 'library', context: what);
      } finally {
        _waiting--;
      }
    });
  }

  Future<void> _edit(List<MediaEntity> Function(List<MediaEntity>) change) {
    final store = _store;
    final here = _here;
    if (store == null) return Future.value();
    // Seen at once, written after.
    if (state case final now?) state = change(now);
    return _inTurn(here, 'keeping the pins', () async {
      try {
        return await store.edit(change);
      } catch (_) {
        // What is on the disk is what there is.
        unawaited(_read(store, here));
        rethrow;
      }
    });
  }

  /// Puts [item] before the one called [before], or last. One that is pinned
  /// already goes there.
  Future<void> pin(MediaEntity item, {String? before}) {
    if (!canPin(item) || before == item.id) return Future.value();
    // Whether it is a favourite is not the pin's to remember.
    final kept = item.copyWith(isFavorite: null);
    return _edit((pins) {
      final rest = [
        for (final p in pins)
          if (p.id != item.id) p,
      ];
      final at = before == null ? -1 : rest.indexWhere((p) => p.id == before);
      return rest..insert(at < 0 ? rest.length : at, kept);
    });
  }

  Future<void> unpin(String id) => _edit(
    (pins) => [
      for (final p in pins)
        if (p.id != id) p,
    ],
  );

  /// The rows of [serverId] were changed by another hand
  /// (`MovedItemsFollower`).
  Future<void> rowsChanged(String serverId) async {
    final store = _store;
    if (store?.serverId == serverId) await _read(store!, _here);
  }

  /// The server says that the items called [ids] are others.
  Future<void> serverChanged(Set<String> ids) =>
      _follow(ref.read(ownMusicServiceProvider), _here, only: ids);

  void _renamed(Map<String, String> names) {
    bool other(MediaEntity p) => (names[p.id] ?? p.name) != p.name;
    if (!(state?.any(other) ?? false)) return;
    unawaited(
      _edit(
        (pins) => [
          for (final p in pins) other(p) ? p.copyWith(name: names[p.id]!) : p,
        ],
      ),
    );
  }

  /// Reads the pinned items again, for a name or a cover that changed on the
  /// server. One it does not have stays: opening it says so. The first failure
  /// of the network ends it.
  Future<void> _follow(
    MusicService service,
    Object here, {
    Set<String>? only,
  }) async {
    if (!identical(here, _here) || !service.isAuthenticated) return;
    final fresh = <String, MediaEntity>{};
    for (final pin in state ?? const <MediaEntity>[]) {
      if (pin.isFavouriteSongs || !(only?.contains(pin.id) ?? true)) continue;
      try {
        final item = await RequestScope.detached(() => service.getItem(pin.id));
        if (!identical(here, _here)) return;
        if (item == null || item.type != pin.type) continue;
        final kept = item.copyWith(isFavorite: null);
        if (kept != pin) fresh[pin.id] = kept;
      } catch (e, s) {
        if (isNetworkFailure(e) || isRequestCancelled(e)) break;
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'library',
          key: 'pins',
          context: 'reading a pinned item again',
        );
      }
    }
    if (fresh.isEmpty || !identical(here, _here)) return;
    await _edit((pins) => [for (final p in pins) fresh[p.id] ?? p]);
  }
}
