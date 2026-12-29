import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How many detail pages' lists [libraryScreenCacheProvider] keeps.
const libraryScreenCachePerItemLimit = 24;

/// The library list screens' cache (artists, albums, songs, a detail
/// page's tracks…), kept for the session; `invalidate` empties it.
///
/// A plain object, not a notifier: nothing watches it. Screens read it when
/// they open and write it as pages land. As a `Notifier`, every page written
/// would copy every entry of every list to publish a state nobody listens to.
final libraryScreenCacheProvider = Provider<LibraryScreenCache>(
  (ref) => LibraryScreenCache(),
);

/// Lists by key ('albums', `album_tracks_<id>`, …), least recently set
/// first.
class LibraryScreenCache {
  final Map<String, List<MediaEntity>> _lists = {};

  /// Keys that name one album, playlist, artist or genre. There is one per
  /// detail page ever opened, so they are the keys that are bounded,
  /// least-recently-*set* first, or a long session would keep every tracklist
  /// it has seen. The list screens' own keys ('albums', 'songs', …) are few and
  /// fixed. A new per-item prefix belongs here, or it is unbounded.
  static const _perItemPrefixes = [
    'album_tracks_',
    'playlist_tracks_',
    'artist_albums_',
    'genre_albums_',
  ];

  static bool _isPerItem(String key) =>
      _perItemPrefixes.any((p) => key.startsWith(p));

  /// The keys held, least recently set first.
  Iterable<String> get keys => _lists.keys;

  void set(String key, List<MediaEntity> items) {
    // Re-inserted at the end, so insertion order is recency order.
    _lists
      ..remove(key)
      ..[key] = items;
    if (!_isPerItem(key)) return;
    final perItem = _lists.keys.where(_isPerItem).toList();
    for (var i = 0; i < perItem.length - libraryScreenCachePerItemLimit; i++) {
      _lists.remove(perItem[i]);
    }
  }

  List<MediaEntity>? get(String key) => _lists[key];

  void clear(String key) => _lists.remove(key);

  /// Replaces [entity] wherever a list holds it (a rename, a favourite).
  void updateEntity(MediaEntity entity) {
    for (final entry in _lists.entries.toList()) {
      final index = entry.value.indexWhere((e) => e.id == entity.id);
      if (index == -1) continue;
      // A playlist's row keeps its entry id: the entity handed in is the
      // track as listed elsewhere.
      final entryId = entry.value[index].playlistItemId;
      _lists[entry.key] = [...entry.value]
        ..[index] = entryId == null || entity.playlistItemId != null
            ? entity
            : entity.copyWith(playlistItemId: entryId);
    }
  }

  /// Drops the item [id] from every list (it was deleted).
  void removeEntity(String id) {
    for (final entry in _lists.entries.toList()) {
      final index = entry.value.indexWhere((e) => e.id == id);
      if (index == -1) continue;
      _lists[entry.key] = [...entry.value]..removeAt(index);
    }
  }
}
