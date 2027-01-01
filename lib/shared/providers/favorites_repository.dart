import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/favourites/favourites_store.dart';
import 'package:flumael/infrastructure/favourites/unsent_hearts.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

/// Single source of truth for favorites across the entire app.
///
/// The *server* owns the list of favorites; this repo only tracks what the user
/// has changed *in this app*. The [applyFavoriteOverlay] helper merges the two,
/// so a freshly-toggled item is reflected instantly and a recently-unfavorited
/// item disappears instantly, with no server round trip.
///
/// Where they stay on this device ([favouritesOnDeviceProvider]) the repo has
/// them all, and what the server says of an item does not count.
class FavoritesState {
  /// Item id → moment the user favorited it inside this app.
  /// Persisted so the "when did I favorite this" timestamp survives
  /// app restarts, enabling date-based ordering for favorites the
  /// user actually touched.
  final Map<String, DateTime> favoritedAt;

  /// Ids the user has unfavorited this session. Transient: on next
  /// launch the server state wins again (it's authoritative, our
  /// toggle already persisted on the server-side).
  final Set<String> unfavoritedThisSession;

  /// Session cache of entity snapshots captured on toggle. Lets the
  /// overlay merge newly-favorited items into list views *before*
  /// they appear in a server fetch.
  final Map<String, MediaEntity> entities;

  /// Whether [favoritedAt] is all the favorites there are.
  final bool onDevice;

  const FavoritesState({
    required this.favoritedAt,
    required this.unfavoritedThisSession,
    required this.entities,
    this.onDevice = false,
  });

  /// Effective `isFavorite` for [id], given what the server reports
  /// ([serverIsFavorite]). Unfavorited-this-session wins; then the
  /// persisted "favorited" flag; then the server's own truth.
  bool effectiveFavorite(String id, {bool? serverIsFavorite}) {
    if (unfavoritedThisSession.contains(id)) return false;
    if (favoritedAt.containsKey(id)) return true;
    return !onDevice && (serverIsFavorite ?? false);
  }

  FavoritesState copyWith({
    Map<String, DateTime>? favoritedAt,
    Set<String>? unfavoritedThisSession,
    Map<String, MediaEntity>? entities,
  }) => FavoritesState(
    favoritedAt: favoritedAt ?? this.favoritedAt,
    unfavoritedThisSession:
        unfavoritedThisSession ?? this.unfavoritedThisSession,
    entities: entities ?? this.entities,
    onDevice: onDevice,
  );
}

final favoritesRepositoryProvider =
    NotifierProvider<FavoritesRepository, FavoritesState>(
      FavoritesRepository.new,
    );

/// The favorites of a server that is no longer in use, but whose tracks are
/// still queued: the player's heart is theirs.
final favoritesOfServerProvider = NotifierProvider.autoDispose
    .family<FavoritesRepository, FavoritesState, String>(
      FavoritesRepository.new,
    );

/// What was unfavorited this session, for each server: a switch builds the
/// repository again, and the queued tracks go on saying what they were.
final _unfavoritedProvider = Provider<Map<String?, Set<String>>>((_) => {});

class FavoritesRepository extends Notifier<FavoritesState> {
  /// [_of]: that server's, whichever is in use.
  FavoritesRepository([this._of]);

  final String? _of;

  /// The dates of every server's in one list, before each had its own.
  static const _oldKey = 'favorites_repo';

  static String prefKeyOf(String serverId) => '${_oldKey}_$serverId';

  String? _server;
  FavouritesStore? _store;

  /// The server these are of; null with none chosen.
  @visibleForTesting
  String? get server => _server;

  /// The writes to [_store], one after the other.
  Future<void> _writing = Future.value();

