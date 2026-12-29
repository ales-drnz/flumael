import 'package:flumael/infrastructure/for_you/mix_builder.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// One finished card, in the shape the UI and the on-disk snapshot both use.
///
/// Separate from [BuiltMix], whose [MixSpec] holds a closure and cannot be
/// saved. A round trip to JSON keeps exactly what the card shows.
@immutable
class ForYouMixResult {
  final String id;
  final MixKind kind;
  final String title;

  /// The artists it has most of, four at most: more than the card names.
  final List<String> artists;

  /// One line of "why am I seeing this", shown on the detail screen.
  final String? reason;

  final List<MediaEntity> tracks;

  /// Distinct album ids for the 2×2 composite cover.
  final List<String> coverAlbumIds;

  const ForYouMixResult({
    required this.id,
    required this.kind,
    required this.title,
    required this.artists,
    required this.tracks,
    required this.coverAlbumIds,
    this.reason,
  });

  factory ForYouMixResult.fromBuilt(BuiltMix built) => ForYouMixResult(
    id: built.spec.id,
    kind: built.spec.kind,
    title: built.spec.title,
    artists: built.topArtistNames,
    reason: built.spec.reason,
    tracks: built.tracks,
    coverAlbumIds: built.coverAlbumIds,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'artists': artists,
    'reason': reason,
    'coverAlbumIds': coverAlbumIds,
    'tracks': [for (final track in tracks) track.toJson()],
  };

  /// Tolerant on purpose: a hand-edited or partially-written snapshot must
  /// degrade to "regenerate the feed", never to a crash on the Home screen.
  static ForYouMixResult? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = raw['id'];
    final title = raw['title'];
    final tracksJson = raw['tracks'];
    if (id is! String || title is! String || tracksJson is! List) return null;

    final tracks = <MediaEntity>[];
    for (final entry in tracksJson) {
      if (entry is! Map<String, dynamic>) continue;
      try {
        tracks.add(MediaEntity.fromJson(entry));
      } catch (_) {
        // One malformed track is not worth discarding the card over.
      }
    }
    if (tracks.isEmpty) return null;

    return ForYouMixResult(
      id: id,
      // A kind an older version had and this one does not.
      kind: MixKind.values.asNameMap()[raw['kind']] ?? MixKind.dailyMix,
      title: title,
      artists: [
        for (final name in (raw['artists'] as List? ?? const []))
          if (name is String) name,
      ],
      reason: raw['reason'] as String?,
      tracks: tracks,
      coverAlbumIds: [
        for (final id in (raw['coverAlbumIds'] as List? ?? const []))
          if (id is String) id,
      ],
    );
  }
}

/// The whole feed: an ordered list of mixes plus the stamp that says
/// which state of the world produced it.
@immutable
class ForYouFeed {
  final List<ForYouMixResult> mixes;

  /// Server this was built for. A snapshot is only ever served back to the
  /// server that produced it: a mix's id says nothing about the server.
  final String serverId;

  /// The day it was built for ([dayOf]). Zero never matches a day: a feed
  /// made while the server mostly failed, to build again at the next occasion.
  final int day;

  /// How many listens the log had. A new listener's first weeks change what
  /// is known about them within the day.
  final int listens;

  /// What the listener had said they like (`TasteAnswers.signature`).
  final String answers;

  const ForYouFeed({
    required this.mixes,
    required this.serverId,
    required this.day,
    required this.listens,
    this.answers = '',
  });

  /// The hour a new day of music starts: whoever is up past midnight keeps
  /// the mixes they are listening to.
  static const int _dayStartsAt = 4;

  /// The number of the day [now] falls in, by the device's own clock.
  static int dayOf(DateTime now) {
    final d = DateTime(now.year, now.month, now.day, now.hour - _dayStartsAt);
    return DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }

  static const ForYouFeed empty = ForYouFeed(
    mixes: [],
    serverId: '',
    day: 0,
    listens: 0,
  );

  /// Whether it still stands: the same server, day and answers, and not twice
  /// the listens it was built from. Doubling means often in the first days and
  /// never within a day later on.
  bool isFreshFor({
    required String serverId,
    required int day,
    required int listens,
    String answers = '',
  }) =>
      this.serverId == serverId &&
      this.day == day &&
      this.answers == answers &&
      (listens < TasteProfile.coldStartThreshold || listens < 2 * this.listens);

  ForYouMixResult? mixById(String id) {
    for (final mix in mixes) {
      if (mix.id == id) return mix;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'version': _schemaVersion,
    'serverId': serverId,
    'day': day,
    'listens': listens,
    'answers': answers,
    'mixes': [for (final mix in mixes) mix.toJson()],
  };

  /// Bumped whenever the persisted shape changes. An older snapshot is
  /// discarded rather than migrated — it is a cache, and regenerating it
  /// costs one background pass.
  static const int _schemaVersion = 1;

  static ForYouFeed? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    if (raw['version'] != _schemaVersion) return null;
    final serverId = raw['serverId'];
    if (serverId is! String || serverId.isEmpty) return null;

    final mixes = <ForYouMixResult>[
      for (final entry in (raw['mixes'] as List? ?? const []))
        ?ForYouMixResult.fromJson(entry),
    ];
    if (mixes.isEmpty) return null;

    return ForYouFeed(
      mixes: mixes,
      serverId: serverId,
      // Absent in a feed of 0.1.0, which so counts as out of date.
      day: raw['day'] as int? ?? 0,
      listens: raw['listens'] as int? ?? 0,
      answers: raw['answers'] as String? ?? '',
    );
  }
}
