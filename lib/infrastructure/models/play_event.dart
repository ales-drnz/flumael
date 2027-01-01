import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// One recorded listen, in the shape the recommendation engine consumes.
///
/// Deliberately **not** a Drift row and **not** a `MediaEntity`: the taste
/// profile and the mix builder are pure Dart so they can be unit-tested
/// without a database or a Flutter binding, and this is the boundary type
/// that keeps them that way. `PlayEventStore` maps Drift rows onto it;
/// nothing downstream of that knows SQLite exists.
///
/// Every field is denormalised on purpose — see the `PlayEvents` table
/// docstring. A Plex or Jellyfin play has no local track row to join.
@immutable
class PlayEvent {
  final String trackId;

  /// Null for what the listener is not to be shown again.
  final String? title;
  final String? albumId;
  final String? artistId;
  final String? artistName;
  final List<String> genres;
  final int? productionYear;
  final DateTime startedAt;

  /// Milliseconds actually heard.
  final int playedMs;

  /// Track length, when the player knew it. Null makes [playedRatio]
  /// unknowable, so [heard] falls back to the recorded flags.
  final int? durationMs;

  final bool completed;
  final bool skipped;

  const PlayEvent({
    required this.trackId,
    required this.startedAt,
    this.title,
    this.albumId,
    this.artistId,
    this.artistName,
    this.genres = const [],
    this.productionYear,
    this.playedMs = 0,
    this.durationMs,
    this.completed = false,
    this.skipped = false,
  });

  /// Fraction of the track heard, clamped to [0, 1]. Returns null when the
  /// duration was unknown.
  double? get playedRatio {
    final total = durationMs;
    if (total == null || total <= 0) return null;
    return (playedMs / total).clamp(0.0, 1.0);
  }

  /// How much of the track counts as heard: all of it when it was played
  /// through, nothing when it was skipped, else the part heard.
  double get heard {
    if (completed) return 1;
    if (skipped) return 0;
    return playedRatio ?? 0;
  }

  /// What the log knows of the song, to show it before the server says more.
  MediaEntity get song => MediaEntity(
    id: trackId,
    name: title ?? '',
    type: MediaItemType.song,
    artist: artistName,
    artistId: artistId,
    albumId: albumId,
    productionYear: productionYear,
    durationTicks: switch (durationMs) {
      final ms? => ms * 10000,
      null => null,
    },
  );

  @override
  String toString() =>
      'PlayEvent($trackId, $artistName, ${startedAt.toIso8601String()}, '
      'heard=${heard.toStringAsFixed(2)})';
}