  @override
  FavoritesState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final of = _of;
    final server = _server = of ?? ref.watch(ownServerIdProvider);
    if (of == null
        ? ref.watch(favouritesOnDeviceProvider)
        : ref.read(favouritesOnDeviceProvider.notifier).isFor(of)) {
      final store = _store = of == null
          ? ref.watch(favouritesStoreProvider)
          : FavouritesStore(ref.watch(localMusicDatabaseProvider), of);
      if (store != null) unawaited(_load(store));
      return const FavoritesState(
        favoritedAt: {},
        unfavoritedThisSession: {},
        entities: {},
        onDevice: true,
      );
    }
    _store = null;
    var raw = server == null ? null : prefs.getStringList(prefKeyOf(server));
    if (raw == null) {
      raw = prefs.getStringList(_oldKey) ?? const <String>[];
      // An id says nothing of its server: they go to the one in use.
      if (server != null && raw.isNotEmpty) {
        prefs
          ..setStringList(prefKeyOf(server), raw)
          ..remove(_oldKey);
      }
    }
    final favoritedAt = <String, DateTime>{};
    for (final entry in raw) {
      final sep = entry.indexOf('|');
      if (sep <= 0) continue;
      final id = entry.substring(0, sep);
      final ts = DateTime.tryParse(entry.substring(sep + 1));
      if (ts == null) continue;
      favoritedAt[id] = ts;
    }
    if (server != null) unawaited(_loadUnsent(server));
    return FavoritesState(
      favoritedAt: favoritedAt,
      unfavoritedThisSession:
          ref.read(_unfavoritedProvider)[server] ?? const {},
      entities: const {},
    );
  }

  /// Before the state is told to anyone.
  void _rememberUnfavorited() {
    if (state.onDevice) return;
    ref.read(_unfavoritedProvider)[_server] = state.unfavoritedThisSession;
  }

  /// The favorites of this device, under what was changed while they were
  /// read.
  Future<void> _load(FavouritesStore store) async {
    try {
      final kept = await store.all();
      if (!ref.mounted || !identical(_store, store)) return;
      state = state.copyWith(
        favoritedAt: {
          for (final f in kept)
            if (!state.unfavoritedThisSession.contains(f.item.id))
              f.item.id: f.since,
          ...state.favoritedAt,
        },
      );
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'favourites',
        context: 'reading those of this device',
      );
    }
  }

  /// What [server] was not told of yet, over what it says: its lists are as
  /// they were before.
  Future<void> _loadUnsent(String server) async {
    try {
      final waiting = await ref.read(unsentHeartsProvider).of(server);
      if (!ref.mounted || _server != server || state.onDevice) return;
      if (waiting.isEmpty) return;
      final favoritedAt = {...state.favoritedAt};
      final unfavorited = {...state.unfavoritedThisSession};
      final entities = {...state.entities};
      for (final heart in waiting) {
        final id = heart.item.id;
        if (heart.favourite) {
          if (unfavorited.contains(id)) continue;
          favoritedAt[id] ??= heart.changedAt;
          entities[id] ??= heart.item.copyWith(isFavorite: true);
        } else if (!favoritedAt.containsKey(id)) {
          unfavorited.add(id);
        }
      }
      state = state.copyWith(
        favoritedAt: favoritedAt,
        unfavoritedThisSession: unfavorited,
        entities: entities,
      );
      _rememberUnfavorited();
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'favourites',
        key: 'unsent',
        context: 'reading what the server was not told of',
      );
    }
  }

  /// Keeps on this device that [entity] is a favorite, or no longer.
  Future<void> keep(MediaEntity entity, {required bool isFav}) {
    final store = _store;
    if (store == null) return Future.value();
    final since = state.favoritedAt[entity.id] ?? DateTime.now();
    final write = _writing.then(
      (_) => isFav ? store.put(entity, since) : store.remove(entity.id),
    );
    // One that fails is its caller's to tell, and does not stop the next.
    _writing = write.then((_) {}, onError: (_) {});
    return write;
  }

  /// Flips the effective favorite flag for [entity] locally. Does
  /// **not** call the server — [toggleFavorite] orchestrates the
  /// full flow including the server call + rollback on failure.
  ///
  /// The answer takes it back: the item is again as it was, its date too, on
  /// the server it was changed on, which may no longer be the one in use.
  void Function() setFavorite(MediaEntity entity, bool isFav) {
    final before = state;
    final server = _server;
    final prefs = ref.read(sharedPreferencesProvider);
    final unfavorited = ref.read(_unfavoritedProvider);
    final nextFavoritedAt = Map<String, DateTime>.from(state.favoritedAt);
    final nextUnfav = Set<String>.from(state.unfavoritedThisSession);
    final nextEntities = Map<String, MediaEntity>.from(state.entities);

    if (isFav) {
      nextFavoritedAt[entity.id] = DateTime.now();
      nextUnfav.remove(entity.id);
      nextEntities[entity.id] = entity.copyWith(isFavorite: true);
    } else {
      nextFavoritedAt.remove(entity.id);
      nextUnfav.add(entity.id);
      nextEntities.remove(entity.id);
    }

    state = state.copyWith(
      favoritedAt: nextFavoritedAt,
      unfavoritedThisSession: nextUnfav,
      entities: nextEntities,
    );
    _rememberUnfavorited();
    _persistFavoritedAt();

    final id = entity.id;
    return () {
      final here =
          ref.mounted && state.onDevice == before.onDevice && _server == server;
      if (here) {
        state = state.copyWith(
          favoritedAt: _asBefore(state.favoritedAt, before.favoritedAt, id),
          unfavoritedThisSession: before.unfavoritedThisSession.contains(id)
              ? {...state.unfavoritedThisSession, id}
              : ({...state.unfavoritedThisSession}..remove(id)),
          entities: _asBefore(state.entities, before.entities, id),
        );
        _rememberUnfavorited();
        _persistFavoritedAt();
        return;
      }
      if (before.onDevice || server == null) return;
      final since = before.favoritedAt[id];
      prefs.setStringList(prefKeyOf(server), [
        for (final entry
            in prefs.getStringList(prefKeyOf(server)) ?? const <String>[])
          if (!entry.startsWith('$id|')) entry,
        if (since != null) _entryOf(id, since),
      ]);
      if (!before.unfavoritedThisSession.contains(id)) {
        unfavorited[server] = {...?unfavorited[server]}..remove(id);
      }
      // The player may show its heart.
      if (ref.mounted) ref.invalidate(favoritesOfServerProvider(server));
    };
  }

  /// [now], with what [before] had for [id].
  static Map<String, T> _asBefore<T>(
    Map<String, T> now,
    Map<String, T> before,
    String id,
  ) => {...now}
    ..remove(id)
    ..addAll({id: ?before[id]});

  static String _entryOf(String id, DateTime since) =>
      '$id|${since.toIso8601String()}';

  /// The server says [id] is (or is not) a favorite: a change made on another
  /// device, heard live (`liveLibraryUpdatesProvider`). What this app
  /// remembered toggling for [id] gives way to it: a favorite removed elsewhere
  /// is dropped here, and one added elsewhere is not held "unfavorited this
  /// session". The date it was favorited here is kept while it stays a
  /// favorite.
  ///
  /// Not over what the server is still to be told of: the last word is here.
  void applyServerFavorite(String id, bool isFavorite) {
    if (state.onDevice || _waits(id)) return;
    final inFavorites = state.favoritedAt.containsKey(id);
    final inUnfavorited = state.unfavoritedThisSession.contains(id);
    if (isFavorite && !inUnfavorited) return;
    if (!isFavorite &&
        !inFavorites &&
        !inUnfavorited &&
        !state.entities.containsKey(id)) {
      return;
    }
    state = state.copyWith(
      favoritedAt: isFavorite
          ? state.favoritedAt
          : (Map.of(state.favoritedAt)..remove(id)),
      unfavoritedThisSession: Set.of(state.unfavoritedThisSession)..remove(id),
      entities: isFavorite
          ? state.entities
          : (Map.of(state.entities)..remove(id)),
    );
    _rememberUnfavorited();
    if (!isFavorite && inFavorites) _persistFavoritedAt();
  }

  bool _waits(String id) {
    final server = _server;
    return server != null && ref.read(unsentHeartsProvider).waits(server, id);
  }

  /// Lets go of what [service] has as a favourite no more: taken away on another
  /// device while this app was closed, or where the server says nothing of it
  /// (Plex). What was changed here meanwhile stays.
  Future<void> followServer(MusicService service) async {
    final before = state.favoritedAt;
    if (state.onDevice || before.isEmpty) return;
    final settled = DateTime.now().subtract(const Duration(minutes: 1));
    final waiting = {
      for (final id in before.keys)
        if (_waits(id)) id,
    };
    final there = {for (final e in await readFavourites(service)) e.id};
    if (!ref.mounted || state.onDevice) return;
    final gone = {
      for (final MapEntry(key: id, value: since) in before.entries)
        if (!there.contains(id) &&
            !waiting.contains(id) &&
            !_waits(id) &&
            state.favoritedAt[id] == since &&
            // The server may still be hearing of it.
            since.isBefore(settled))
          id,
    };
    if (gone.isEmpty) return;
    state = state.copyWith(
      favoritedAt: {
        for (final e in state.favoritedAt.entries)
          if (!gone.contains(e.key)) e.key: e.value,
      },
      entities: {
        for (final e in state.entities.entries)
          if (!gone.contains(e.key)) e.key: e.value,
      },
    );
    _persistFavoritedAt();
  }

  void _persistFavoritedAt() {
    if (state.onDevice) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final server = _server;
    prefs.setStringList(server == null ? _oldKey : prefKeyOf(server), [
      for (final e in state.favoritedAt.entries) _entryOf(e.key, e.value),
    ]);
  }
}

