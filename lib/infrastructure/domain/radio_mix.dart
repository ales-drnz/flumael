import 'dart:math';

import 'package:flumael/infrastructure/models/media_entity.dart';

/// The pure part of a radio (`MusicService.getRadio`), shared by the
/// backends that assemble one themselves (Plex, the indexed ones).
/// Jellyfin's instant mix is the server's own and uses none of this.
abstract final class RadioMix {
  /// How many songs a radio starts from.
  static const _seeds = 3;

  /// Up to three songs of [tracks] to seed a radio from: the most played
  /// first; when nothing was played, picks spread evenly over the list, so
  /// an album's seeds are not its first three tracks.
  static List<MediaEntity> representatives(List<MediaEntity> tracks) {
    final songs = [
      for (final t in tracks)
        if (t.type == MediaItemType.song) t,
    ];
    if (songs.length <= _seeds) return songs;
    final played = [
      for (final t in songs)
        if ((t.playCount ?? 0) > 0) t,
    ];
    // Stable: equal counts keep the list's own order.
    final ranked = [for (var i = 0; i < played.length; i++) (i, played[i])]
      ..sort((a, b) {
        final byCount = (b.$2.playCount ?? 0).compareTo(a.$2.playCount ?? 0);
        return byCount != 0 ? byCount : a.$1.compareTo(b.$1);
      });
    final out = <MediaEntity>[for (final r in ranked.take(_seeds)) r.$2];
    if (out.length == _seeds) return out;
    final taken = {for (final t in out) t.id};
    final rest = [
      for (final t in songs)
        if (!taken.contains(t.id)) t,
    ];
    final missing = _seeds - out.length;
    for (var i = 0; i < missing; i++) {
      out.add(rest[(i * rest.length) ~/ missing]);
    }
    return out;
  }

  /// [list] in an order drawn from [random] (Fisher–Yates on a copy).
  static List<T> shuffled<T>(List<T> list, Random random) {
    final out = [...list];
    for (var i = out.length - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final tmp = out[i];
      out[i] = out[j];
      out[j] = tmp;
    }
    return out;
  }

  /// Round-robin over [sources]: one from each in turn, so no single seed
  /// or artist runs for ten tracks in a row. Songs only; each id once; never
  /// an id of [excludeIds] or a track of an album in [excludeAlbumIds];
  /// [limit] tracks at most.
  static List<MediaEntity> interleave(
    List<List<MediaEntity>> sources, {
    required int limit,
    Set<String> excludeIds = const {},
    Set<String> excludeAlbumIds = const {},
  }) {
    final out = <MediaEntity>[];
    final seen = <String>{...excludeIds};
    final cursors = List<int>.filled(sources.length, 0);
    var progressed = true;
    while (out.length < limit && progressed) {
      progressed = false;
      for (var s = 0; s < sources.length && out.length < limit; s++) {
        final source = sources[s];
        while (cursors[s] < source.length) {
          final t = source[cursors[s]++];
          if (t.type != MediaItemType.song) continue;
          if (!seen.add(t.id)) continue;
          if (t.albumId != null && excludeAlbumIds.contains(t.albumId)) {
            continue;
          }
          out.add(t);
          progressed = true;
          break;
        }
      }
    }
    return out;
  }
}
