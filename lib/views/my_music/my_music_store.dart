import 'dart:async';

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/library_playlists.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The one brick that holds every song added alone.
const songsBrick = MediaEntity(
  id: 'my-songs',
  name: '',
  type: MediaItemType.song,
);

/// The order given to the wall by hand, by id: the Library keeps its own, by
/// when each piece was added. Of each server, and there at the next launch.
final wallOrderProvider = NotifierProvider<WallOrder, List<String>>(
  WallOrder.new,
);

class WallOrder extends Notifier<List<String>> {
  /// The last one set beside each piece, so that several stand in the order
  /// they came.
  final Map<String, String> _branch = {};

  /// Null where no server is in use.
  String? _key;

  @override
  List<String> build() {
    _branch.clear();
    final server = ref.watch(ownServerIdProvider);
    final key = _key = server == null
        ? null
        : CollectionController.orderKeyOf(server);
    return key == null
        ? const []
        : ref.read(sharedPreferencesProvider).getStringList(key) ?? const [];
  }

  void _keep(List<String> ids) {
    state = ids;
    if (_key case final key?) {
      unawaited(ref.read(sharedPreferencesProvider).setStringList(key, ids));
    }
  }

  /// [id] beside [beside], among those that are [there] now.
  void place(String id, {required String beside, required List<String> there}) {
    if (there.contains(id)) return;
    var at = there.indexOf(_branch[beside] ?? '');
    if (at < 0) at = there.indexOf(beside);
    if (at < 0) return;
    _branch[beside] = id;
    _keep([...there]..insert(at + 1, id));
  }

  void set(List<String> ids) {
    _branch.clear();
    _keep(ids);
  }
}

/// The person's music as the wall shows it: what was added, their own
/// playlists, and among them one place for the songs. Null while the Library
/// shows everything.
final myMusicProvider = Provider<List<MediaEntity>?>((ref) {
  if (!ref.watch(collectingProvider)) return null;
  final pieces = ref.watch(collectionProvider.select((c) => c.pieces));
  final order = ref.watch(wallOrderProvider);
  final playlists =
      ref.watch(libraryPlaylistsProvider).value ?? const <MediaEntity>[];
  final all = {
    for (final p in [
      for (final p in pieces) p.type == MediaItemType.song ? songsBrick : p,
      // The server may have a great many: never before what was chosen.
      ...playlists,
    ])
      p.id: p,
  };
  final placed = order.toSet();
  return [
    for (final id in order) ?all[id],
    for (final p in all.values)
      if (!placed.contains(p.id)) p,
  ];
});

/// The songs added one by one, the last first.
final mySongsProvider = Provider<List<MediaEntity>>((ref) {
  final pieces = ref.watch(collectionProvider.select((c) => c.pieces));
  return [
    for (final p in pieces.reversed)
      if (p.type == MediaItemType.song) p,
  ];
});