/// How long after the launch the favourites are compared with the server's
/// ([FavoritesRepository.followServer]): what is on screen is read first.
@visibleForTesting
Duration favouritesFollowDelay = const Duration(seconds: 8);

/// Compares them once for each server that comes into use. Watched by the shell
/// (`AppNavigation`).
final favouritesFollowServerProvider = Provider<void>((ref) {
  if (ref.watch(favouritesOnDeviceProvider)) return;
  final service = ref.watch(ownMusicServiceProvider);
  if (!service.isAuthenticated || !service.capabilities.favourites) return;
  final timer = Timer(favouritesFollowDelay, () async {
    try {
      await ref
          .read(favoritesRepositoryProvider.notifier)
          .followServer(service);
    } catch (e, s) {
      if (isNetworkFailure(e)) return;
      ErrorReporter.reportOnce(e, s, source: 'favourites', key: 'follow');
    }
  });
  ref.onDispose(timer.cancel);
});

// ─── Helpers ────────────────────────────────────────────────────────────
// Thin free functions so every consumer uses identical semantics.

/// Toggles the favorite flag for [entity]:
///   1. Updates the local repo optimistically (UI reflects instantly).
///   2. Calls `musicService.toggleFavorite` to persist server-side, or keeps
///      it on this device.
///   3. With the server out of reach it stays as it is, and the server is
///      told later ([UnsentHeartStore]).
///   4. Rolls the repo back if it throws otherwise.
///
/// Answers false when the server is still to be told.
///
/// This is the **only** path to change a favorite — menu, picker
/// sheet, detail screens all funnel through it.
Future<bool> toggleFavorite(WidgetRef ref, MediaEntity entity) =>
    _toggleFavorite(ref.read, entity);

