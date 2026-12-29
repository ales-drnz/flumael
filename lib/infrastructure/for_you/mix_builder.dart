import 'dart:math' as math;

import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// What the feed has already used.
///
/// A use lowers a track's chances, it does not forbid it: on a small library
/// a ban would starve the later mixes.
class MixLedger {
  final Map<String, int> _uses = {};

  void add(Iterable<String> trackIds) {
    for (final id in trackIds) {
      _uses[id] = (_uses[id] ?? 0) + 1;
    }
  }

  /// How many mixes have it.
  int uses(String trackId) => _uses[trackId] ?? 0;
}

/// A mix good enough to show.
@immutable
class BuiltMix {
  final MixSpec spec;

  /// In the order they play.
  final List<MediaEntity> tracks;

  /// The artists it has most of, four at most.
  final List<String> topArtistNames;

  /// Up to four distinct albums, for the composite cover.
  final List<String> coverAlbumIds;

  const BuiltMix({
    required this.spec,
    required this.tracks,
    required this.topArtistNames,
    required this.coverAlbumIds,
  });
}

/// Turns a [MixSpec] and its candidates into an ordered mix, or into nothing.
///
/// Pure and the same all day: score, pick one at a time, keep an artist's
/// tracks apart, and drop the mix if it came out thin or a copy.
class MixBuilder {
  /// Tracks of a mix, about two hours, and the least worth showing.
  static const int size = 30;
  static const int minTracks = 12;
  static const int minArtists = 4;

  /// The most of one artist: a fifth.
  static const int maxPerArtist = 6;

  /// What a track is worth for each one already in the mix by its artist, and
  /// again for each from its album. Most of the variety comes from this.
  static const double _sameAgain = 0.8;

  /// What a track already used by the feed is worth, for each use.
  static const double _usedAlready = 0.3;

  /// How far the day's draw moves the scores: enough to change the mix, not
  /// enough to bring up what does not appeal.
  static const double _daySpread = 0.2;

  /// Half the wish to hear a track again is back after three days.
  static const double _restDays = 3;

  /// What a track nothing is known about scores: a chance, no more.
  static const double _unknown = 0.05;

  final TasteProfile profile;
  final MixLedger ledger;
  final DateTime now;

  /// The day's chance for one mix.
  final DayDraw draw;

  MixBuilder({
    required this.profile,
    required this.ledger,
    required this.draw,
    DateTime? now,
  }) : now = now ?? DateTime.now();

  /// [spec] filled from [candidates], or null when what came out is not worth
  /// a card. It is dropped, never padded.
  BuiltMix? build(MixSpec spec, List<MediaEntity> candidates) {
    final seen = <String>{};
    final pool = <_Scored>[
      for (final track in candidates)
        if (track.type == MediaItemType.song &&
            seen.add(track.id) &&
            (spec.filter?.call(track) ?? true))
          _Scored(
            track,
            _score(track, spec),
            isNew: !profile.isFamiliar(track),
            isUsed: ledger.uses(track.id) > 0,
          ),
    ]..sort((a, b) => b.score.compareTo(a.score));

    final picked = _pick(pool, spec.newShare);
    if (picked.length < minTracks) return null;
    if ({for (final p in picked) p.artist}.length < minArtists) return null;
    // Mostly what other mixes have: the same card under another name.
    final used = picked.where((p) => p.isUsed).length;
    if (used * 2 > picked.length) return null;

    final tracks = [for (final p in _apart(picked)) p.track];
    return BuiltMix(
      spec: spec,
      tracks: tracks,
      topArtistNames: _topArtistNames(tracks),
      coverAlbumIds: {
        for (final t in tracks) t.albumId ?? t.id,
      }.take(4).toList(),
    );
  }

