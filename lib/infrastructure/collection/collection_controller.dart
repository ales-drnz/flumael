import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_file.dart';
import 'package:flumael/infrastructure/collection/collection_finder.dart';
import 'package:flumael/infrastructure/collection/collection_library.dart';
import 'package:flumael/infrastructure/collection/collection_store.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the user chose of their own server for the Library.
final collectionProvider = NotifierProvider<CollectionController, Collection>(
  CollectionController.new,
);

/// Goes up when the Library's lists have changed on disk: after a choice, and
/// as what follows from it is read. A list listens to it, never to the choice
/// itself, which is ahead of the disk.
final collectionRevisionProvider = NotifierProvider<CollectionRevision, int>(
  CollectionRevision.new,
);

class CollectionRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final collectionStoreProvider = Provider<CollectionStore?>((ref) {
  final server = ref.watch(ownServerIdProvider);
  return server == null
      ? null
      : CollectionStore(ref.watch(localMusicDatabaseProvider), server);
});

/// The user's own server through what they chose of it, or null where the
/// Library shows everything.
final collectionLibraryProvider = Provider<CollectionLibrary?>((ref) {
  if (!ref.watch(collectionProvider.select((c) => c.on))) return null;
  final store = ref.watch(collectionStoreProvider);
  return store == null
      ? null
      : CollectionLibrary(ref.watch(favouritingServiceProvider), store);
});

class CollectionController extends Notifier<Collection> {
  CollectionController({
    this.quiet = const Duration(seconds: 30),
    this.rest = const Duration(minutes: 5),
  });

  /// How long the server's lists must have stood still before the artists are
  /// read again: a scan speaks all the time.
  final Duration quiet;

  /// An artist read this lately waits before being read again.
  final Duration rest;

  /// The servers whose Library shows only what was chosen.
  static const String prefKey = 'collection_servers';

  /// Where the order the user gave the wall of [serverId] is kept.
  static String orderKeyOf(String serverId) => 'collection_order_$serverId';

  /// How old what follows from a piece may be: an artist's new album shows the
  /// day after.
  static const Duration _artistsAge = Duration(days: 1);
  static const Duration _albumsAge = Duration(days: 14);

  /// The most pieces read again in one go, beside the new ones.
  static const int _againAtOnce = 60;
  static const int _atOnce = 3;

  /// The pieces looked at once for each launch, whatever their age, and the age
  /// under which none is.
  static const int _samples = 3;
  static const Duration _sampleAge = Duration(days: 1);

  /// The errors of the server one after the other that mean it is away, and
  /// not one item it cannot read.
  static const int _errorsInRow = 3;

  bool _sampled = false;

  /// A piece was found under another id: all of them are being looked at.
  bool _checkingAll = false;

  CollectionStore? _store;
  late MusicService _service;

  /// Changes with the server: what was started for another writes nothing.
  Object _here = Object();
  Future<void> _writing = Future.value();

  /// What the disk of the server in use has, and what it is to have once
  /// [_writing] is over.
  _Kept _kept = _Kept(Collection(loaded: false));

  /// Waiting for [quiet], and for the artists still at [rest].
  Timer? _whenQuiet;
  Timer? _whenRested;

  @override
  Collection build() {
    _store = ref.watch(collectionStoreProvider);
    _service = ref.watch(ownMusicServiceProvider);
    final here = _here = Object();
    _filling = null;
    _sampled = _checkingAll = false;
    ref.onDispose(() {
      _whenQuiet?.cancel();
      _whenRested?.cancel();
      if (identical(_here, here)) _here = Object();
    });
    if (_store case final store?) unawaited(_load(store, here));
    return Collection(on: _onAtOnce(), loaded: false);
  }

  /// Known before the rest is read, so that the app does not open on
  /// everything and then turn.
  bool _onAtOnce() {
    try {
      return ref
              .read(sharedPreferencesProvider)
              .getStringList(prefKey)
              ?.contains(_store?.serverId) ??
          false;
    } catch (_) {
      // Not there in a test: [_load] says.
      return false;
    }
  }

