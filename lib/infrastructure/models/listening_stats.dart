import 'package:flutter/foundation.dart';

/// A stretch of the listening log, up to now, that its statistics are given
/// for. The longest is well inside what the log keeps
/// (`PlayEventStore.retention`, eighteen months).
enum ListeningPeriod {
  week(7),
  month(30),
  year(null);

  /// How many days it is, today included; null for the twelve months.
  final int? days;

  const ListeningPeriod(this.days);

  /// The first instant of each bar of its chart, oldest first: a day each,
  /// or a month each for [year]. The first is where the period starts.
  /// Local midnights, so a day the clocks change on is still one day.
  List<DateTime> bars(DateTime now) => switch (days) {
    final n? => [
      for (var i = n - 1; i >= 0; i--)
        DateTime(now.year, now.month, now.day - i),
    ],
    null => [for (var i = 11; i >= 0; i--) DateTime(now.year, now.month - i)],
  };
}

/// One of the most listened: an artist, an album or a track, by id.
@immutable
class ListenedItem {
  final String id;
  final int plays;
  final Duration time;

  const ListenedItem({
    required this.id,
    required this.plays,
    required this.time,
  });

  @override
  String toString() => 'ListenedItem($id, $plays, $time)';
}

/// What the listening log says about a [ListeningPeriod]. Ids only, as the
/// log has them: names and covers are the server's.
@immutable
class ListeningStats {
  final ListeningPeriod period;

  /// Whether the log holds a listen at all, in any period.
  final bool everListened;

  final Duration time;
  final int plays;
  final int artists;
  final int tracks;

  /// The time of the same stretch just before, or null when the log does
  /// not reach back to its start: half a week would look like a lazy one.
  final Duration? before;

  /// The chart: when each bar starts and how long was listened to in it.
  final List<({DateTime start, Duration time})> bars;

  final List<ListenedItem> topArtists;
  final List<ListenedItem> topAlbums;
  final List<ListenedItem> topTracks;

  /// Genre names, the most listened first.
  final List<String> genres;

  const ListeningStats({
    required this.period,
    this.everListened = false,
    this.time = Duration.zero,
    this.plays = 0,
    this.artists = 0,
    this.tracks = 0,
    this.before,
    this.bars = const [],
    this.topArtists = const [],
    this.topAlbums = const [],
    this.topTracks = const [],
    this.genres = const [],
  });

  /// The bar with the most in it, the latest of two alike; null when there
  /// is nothing in any.
  int? get highest {
    int? at;
    for (final (i, b) in bars.indexed) {
      if (b.time > Duration.zero && (at == null || b.time >= bars[at].time)) {
        at = i;
      }
    }
    return at;
  }
}