  double _score(MediaEntity track, MixSpec spec) {
    var score = _unknown + profile.appeal(track, now: spec.now);
    final last = profile.tracks[track.id]?.last;
    if (last != null && !spec.repeats) {
      final days = math.max(0, now.difference(last).inMinutes) / 1440;
      score *= 1 - math.pow(0.5, days / _restDays);
    }
    score *= math.pow(_usedAlready, ledger.uses(track.id));
    return score * draw.factor(track.id, _daySpread);
  }

  /// Takes the best track left, one at a time, each artist and album worth
  /// less at every track. New and known tracks take turns by [newShare], a
  /// known one first. With no new track left the known ones go on; with no
  /// known one that other mixes have not taken, the mix ends there, or
  /// goes on with the best of all if it is still under [minTracks]: shorter
  /// rather than full of more new music than the listener takes to.
  static List<_Scored> _pick(List<_Scored> pool, double? newShare) {
    final left = [...pool];
    final picked = <_Scored>[];
    final artists = <String, int>{};
    final albums = <String, int>{};
    var news = 0;

    int best({bool? isNew}) {
      var at = -1;
      var top = -1.0;
      for (final (i, c) in left.indexed) {
        // The pool is sorted and repeats only lower a score.
        if (c.score <= top) break;
        if (isNew != null && (c.isUsed || c.isNew != isNew)) continue;
        final n = artists[c.artist] ?? 0;
        if (n >= maxPerArtist) continue;
        final value =
            c.score * math.pow(_sameAgain, n + (albums[c.track.albumId] ?? 0));
        if (value > top) (at, top) = (i, value);
      }
      return at;
    }

    while (picked.length < size) {
      final wanted = newShare == null
          ? null
          : news < (newShare * (picked.length + 1)).floor();
      var at = best(isNew: wanted);
      if (at < 0 && wanted == false && picked.length >= minTracks) break;
      if (at < 0 && wanted != null) at = best();
      if (at < 0) break;
      final p = left.removeAt(at);
      picked.add(p);
      if (p.isNew) news++;
      artists[p.artist] = (artists[p.artist] ?? 0) + 1;
      if (p.track.albumId case final album?) {
        albums[album] = (albums[album] ?? 0) + 1;
      }
    }
    return picked;
  }

  /// The same tracks, in nearly the same order, never two in a row by one
  /// artist: the next is the first by another, unless one artist has so many
  /// left that waiting would leave them together at the end.
  static List<_Scored> _apart(List<_Scored> picked) {
    final left = [...picked];
    final count = <String, int>{};
    for (final p in left) {
      count[p.artist] = (count[p.artist] ?? 0) + 1;
    }
    final out = <_Scored>[];
    while (left.isNotEmpty) {
      final last = out.lastOrNull?.artist;
      var at = left.indexWhere(
        (p) => p.artist != last && count[p.artist]! * 2 > left.length,
      );
      if (at < 0) at = left.indexWhere((p) => p.artist != last);
      final next = left.removeAt(math.max(0, at));
      count[next.artist] = count[next.artist]! - 1;
      out.add(next);
    }
    return out;
  }

  static List<String> _topArtistNames(List<MediaEntity> tracks) {
    final counts = <String, int>{};
    for (final t in tracks) {
      if (t.artist case final name? when name.isNotEmpty) {
        counts[name] = (counts[name] ?? 0) + 1;
      }
    }
    final names = counts.keys.toList();
    final order = {for (final (i, n) in names.indexed) n: i};
    names.sort((a, b) {
      final c = counts[b]!.compareTo(counts[a]!);
      return c != 0 ? c : order[a]!.compareTo(order[b]!);
    });
    return names.take(4).toList();
  }
}

class _Scored {
  final MediaEntity track;
  final double score;
  final bool isNew;
  final bool isUsed;

  /// Its artist by id, else by name; a track without either stands alone.
  final String artist;

  _Scored(this.track, this.score, {required this.isNew, required this.isUsed})
    : artist = track.artistId ?? track.artist?.toLowerCase() ?? track.id;
}
