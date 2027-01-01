import 'package:flumael/infrastructure/collection/collection_finder.dart'
    show foldedName;
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

/// The orders in which a playlist's songs are looked at.
enum SongOrder {
  /// Its own.
  own,

  /// The last ones first: a playlist grows at its end.
  added,
  title,
  artist,
  album,
}

/// A long list of songs as it is looked at on its page: in an order, and what
/// is looked for among them. The list itself never changes.
class SongLook {
  /// From how many songs on there is something to find or to put in order.
  static const int over = 50;

  SongOrder order = SongOrder.own;

  /// What is looked for, as [foldedName] writes it; empty for nothing.
  String wanted = '';

  List<MediaEntity>? _from;
  SongOrder _by = SongOrder.own;
  List<MediaEntity> _inOrder = const [];

  bool get plain => order == SongOrder.own && wanted.isEmpty;

  /// Whether [songs] have the field and the order over them.
  bool shownFor(List<MediaEntity> songs) => songs.length > over || !plain;

  /// Looks for [words]; whether that changes anything.
  bool look(String words) {
    // A line of signs alone looks for nothing.
    final next = words.trim().isEmpty ? '' : foldedName(words);
    if (next == wanted) return false;
    wanted = next;
    return true;
  }

  /// [songs] in the order chosen: the same list as long as neither changes.
  List<MediaEntity> of(List<MediaEntity> songs) {
    if (order == SongOrder.own) return songs;
    if (identical(songs, _from) && order == _by) return _inOrder;
    _from = songs;
    _by = order;
    return _inOrder = order == SongOrder.added
        ? songs.reversed.toList()
        : _byName(songs);
  }

  List<MediaEntity> _byName(List<MediaEntity> songs) {
    List<Object> keys(MediaEntity t) {
      final title = nameKey(t.name);
      final artist = nameKey(t.artist ?? '');
      final album = nameKey(t.album ?? '');
      final place = [t.parentIndexNumber ?? 0, t.indexNumber ?? 0];
      return switch (order) {
        SongOrder.artist => [artist, album, ...place, title],
        SongOrder.album => [album, artist, ...place, title],
        _ => [title, artist],
      };
    }

    final keyed = [for (final (i, t) in songs.indexed) (keys(t), i, t)]
      ..sort((a, b) {
        for (var k = 0; k < a.$1.length; k++) {
          final by = (a.$1[k] as Comparable<Object>).compareTo(b.$1[k]);
          if (by != 0) return by;
        }
        return a.$2 - b.$2;
      });
    return [for (final (_, _, t) in keyed) t];
  }

  /// Those of [songs], which are in order already, that match what is looked
  /// for, with their places.
  List<(int, MediaEntity)> found(List<MediaEntity> songs) => [
    for (final (i, t) in songs.indexed)
      if (wanted.isEmpty || _matches(t)) (i, t),
  ];

  bool _matches(MediaEntity t) => [
    t.name,
    ...t.artistNames,
    ?t.artist,
    ?t.album,
  ].any((words) => foldedName(words).contains(wanted));
}
