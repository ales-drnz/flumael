// The figures of the taste questions, over many listeners: a table, not a
// test. Skipped unless `TASTE_TABLE` says how many seeds to take.

import 'dart:io';
import 'dart:math';

import 'package:flumael/infrastructure/for_you/candidate_harvester.dart';
import 'package:flumael/infrastructure/for_you/feed_builder.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter_test/flutter_test.dart';

import 'listener_simulation.dart';
import 'taste_simulation.dart';

final _seeds = int.tryParse(Platform.environment['TASTE_TABLE'] ?? '') ?? 0;
final _only = Platform.environment['TASTE_ONLY'];

typedef Row = Map<String, double>;

/// What a feed made from [answers] is worth to [who].
Future<Row> score(
  SimListener who,
  SimServer server,
  TasteAnswers answers,
  int seed, {
  List<List<MediaEntity>>? feed,
  bool events = false,
}) async {
  final asked = server.requests;
  final mixes =
      feed ??
      [
        for (final m in await buildMixes(
          harvester: CandidateHarvester(server),
          events: events ? [...who.events] : const [],
          serverId: 'server',
          day: ForYouFeed.dayOf(simulationEnd) + seed,
          now: simulationEnd,
          answers: answers,
        ))
          m.tracks,
      ];
  final all = [for (final m in mixes) ...m];
  final artists = {for (final t in all) t.artistId};
  final picked = {
    for (final a in answers.artists) a.id,
    for (final a in answers.albums) a.artistId,
  };
  double mean(Iterable<double> of) =>
      of.isEmpty ? 0 : of.reduce((a, b) => a + b) / of.length;
  return {
    'mixes': mixes.length.toDouble(),
    'none': mixes.isEmpty ? 1 : 0,
    'liking': mean(all.map((t) => who.liking(t.id))),
    'beyondLiking': mean(
      all
          .where((t) => !picked.contains(t.artistId))
          .map((t) => who.liking(t.id)),
    ),
    'artists/mix': mean(
      mixes.map((m) => {for (final t in m) t.artistId}.length.toDouble()),
    ),
    'artists': artists.length.toDouble(),
    'beyond': all.isEmpty
        ? 0
        : all.where((t) => !picked.contains(t.artistId)).length / all.length,
    'requests': (server.requests - asked).toDouble(),
  };
}

String _table(String title, Map<String, List<Row>> rows) {
  final out = StringBuffer('\n## $title\n');
  final keys = rows.values.first.first.keys.toList();
  out.writeln('| | ${keys.join(' | ')} | sd of liking |');
  out.writeln('|---|${keys.map((_) => '---|').join()}---|');
  for (final e in rows.entries) {
    double mean(String k) =>
        e.value.fold(0.0, (s, r) => s + (r[k] ?? 0)) / e.value.length;
    final m = keys.contains('liking') ? mean('liking') : 0.0;
    final sd = sqrt(
      e.value.fold(0.0, (s, r) => s + pow((r['liking'] ?? 0) - m, 2)) /
          max(1, e.value.length - 1),
    );
    out.writeln(
      '| ${e.key} | ${keys.map((k) => mean(k).toStringAsFixed(3)).join(' | ')} | ${sd.toStringAsFixed(3)} |',
    );
  }
  return out.toString();
}

/// The mean gain of [b] over [a], listener by listener, and its error.
String _gain(
  Map<String, List<Row>> rows,
  String a,
  String b, [
  String k = 'liking',
]) {
  final d = [for (final (i, r) in rows[b]!.indexed) r[k]! - rows[a]![i][k]!];
  final m = d.reduce((x, y) => x + y) / d.length;
  final sd = sqrt(d.fold(0.0, (s, x) => s + pow(x - m, 2)) / (d.length - 1));
  final better = d.where((x) => x > 0).length;
  return '$b over $a ($k): ${m.toStringAsFixed(3)} ± ${(1.96 * sd / sqrt(d.length)).toStringAsFixed(3)}, better for $better of ${d.length}';
}