  Future<void> _load(CollectionStore store, Object here) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final on =
          prefs.getStringList(prefKey)?.contains(store.serverId) ?? false;
      final read = await store.load(on: on);
      if (!identical(here, _here)) return;
      state = read;
      _kept = _Kept(read);
      _ready.remove(here)?.complete();
      unawaited(fill());
    } catch (e, s) {
      _report(e, s, 'reading the library');
      // Everything is shown, and nothing is written over what is there.
      if (identical(here, _here)) state = Collection(loaded: false);
      _ready.remove(here)?.completeError(e, s);
    }
  }

  final Map<Object, Completer<void>> _ready = {};

  /// When what was chosen is known.
  Future<void> whenLoaded() {
    if (state.loaded) return Future.value();
    final waiting = _ready[_here] ??= Completer<void>();
    // Whoever does not wait for it does not have to catch it.
    waiting.future.ignore();
    return waiting.future;
  }

  static void _report(Object e, StackTrace s, String what) =>
      ErrorReporter.report(e, s, source: 'library', context: what);

  /// Shows only what was chosen, or everything.
  Future<void> turn({required bool on}) async {
    final store = _store;
    if (store == null || state.on == on) return;
    state = state.copyWith(on: on);
    final prefs = await SharedPreferences.getInstance();
    final servers = {...?prefs.getStringList(prefKey)};
    on ? servers.add(store.serverId) : servers.remove(store.serverId);
    await prefs.setStringList(prefKey, servers.toList());
    if (on) unawaited(fill());
  }

  Future<void> add(MediaEntity piece) => _become(state.adding(piece));

  Future<void> addAll(Iterable<MediaEntity> pieces) =>
      _become(pieces.fold(state, (c, p) => c.adding(p)));

  Future<void> remove(MediaEntity piece) => _become(state.removing(piece));

  Future<void> toggle(MediaEntity item) =>
      state.holds(item) ? remove(item) : add(item);

  Future<void> setAside(MediaEntity item) => _become(state.settingAside(item));

  Future<void> suggestAgain(MediaEntity item) =>
      _become(state.suggestingAgain(item));

  /// Puts [collection] in the place of what there is: an import, or its undo.
  Future<void> put(Collection collection) async {
    await _become(
      collection.copyWith(on: state.on, throughArtist: state.throughArtist),
    );
    await turn(on: collection.on);
  }

  /// Seen at once, written after; what follows from it is read behind.
  Future<void> _become(Collection now) {
    final store = _store;
    final before = state;
    // Not read yet: it would be written over.
    if (store == null || !before.loaded || identical(now, before)) {
      return Future.value();
    }
    state = now;
    final here = _here;
    final kept = _kept..asked = now;
    return _writing = _writing.then((_) async {
      try {
        // As they are by now: a move may have given the pieces other ids.
        final asked = kept.asked;
        await store.write(kept.written, asked);
        kept.written = asked;
        await _changed(store, here);
      } catch (e, s) {
        _report(e, s, 'keeping the library');
        // What is on the disk is what there is.
        if (identical(here, _here)) await _load(store, here);
        return;
      }
      if (identical(here, _here)) unawaited(fill());
    });
  }

  /// The lists on disk are others.
  Future<void> _changed(CollectionStore store, Object here) async {
    final through = await store.throughArtist();
    if (!identical(here, _here)) return;
    state = state.copyWith(throughArtist: through);
    ref.read(collectionRevisionProvider.notifier).bump();
  }

  // What follows from the choice.

  Future<void>? _filling;
  bool _again = false;

  /// Reads the albums of the artists and the songs of the albums that are
  /// not known yet, or are old. A few at a time and in the background: what
  /// cannot be read now is at the next occasion.
  Future<void> fill() {
    if (_filling case final now?) {
      _again = true;
      return now;
    }
    // Whoever added a piece may leave its page: this goes on.
    final work = RequestScope.detached(_fill);
    _filling = work;
    return work.whenComplete(() {
      if (!identical(_filling, work)) return;
      _filling = null;
      if (_again) {
        _again = false;
        unawaited(fill());
      }
    });
  }

  Future<void> _fill() async {
    if (!ref.mounted) return;
    final store = _store;
    final here = _here;
    final service = _service;
    if (store == null || !state.on || !service.isAuthenticated) return;
    try {
      final now = DateTime.now();
      final all = await store.wanted(
        artistsBefore: now.subtract(_artistsAge),
        albumsBefore: now.subtract(_albumsAge),
      );
      final old = all.where((w) => !w.first);
      final samples = _sampled || _checkingAll
          ? const <CollectionWant>[]
          : await store.oldest(_samples, now.subtract(_sampleAge));
      _sampled = true;
      final seen = <String>{};
      final wants = [
        for (final w in [
          ...samples,
          ...old.where((w) => w.mark != CollectionMark.added),
          ...all.where((w) => w.first),
          ...old
              .where((w) => w.mark == CollectionMark.added)
              .take(_checkingAll ? old.length : _againAtOnce),
        ])
          if (seen.add(w.piece.id)) w,
      ];
      var next = 0;
      var away = false;
      // What the server failed on, once: asked again after all the others.
      final failed = <String>{};
      var errors = 0;
      final checked = <String>{};
      final moves = <({CollectionWant want, MediaEntity to})>[];
      var moved = false;
      var unsettled = false;
      Future<void> settle() {
        unsettled = false;
        return store.settle();
      }

      final told = Stopwatch()..start();
      Future<void> work() async {
        while (next < wants.length && !away && identical(here, _here)) {
          final want = wants[next++];
          try {
            final (:renamed, :elsewhere) = await _fillOne(service, store, want);
            errors = 0;
            checked.add(want.piece.id);
            if (renamed) moved = true;
            if (elsewhere != null) {
              moves.add((want: want, to: elsewhere));
              if (!_checkingAll && identical(here, _here)) {
                _checkingAll = true;
                await store.wantAll();
              }
            }
            unsettled = true;
          } catch (e, s) {
            final failing = isServerError(e);
            if (failing && ++errors < _errorsInRow) {
              if (failed.add(want.piece.id)) wants.add(want);
              continue;
            }
            if (failing || isNetworkFailure(e)) {
              // The server is away: all of it waits.
              away = true;
              return;
            }
            ErrorReporter.reportOnce(
              e,
              s,
              source: 'library',
              key: 'collection-fill',
              context: 'reading what was added',
            );
          }
          // Not at each one: every list on screen reads itself again.
          if (told.elapsedMilliseconds > 1500) {
            told.reset();
            if (unsettled) await settle();
            if (identical(here, _here)) await _changed(store, here);
          }
        }
      }

      if (wants.isEmpty) return;
      try {
        await Future.wait([
          for (var i = 0; i < math.min(_atOnce, wants.length); i++) work(),
        ]);
      } finally {
        // Also when it was cut short: what was read is there.
        if (unsettled) await settle();
        if ((moved || moves.isNotEmpty) &&
            await _follow(store, here, moves, checked)) {
          moved = true;
        }
      }
      if (!identical(here, _here)) return;
      if (!moved && !away) _checkingAll = false;
      await _changed(store, here);
      if (moved && identical(here, _here)) {
        // Known by other ids now, and still to be read under those.
        _again = true;
      }
    } catch (e, s) {
      _report(e, s, 'following the library');
    }
  }

  /// Writes [moves] and takes up what is on the disk after them, in one turn
  /// of [_writing]: what the user changes meanwhile is still to be written, and
  /// follows the ids it was about. Whether anything moved.
  Future<bool> _follow(
    CollectionStore store,
    Object here,
    List<({CollectionWant want, MediaEntity to})> moves,
    Set<String> checked,
  ) async {
    var any = false;
    await (_writing = _writing.then((_) async {
      try {
        final ids = await store.move(moves, checked);
        any = ids.isNotEmpty;
        final read = await store.load(on: true);
        if (!identical(here, _here)) return;
        final kept = _kept;
        state = read
            .following(kept.written, kept.asked, ids)
            .copyWith(on: state.on);
        kept
          ..written = read
          ..asked = state;
      } catch (e, s) {
        _report(e, s, 'following the pieces that moved');
      }
    }));
    return any;
  }

  static const int _page = 200;

  /// Whether the piece has another name now, and what it is on the server when
  /// that has another id: moving it there is the caller's.
  static Future<({bool renamed, MediaEntity? elsewhere})> _fillOne(
    MusicService service,
    CollectionStore store,
    CollectionWant want,
  ) async {
    const asItWas = (renamed: false, elsewhere: null);
    final piece = want.piece;
    // Read again: it may have gone from the server, have another id there, or
    // have left its own to something else.
    if (!want.first ||
        want.addedAt.isBefore(DateTime.now().subtract(_sampleAge))) {
      final gone = CollectionStore.isGone(piece.id);
      final entry = CollectionEntry.of(
        gone ? piece.copyWith(id: '') : piece,
        want.mark,
      );
      final there = gone ? null : await service.getItem(piece.id);
      if (there == null || !CollectionFinder.same(entry, there)) {
        final now = await CollectionFinder(service).find(entry);
        if (now != null && now.id != piece.id) {
          return (renamed: false, elsewhere: now);
        }
        if (there != null && await _renamed(service, store, piece, there)) {
          await store.rename(want, there);
          return (renamed: true, elsewhere: null);
        }
        // Not there at all: it stays, as it was.
        await store.keep(piece);
        return asItWas;
      }
    }
    if (want.mark != CollectionMark.added || piece.type == MediaItemType.song) {
      await store.keep(piece);
      return asItWas;
    }
    if (piece.type == MediaItemType.album) {
      await store.fill(
        want,
        albums: const [],
        songs: await service.getAlbumTracks(piece.id),
      );
      return asItWas;
    }
    final albums = <MediaEntity>[];
    while (true) {
      final some = await service.getArtistAlbums(
        piece.id,
        startIndex: albums.length,
        limit: _page,
      );
      albums.addAll(some);
      if (some.length < _page) break;
    }
    final here = {for (final a in albums) a.id};
    final songs = await service.getArtistTracks(piece.id);
    await store.fill(
      want,
      albums: albums,
      // On other artists' albums they are not the artist's to bring.
      songs: [
        for (final s in songs)
          if (here.contains(s.albumId)) s,
      ],
    );
    return asItWas;
  }

  /// Whether [there] is [piece] under a corrected name, and not something else
  /// that has its id now: an artist is known by the albums, an album by the
  /// songs, and a song by its place and its length. In doubt it is not.
  static Future<bool> _renamed(
    MusicService service,
    CollectionStore store,
    MediaEntity piece,
    MediaEntity there,
  ) async {
    if (there.type != piece.type) return false;
    if (piece.type == MediaItemType.song) {
      return piece.durationTicks != null &&
          piece.durationTicks == there.durationTicks &&
          piece.indexNumber == there.indexNumber &&
          foldedName(piece.album ?? '') == foldedName(there.album ?? '');
    }
    final had = {
      for (final name in await store.namesUnder(piece)) foldedName(name),
    };
    if (had.isEmpty) return false;
    final has = piece.type == MediaItemType.artist
        ? await service.getArtistAlbums(piece.id, limit: _page)
        : await service.getAlbumTracks(piece.id);
    return has.any((e) => had.contains(foldedName(e.name)));
  }

  /// The server says that [ids] have changed, or that its lists have: what is
  /// in the Library of them is read again. [settled] says that no more is to
  /// come, and there is nothing to wait for.
  Future<void> serverChanged(
    Set<String> ids, {
    bool lists = false,
    bool settled = false,
  }) async {
    final store = _store;
    final here = _here;
    if (store == null || !state.on) return;
    try {
      final mine = await store.known(ids);
      final items = <MediaEntity>[];
      // A scan names everything: the rest waits for its turn.
      for (final id in mine.take(_againAtOnce)) {
        if (!identical(here, _here)) return;
        if (await _service.getItem(id) case final item?) items.add(item);
      }
      if (await store.refresh(items) && identical(here, _here)) {
        await _changed(store, here);
      }
      if (lists && identical(here, _here)) {
        await _wantArtists(store, here, DateTime.now(), settled: settled);
      }
    } catch (e, s) {
      if (isNetworkFailure(e) || isRequestCancelled(e)) return;
      _report(e, s, 'a change on the server');
    }
  }

  /// The artists read before [changedAt] are to be read again once it is
  /// quiet, those at rest once they have rested.
  Future<void> _wantArtists(
    CollectionStore store,
    Object here,
    DateTime changedAt, {
    bool settled = false,
  }) async {
    try {
      final left = await store.wantArtists(
        changedAt: changedAt,
        restedBefore: DateTime.now().subtract(settled ? Duration.zero : rest),
      );
      if (!identical(here, _here)) return;
      _whenQuiet?.cancel();
      _whenQuiet = Timer(
        settled ? Duration.zero : quiet,
        () => unawaited(fill()),
      );
      _whenRested?.cancel();
      _whenRested = left
          ? Timer(rest, () => unawaited(_wantArtists(store, here, changedAt)))
          : null;
    } catch (e, s) {
      _report(e, s, 'a change on the server');
    }
  }

  /// What [entries], read from a file, are on this server.
  Future<({Collection found, List<CollectionEntry> missing})> look(
    List<CollectionEntry> entries, {
    void Function(double done)? onProgress,
    bool Function()? stopped,
  }) async {
    final items = await CollectionFinder(
      _service,
    ).findAll(entries, onProgress: onProgress, stopped: stopped);
    List<MediaEntity> of(CollectionMark mark) {
      final seen = <String>{};
      return [
        for (final (i, e) in items.indexed)
          if (e != null && entries[i].mark == mark && seen.add(e.id)) e,
      ];
    }

    return (
      found: Collection(
        on: true,
        pieces: of(CollectionMark.added),
        excepted: of(CollectionMark.excepted),
        setAside: of(CollectionMark.setAside),
      ),
      missing: [
        for (final (i, e) in items.indexed)
          if (e == null && entries[i].mark == CollectionMark.added) entries[i],
      ],
    );
  }
}

class _Kept {
  _Kept(this.written) : asked = written;

  Collection written;
  Collection asked;
}
