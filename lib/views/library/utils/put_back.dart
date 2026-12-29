import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/playlist_groups.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

/// Songs taken out of a playlist, to be put back where they were. A server
/// only adds at the end, so each is added and then moved, after what was over
/// it: the playlist may have changed meanwhile.
///
/// A failure leaves it where it got to: [run] again goes on from there, and
/// adds nothing twice.
class PutBack {
  PutBack({
    required this.service,
    required this.playlistId,
    required this.before,
    required this.gone,
  });

  final MusicService service;
  final String playlistId;

  /// The playlist as it was.
  final List<MediaEntity> before;

  /// The places in [before] of what was taken out, in order.
  final List<int> gone;

  int _added = 0;

  /// How many are in the right place.
  int _placed = 0;

  /// Whether they are all in the playlist, wherever.
  bool get added => _added == gone.length;

  static String _entry(MediaEntity t) => t.playlistItemId ?? t.id;

  Future<void> run() async {
    if (!added) {
      try {
        await service.addToPlaylist(playlistId, [
          for (final i in gone.skip(_added)) before[i].id,
        ]);
        _added = gone.length;
      } on PartlyAdded catch (e) {
        _added += e.added;
        rethrow;
      }
    }
    final now = [...await service.getPlaylistTracks(playlistId)];
    // They came in one after the other, with new names for their entries.
    final tail = now.length - (gone.length - _placed);
    final entries = <int, MediaEntity>{};
    for (final (n, i) in gone.skip(_placed).indexed) {
      final at = tail + n;
      if (at < 0 || now[at].id != before[i].id) {
        throw StateError('the songs added are not at the end');
      }
      entries[i] = now[at];
    }
    for (final MapEntry(key: i, value: entry) in entries.entries) {
      final from = now.indexOf(entry);
      now.removeAt(from);
      final to = _placeOf(i, now);
      if (to != from) {
        await service.movePlaylistItem(
          playlistId,
          entry,
          to,
          after: to > 0 ? now[to - 1] : null,
        );
      }
      now.insert(to, entry);
      _names[i] = _entry(entry);
      _placed++;
    }
  }

  /// What the entries put back are called now.
  final Map<int, String> _names = {};

  /// Under the nearest song over it that is still there.
  int _placeOf(int i, List<MediaEntity> now) {
    for (var over = i - 1; over >= 0; over--) {
      final name = _names[over] ?? _entry(before[over]);
      final at = now.indexWhere((t) => _entry(t) == name);
      if (at >= 0) return at + 1;
    }
    return 0;
  }
}