void _bench(String name, Future<String> Function() run) => test(
  name,
  () async {
    // ignore: avoid_print -- the figures asked for on the command line.
    print(await run());
  },
  skip: _seeds == 0 || (_only != null && !name.contains(_only!)),
  timeout: const Timeout(Duration(minutes: 9)),
);

Future<void> _each(
  SimLibrary library,
  Future<void> Function(SimListener who, int seed) run, {
  int plays = 0,
}) async {
  for (var seed = 0; seed < _seeds; seed++) {
    for (final (i, habit) in Habit.all.indexed) {
      final who = SimListener(library, habit, seed: 1000 + seed * 10 + i);
      if (plays > 0) {
        who.listen(until: simulationEnd, days: max(1, plays ~/ 5), perDay: 5);
      }
      await run(who, seed * 10 + i);
    }
  }
}

final _worlds = {
  'scenes, the famous have more': SimLibrary.untidy(),
  'no scenes: an artist says nothing of another': SimLibrary.untidy(
    sceneWeight: 0,
  ),
  'scenes, albums say nothing of fame': SimLibrary.untidy(famousHaveMore: 0),
};

const _steps = {
  'nothing': Asked(),
  'genres': Asked(genres: true),
  'genres+artists': Asked(genres: true, artists: 6),
  'all three': Asked(genres: true, artists: 6, albums: 4),
};