/// [toggleFavorite] for what outlives its widget: a message's "Undo".
Future<bool> toggleFavoriteIn(
  ProviderContainer container,
  MediaEntity entity,
) => _toggleFavorite(container.read, entity);

/// [toggleFavorite] on [server], which is no longer the one in use: [entity]
/// is of [service], which still answers for it.
Future<bool> toggleFavoriteOf(
  WidgetRef ref,
  MediaEntity entity, {
  required String server,
  required MusicService service,
}) => _toggle(
  ref.read(favoritesOfServerProvider(server).notifier),
  ref.read(favoritesOfServerProvider(server)),
  entity,
  service,
  ref.read(unsentHeartsProvider),
);

Future<bool> _toggleFavorite(
  T Function<T>(ProviderListenable<T>) read,
  MediaEntity entity,
) => _toggle(
  read(favoritesRepositoryProvider.notifier),
  read(favoritesRepositoryProvider),
  entity,
  read(ownMusicServiceProvider),
  read(unsentHeartsProvider),
);

Future<bool> _toggle(
  FavoritesRepository repo,
  FavoritesState now,
  MediaEntity entity,
  MusicService service,
  UnsentHeartStore hearts,
) async {
  final server = repo._server;
  final previous = now.effectiveFavorite(
    entity.id,
    serverIsFavorite: entity.isFavorite,
  );
  final next = !previous;

  final takeBack = repo.setFavorite(entity, next);
  try {
    if (now.onDevice) {
      await repo.keep(entity, isFav: next);
      return true;
    }
    if (server == null) {
      await service.toggleFavorite(entity.id, next);
      return true;
    }
    return await hearts.inTurn(server, entity.id, () async {
      // Away since the launch, a server has no service to tell.
      if (service.capabilities.favourites) {
        try {
          await service.toggleFavorite(entity.id, next);
        } catch (e) {
          if (!isNetworkFailure(e)) rethrow;
          await hearts.keep(server, entity, favourite: next);
          return false;
        }
        try {
          await hearts.told(server, entity.id);
        } catch (e, s) {
          // The server has it: nothing to take back.
          ErrorReporter.reportOnce(
            e,
            s,
            source: 'favourites',
            key: 'told',
            context: 'letting go of what the server was to be told',
          );
        }
        return true;
      }
      await hearts.keep(server, entity, favourite: next);
      return false;
    });
  } catch (_) {
    takeBack();
    rethrow;
  }
}

