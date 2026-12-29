// The whole engine against made-up listeners (listener_simulation.dart): what
// it proposes, set beside what they go on to play and what they truly like.
// The bounds are a floor to catch a change that breaks the mixes, well under
// what the engine reaches today. `FOR_YOU_TABLE=1` prints the figures.

import 'dart:io';

import 'package:flumael/infrastructure/for_you/candidate_harvester.dart';
import 'package:flumael/infrastructure/for_you/feed_builder.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter_test/flutter_test.dart';

import 'listener_simulation.dart';

final _library = SimLibrary();

Future<(List<ForYouMixResult>, SimServer)> _feed(
  SimListener listener, {
  DateTime? now,
  bool ownLog = true,
}) async {
  final server = listener.server();
  final at = now ?? simulationEnd;
  final mixes = await buildMixes(
    harvester: CandidateHarvester(server),
    events: ownLog ? [...listener.events] : const [],
    serverId: 'server',
    day: ForYouFeed.dayOf(at),
    now: at,
  );
  return (mixes, server);
}

Map<String, List<MediaEntity>> _tracks(List<ForYouMixResult> mixes) => {
  for (final m in mixes) m.id: m.tracks,
};

/// Two listeners of every habit with [plays] behind them, then three weeks
/// more: the means over them.
Future<Map<String, double>> _measure(
  int plays,
  int days, {
  bool ownLog = true,
}) async {
  final sums = <String, double>{};
  var runs = 0;
  for (final habit in Habit.all) {
    for (final seed in [100, 101]) {
      final who = SimListener(_library, habit, seed: seed)
        ..listen(until: simulationEnd, days: days, perDay: plays / days);
      final before = who.events.length;
      final heard = who.serverPlays.keys.toSet();
      final (mixes, server) = await _feed(who, ownLog: ownLog);
      final tomorrow = simulationEnd.add(const Duration(days: 1));
      who.listen(until: tomorrow, days: 1, perDay: plays / days);
      final (next, _) = await _feed(who, now: tomorrow, ownLog: ownLog);
      who.listen(
        until: tomorrow.add(const Duration(days: 21)),
        days: 21,
        perDay: 12,
      );
      final score = FeedScore(
        _tracks(mixes).values.toList(),
        who,
        heardBefore: heard,
        playedAfter: {
          for (final e in who.events.skip(before))
            if (!e.skipped) e.trackId,
        },
      );
      runs++;
      for (final (name, value) in [
        ('mixes', score.mixes.toDouble()),
        ('hits', score.hits),
        ('liking', score.liking),
        ('likingOfNew', score.likingOfNew),
        ('artists', score.artistsPerMix),
        ('topArtist', score.topArtistShare),
        ('overlap', score.overlap),
        ('neverHeard', score.neverHeard),
        ('change', feedChange(_tracks(mixes), _tracks(next))),
        ('requests', server.requests.toDouble()),
      ]) {
        sums[name] = (sums[name] ?? 0) + value;
      }
    }
  }
  final means = sums.map((k, v) => MapEntry(k, v / runs));
  if (Platform.environment['FOR_YOU_TABLE'] != null) {
    // ignore: avoid_print -- the figures asked for on the command line.
    print(
      '$plays plays${ownLog ? '' : ', on the server alone'}: '
      '${[for (final e in means.entries) '${e.key} ${e.value.toStringAsFixed(2)}'].join(', ')}',
    );
  }
  return means;
}

void main() {
  test('nobody known: a few honest mixes, for few requests', () async {
    final m = await _measure(0, 1);
    expect(m['mixes'], inInclusiveRange(1, 3));
    expect(m['requests'], lessThan(10));
  });

  test('a few dozen plays are enough to do better than nothing', () async {
    final none = await _measure(0, 1);
    final some = await _measure(40, 8);
    expect(some['mixes'], greaterThan(3));
    expect(some['liking'], greaterThan(none['liking']! * 1.4));
  });

  for (final (plays, days) in [(200, 40), (5000, 400)]) {
    test('$plays plays: good, varied, apart, new tomorrow', () async {
      final m = await _measure(plays, days);
      expect(m['mixes'], greaterThan(4.5));
      expect(m['hits'], greaterThan(0.12));
      expect(m['liking'], greaterThan(0.38));
      expect(m['artists'], greaterThan(7));
      expect(m['topArtist'], lessThan(0.3));
      expect(m['overlap'], lessThan(0.05));
      expect(m['neverHeard'], inInclusiveRange(0.2, 0.9));
      expect(m['change'], inInclusiveRange(0.4, 0.8));
      expect(m['requests'], lessThan(28));
    });
  }

  test('years on the server and none here: known from the first day', () async {
    final m = await _measure(5000, 400, ownLog: false);
    expect(m['mixes'], greaterThan(3.5));
    expect(m['liking'], greaterThan(0.38));
  });

  test('who tries more is given more to try', () async {
    Future<double> newInDaily(Habit habit) async {
      final who = SimListener(_library, habit)
        ..listen(until: simulationEnd, days: 200, perDay: 8);
      final heard = {for (final e in who.events) e.trackId};
      final (mixes, _) = await _feed(who);
      final daily = [
        for (final m in mixes)
          if (m.kind == MixKind.dailyMix) ...m.tracks,
      ];
      return daily.where((t) => !heard.contains(t.id)).length / daily.length;
    }

    final faithful = await newInDaily(Habit.all[0]);
    final explorer = await newInDaily(Habit.all[1]);
    expect(explorer, greaterThan(faithful * 1.5));
  });

  test('the same day gives the same mixes', () async {
    final who = SimListener(_library, Habit.all[2])
      ..listen(until: simulationEnd, days: 40, perDay: 5);
    final (first, _) = await _feed(who);
    final (second, _) = await _feed(who);
    expect(
      [for (final m in second) m.toJson()],
      [for (final m in first) m.toJson()],
    );
  });

  test('a tiny library has few mixes or none, never the same twice', () async {
    for (final artists in [1, 3, 6]) {
      final who = SimListener(
        SimLibrary(artists: artists, maxAlbums: 1),
        Habit.all[4],
      )..listen(until: simulationEnd, days: 40, perDay: 5);
      final (mixes, _) = await _feed(who);
      expect(mixes.length, artists < 4 ? 0 : inInclusiveRange(1, 3));
    }
  });
}