void main() {
  _bench('steps', () async {
    final out = StringBuffer();
    for (final world in _worlds.entries) {
      final rows = <String, List<Row>>{};
      final asking = <String, List<int>>{};
      await _each(world.value, (who, seed) async {
        for (final step in _steps.entries) {
          final server = who.server();
          final a = await answer(who, server, asked: step.value, seed: seed);
          final row = await score(who, server, a.answers, seed);
          (rows[step.key] ??= []).add({
            ...row,
            'g': a.answers.genres.length.toDouble(),
            'ar': a.answers.artists.length.toDouble(),
            'al': a.answers.albums.length.toDouble(),
          });
          for (final (i, n) in a.requests.indexed) {
            (asking['${step.key} $i'] ??= []).add(n);
          }
          if (step.key == 'genres') {
            // Any songs of the genres picked, as many.
            final random = Random(seed);
            final from = [
              for (final t in world.value.tracks)
                if (t.entity.genres.any((g) => a.answers.hasGenre(genreKey(g))))
                  t.entity,
            ]..shuffle(random);
            (rows['any songs of the genres'] ??= []).add({
              ...await score(
                who,
                server,
                a.answers,
                seed,
                feed: [
                  for (var i = 0; i < 4 && from.length > i * 30; i++)
                    from.skip(i * 30).take(30).toList(),
                ],
              ),
              'g': a.answers.genres.length.toDouble(),
              'ar': 0,
              'al': 0,
            });
          }
          if (step.key == 'genres+artists') {
            final by = {for (final x in a.answers.artists) x.id};
            final from = [
              for (final t in world.value.tracks)
                if (by.contains(t.entity.artistId)) t.entity,
            ]..shuffle(Random(seed));
            (rows['any songs of the artists'] ??= []).add({
              ...await score(
                who,
                server,
                a.answers,
                seed,
                feed: [
                  for (var i = 0; i < 4 && from.length > i * 30; i++)
                    from.skip(i * 30).take(30).toList(),
                ],
              ),
              'g': 0,
              'ar': a.answers.artists.length.toDouble(),
              'al': 0,
            });
          }
          if (step.key == 'all three') {
            final random = Random(seed);
            final any = [...world.value.tracks]..shuffle(random);
            (rows['any songs at all'] ??= []).add({
              ...await score(
                who,
                server,
                a.answers,
                seed,
                feed: [
                  for (var i = 0; i < 4; i++)
                    [for (final t in any.skip(i * 30).take(30)) t.entity],
                ],
              ),
              'g': 0,
              'ar': 0,
              'al': 0,
            });
          }
        }
      });
      out
        ..writeln(_table(world.key, rows))
        ..writeln(_gain(rows, 'nothing', 'genres'))
        ..writeln(_gain(rows, 'any songs of the genres', 'genres'))
        ..writeln(_gain(rows, 'genres', 'genres+artists'))
        ..writeln(_gain(rows, 'genres', 'genres+artists', 'beyondLiking'))
        ..writeln(_gain(rows, 'genres+artists', 'all three'))
        ..writeln(_gain(rows, 'genres+artists', 'all three', 'beyondLiking'))
        ..writeln(
          'requests: ${{for (final e in asking.entries) e.key: '${(e.value.reduce((a, b) => a + b) / e.value.length).toStringAsFixed(1)} (max ${e.value.reduce(max)})'}}',
        );
    }
    return '$out';
  });

  _bench('how many', () async {
    final out = StringBuffer();
    final library = _worlds.values.first;
    for (final (title, asked) in [
      (
        'artists picked, after the genres',
        {
          for (final n in [0, 1, 2, 3, 4, 5, 6, 8, 10, 14, 20])
            '$n': Asked(genres: true, artists: n),
        },
      ),
      (
        'albums picked, after genres and 5 artists',
        {
          for (final n in [0, 1, 2, 3, 5, 8, 12])
            '$n': Asked(genres: true, artists: 5, albums: n),
        },
      ),
      (
        'artists picked, genres passed',
        {
          for (final n in [0, 1, 3, 5, 8]) '$n': Asked(artists: n),
        },
      ),
    ]) {
      final rows = <String, List<Row>>{};
      await _each(library, (who, seed) async {
        for (final e in asked.entries) {
          final server = who.server();
          final a = await answer(who, server, asked: e.value, seed: seed);
          (rows[e.key] ??= []).add({
            ...await score(who, server, a.answers, seed),
            'got': (a.answers.artists.length + a.answers.albums.length)
                .toDouble(),
            'shown': (a.artistsShown.length + a.albumsShown.length).toDouble(),
          });
        }
      });
      out.writeln(_table(title, rows));
      final keys = asked.keys.toList();
      for (var i = 1; i < keys.length; i++) {
        out.writeln(_gain(rows, keys[i - 1], keys[i]));
      }
    }
    return '$out';
  });

  _bench('walls', () async {
    final out = StringBuffer();
    for (final world in _worlds.entries) {
      final rows = <String, List<Row>>{};
      await _each(world.value, (who, seed) async {
        for (final (name, adaptive, atRandom) in [
          ('any artist of the genres', true, true),
          ('ordered, not following the picks', false, false),
          ('ordered and following', true, false),
        ]) {
          final server = who.server();
          final a = await answer(
            who,
            server,
            asked: const Asked(genres: true, artists: 5),
            seed: seed,
            adaptive: adaptive,
            atRandom: atRandom,
          );
          (rows[name] ??= []).add({
            ...await score(who, server, a.answers, seed),
            'got': a.answers.artists.length.toDouble(),
            'looked at': a.artistsLooked.toDouble(),
            'in first wall': a.inFirstWall.toDouble(),
          });
        }
      });
      out
        ..writeln(_table(world.key, rows))
        ..writeln(_gain(rows, rows.keys.first, rows.keys.last))
        ..writeln(_gain(rows, rows.keys.first, rows.keys.last, 'looked at'))
        ..writeln(_gain(rows, rows.keys.elementAt(1), rows.keys.last))
        ..writeln(
          _gain(rows, rows.keys.elementAt(1), rows.keys.last, 'looked at'),
        );
    }
    return '$out';
  });

  _bench('cases', () async {
    final out = StringBuffer();
    final big = _worlds.values.first;
    for (final (name, library, plays, bare) in [
      ('a share: tags on the songs alone', big, 0, true),
      ('no genres at all', SimLibrary.untidy(tagged: false), 0, false),
      ('thirty albums', SimLibrary.untidy(artists: 7), 0, false),
      ('years of plays on the server', big, 3000, false),
    ]) {
      final rows = <String, List<Row>>{};
      final requests = <int>[];
      var known = 0;
      await _each(library, plays: plays, (who, seed) async {
        for (final step in {
          ..._steps,
          'genres passed': const Asked(artists: 6, albums: 4),
          'artists passed': const Asked(genres: true, albums: 4),
        }.entries) {
          final server = who.server(bareAlbums: bare);
          final a = await answer(who, server, asked: step.value, seed: seed);
          if (step.key == 'all three') {
            requests.add(a.requests.fold(0, (s, n) => s + n));
            if (await a.survey.knowsAlready) known++;
          }
          (rows[step.key] ??= []).add({
            ...await score(who, server, a.answers, seed),
            'g': a.answers.genres.length.toDouble(),
            'ar': a.answers.artists.length.toDouble(),
            'al': a.answers.albums.length.toDouble(),
          });
        }
      });
      out
        ..writeln(_table('$name (${library.albums.length} albums)', rows))
        ..writeln(_gain(rows, 'nothing', 'all three'))
        ..writeln(
          'requests asking: max ${requests.reduce(max)}, already known: $known of ${requests.length}',
        );
    }
    return '$out';
  });

  _bench('sizes', () async {
    final out = StringBuffer();
    for (final artists in [7, 15, 30, 60, 120, 300]) {
      final library = SimLibrary.untidy(artists: artists);
      final rows = <String, List<Row>>{};
      await _each(library, (who, seed) async {
        for (final step in _steps.entries) {
          final server = who.server();
          final a = await answer(who, server, asked: step.value, seed: seed);
          (rows[step.key] ??= []).add({
            ...await score(who, server, a.answers, seed),
            'ar': a.answers.artists.length.toDouble(),
          });
        }
      });
      out
        ..writeln(
          _table('$artists artists, ${library.albums.length} albums', rows),
        )
        ..writeln(_gain(rows, 'nothing', 'genres'))
        ..writeln(_gain(rows, 'nothing', 'all three'));
    }
    return '$out';
  });

  _bench('later', () async {
    final out = StringBuffer();
    final library = _worlds.values.first;
    for (final plays in [15, 30, 60, 200, 600]) {
      final rows = <String, List<Row>>{};
      await _each(library, plays: plays, (who, seed) async {
        final heard = who.events.map((e) => e.trackId).toSet();
        final server = who.server();
        final a = await answer(
          who,
          who.server(counts: false),
          asked: _steps['all three']!,
          seed: seed,
        );
        final fresh = who.events.length;
        final feeds = {
          for (final (name, given) in [
            ('without answers', TasteAnswers.none),
            ('with answers', a.answers),
          ])
            name: await buildMixes(
              harvester: CandidateHarvester(server),
              events: [...who.events],
              serverId: 'server',
              day: ForYouFeed.dayOf(simulationEnd),
              now: simulationEnd,
              answers: given,
            ),
        };
        who.listen(
          until: simulationEnd.add(const Duration(days: 21)),
          days: 21,
          perDay: 12,
        );
        final after = {
          for (final e in who.events.skip(fresh))
            if (!e.skipped) e.trackId,
        };
        for (final f in feeds.entries) {
          final s = FeedScore(
            [for (final m in f.value) m.tracks],
            who,
            heardBefore: heard,
            playedAfter: after,
          );
          (rows[f.key] ??= []).add({
            'mixes': s.mixes.toDouble(),
            'liking': s.liking,
            'hits': s.hits,
            'likingOfNew': s.likingOfNew,
            'artists/mix': s.artistsPerMix,
            'neverHeard': s.neverHeard,
          });
        }
      });
      out
        ..writeln(_table('after $plays listens', rows))
        ..writeln(_gain(rows, 'without answers', 'with answers'))
        ..writeln(_gain(rows, 'without answers', 'with answers', 'hits'));
    }
    return '$out';
  });
}