/// Whether the server in use keeps favourites, or may: one away since the launch
/// cannot say, and is told later.
bool canFavourite(WidgetRef ref) {
  final service = ref.read(ownMusicServiceProvider);
  return service.capabilities.favourites ||
      !service.isAuthenticated && ref.read(ownServerIdProvider) != null;
}

/// Shape of the optimistic overlay applied by [applyFavoriteOverlay].
class FavoriteOverlay {
  /// Repository state to layer on top of the fetched list.
  final FavoritesState repo;

  /// Ids soft-deleted elsewhere in the app.
  final Set<String> deletedIds;

  const FavoriteOverlay({required this.repo, required this.deletedIds});
}

/// Reads the overlay atomically for use in widget `build`. Watching
/// both providers here keeps the rebuild surface tight and uniform.
FavoriteOverlay watchFavoriteOverlay(WidgetRef ref) => FavoriteOverlay(
  repo: ref.watch(favoritesRepositoryProvider),
  deletedIds: ref.watch(deletedEntityIdsProvider),
);

/// Applies the optimistic overlay to a server-fetched list.
///
/// - Drops soft-deleted items.
/// - Hides items the user just unfavorited (when
///   [filterToFavorites] is true).
/// - When [mergeAdditionsOfType] is set, appends items the user
///   just favorited elsewhere in the app that the fetched list
///   doesn't yet include (thus the caller sees fresh favorites
///   without a server re-fetch).
List<MediaEntity> applyFavoriteOverlay(
  WidgetRef ref,
  List<MediaEntity> fetched, {
  bool filterToFavorites = false,
  MediaItemType? mergeAdditionsOfType,
}) {
  final overlay = watchFavoriteOverlay(ref);
  final seen = <String>{};
  final out = <MediaEntity>[];

  for (final item in fetched) {
    if (overlay.deletedIds.contains(item.id)) continue;
    final isFav = overlay.repo.effectiveFavorite(
      item.id,
      serverIsFavorite: item.isFavorite,
    );
    if (filterToFavorites && !isFav) continue;
    seen.add(item.id);
    // Prefer the stored snapshot: it carries the user's edits
    // (isFavorite flipped on toggle). Server entity wins only when
    // we have no snapshot.
    //
    // The server entity is passed through *as is* when its flag is already
    // right: a fresh `copyWith` per item per build hands every card a
    // non-identical entity, and every card rebuilds.
    final snapshot = overlay.repo.entities[item.id];
    out.add(
      snapshot ??
          (item.isFavorite == isFav ? item : item.copyWith(isFavorite: isFav)),
    );
  }

  if (mergeAdditionsOfType != null) {
    for (final entity in overlay.repo.entities.values) {
      if (!overlay.repo.favoritedAt.containsKey(entity.id)) continue;
      if (seen.contains(entity.id)) continue;
      if (overlay.deletedIds.contains(entity.id)) continue;
      if (entity.type != mergeAdditionsOfType) continue;
      out.add(entity);
    }
  }

  return out;
}

/// [items] with the last favorited first. The others keep their order, after.
List<MediaEntity> latestFavoritesFirst(
  FavoritesState repo,
  List<MediaEntity> items,
) {
  final dated = [
    for (final e in items)
      if (repo.favoritedAt[e.id] case final at?) (e, at),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return [
    for (final (e, _) in dated) e,
    for (final e in items)
      if (!repo.favoritedAt.containsKey(e.id)) e,
  ];
}

/// In-place sort by "when the user favorited it", oldest first. Items the
/// user hasn't touched have no timestamp and come before the stamped ones.
void sortByFavoriteDate(WidgetRef ref, List<MediaEntity> items) {
  final repo = ref.watch(favoritesRepositoryProvider);
  items.sort((a, b) {
    final ta = repo.favoritedAt[a.id];
    final tb = repo.favoritedAt[b.id];
    if (ta != null && tb != null) return ta.compareTo(tb);
    if (ta != null) return 1;
    if (tb != null) return -1;
    return 0;
  });
}
