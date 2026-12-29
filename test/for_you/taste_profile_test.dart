// What the engine believes about a listener, from their log alone: how much
// and how well something is heard, who goes with whom, how much new music
// they take to.

import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 8, 24, 12);

PlayEvent _play(
  String artist, {
  String? track,
  Duration ago = Duration.zero,
  List<String> genres = const ['Rock'],
  bool skipped = false,
}) => PlayEvent(
  trackId: track ?? '$artist-track',
  artistId: artist,
  artistName: artist.toUpperCase(),
  genres: genres,
  startedAt: _now.subtract(ago),
  completed: !skipped,
  skipped: skipped,
);

MediaEntity _track(
  String id,
  String artist, {
  List<String> genres = const [],
  int? playCount,
  DateTime? lastPlayedAt,
}) => MediaEntity(
  id: id,
  name: id,
  type: MediaItemType.song,
  artistId: artist,
  artist: artist,
  genres: genres,
  playCount: playCount,
  lastPlayedAt: lastPlayedAt,
);

TasteProfile _of(List<PlayEvent> events) =>
    TasteProfile.fromEvents(events, now: _now);

void main() {
  test('a listen counts for half after a half-life', () {
    final old = _of([_play('a', ago: TasteProfile.nowHalfLife)]);
    expect(old.artists['a']!.now, closeTo(0.5, 1e-9));
    expect(old.artists['a']!.ever, greaterThan(0.95));
  });

  test('says what the artists are called, heard or picked', () {
    final p = TasteProfile.fromEvents(
      [_play('a')],
      answers: const TasteAnswers(
        artists: [
          MediaEntity(id: 'a', name: 'Other', type: MediaItemType.artist),
          MediaEntity(id: 'b', name: 'Picked', type: MediaItemType.artist),
        ],
      ),
      now: _now,
    );
    expect(p.artistNames, {'a': 'A', 'b': 'Picked'});
  });

  test('answers given again count afresh, whatever was heard before', () {
    final log = [
      for (var i = 0; i < 300; i++)
        _play(
          'old',
          track: 'o$i',
          ago: Duration(days: 10 + i ~/ 10),
        ),
    ];
    const picked = TasteAnswers(
      artists: [
        MediaEntity(id: 'new', name: 'New', type: MediaItemType.artist),
      ],
    );
    double newNow(TasteAnswers answers, [List<PlayEvent> more = const []]) =>
        TasteProfile.fromEvents(
          [...log, ...more],
          answers: answers,
          now: _now,
        ).artists['new']!.now;
    final again = picked.again(_now.subtract(const Duration(days: 1)));
    // The first answers have given way to all that was heard since.
    expect(newNow(picked), lessThan(0.5));
    expect(newNow(again), 4);
    // So do these, from there on.
    final since = [for (var i = 0; i < 30; i++) _play('old', track: 'n$i')];
    expect(newNow(again, since), closeTo(2, 1e-9));
    // And they are other answers for the feed, also when they say the same.
    expect(again.signature, isNot(picked.signature));
    final read = TasteAnswers.fromJson(again.toJson());
    expect(read.signature, again.signature);
  });

  test('a listen dated in the future counts as now', () {
    final odd = _of([_play('a', ago: const Duration(days: -30))]);
    expect(odd.artists['a']!.now, 1);
  });

  group('how well it goes', () {
    final log = [
      for (var i = 0; i < 20; i++) _play('good', track: 'g$i'),
      for (var i = 0; i < 6; i++) _play('bad', track: 'b$i', skipped: true),
      _play('once', skipped: true),
    ];

    test('skips weigh with their number, one alone says little', () {
      final p = _of(log);
      final good = p.quality(_track('x', 'good'));
      final once = p.quality(_track('x', 'once'));
      final bad = p.quality(_track('x', 'bad'));
      final unknown = p.quality(_track('x', 'nobody'));
      expect(good, greaterThan(unknown));
      expect(unknown, greaterThan(once));
      expect(once, greaterThan(bad * 1.5));
    });

    test('a track skipped by an artist who is liked falls below the rest', () {
      final p = _of([
        ...log,
        for (var i = 0; i < 4; i++) _play('good', track: 'no', skipped: true),
      ]);
      expect(
        p.appeal(_track('no', 'good')),
        lessThan(p.appeal(_track('never', 'good'))),
      );
    });

    test('an artist who is skipped is no favourite', () {
      expect(_of(log).topArtists(), ['good']);
    });
  });

  test('a skipped track is neither heard nor new', () {
    final p = _of([_play('a', track: 't', skipped: true)]);
    expect(p.tracks['t']!.listens, 0);
    expect(p.isHeard(_track('t', 'a')), isTrue);
    expect(p.isHeard(_track('u', 'a')), isFalse);
    // Played elsewhere, before this log.
    expect(p.isHeard(_track('v', 'a', playCount: 1)), isTrue);
  });

  test('what was loved long ago is loved, but not now', () {
    final p = _of([
      for (var i = 0; i < 20; i++)
        _play('then', track: 'a$i', ago: const Duration(days: 200)),
      for (var i = 0; i < 5; i++) _play('now', track: 'b$i'),
    ]);
    expect(p.topArtists().first, 'now');
    expect(p.topArtists(now: false).first, 'then');
  });

  test('a genre is matched whatever its case, by the best of a track', () {
    final p = _of([
      _play('a', genres: ['Shoegaze']),
    ]);
    expect(
      p.appeal(_track('t', 'x', genres: ['polka', 'shoegaze'])),
      p.appeal(_track('t', 'x', genres: ['SHOEGAZE'])),
    );
  });

  group('the share of new music', () {
    /// [n] listens, every [every]th of them to a track never heard. Those are
    /// skipped when [likesNew] is false.
    TasteProfile listener(int n, {required int every, bool likesNew = true}) =>
        _of([
          for (var i = 0; i < n; i++)
            _play(
              'a',
              track: i % every == 0 ? 'new$i' : 'old${i % 10}',
              ago: Duration(hours: n - i),
              skipped: !likesNew && i % every == 0,
            ),
        ]);

    test('starts from the usual one and follows the habit', () {
      expect(TasteProfile.empty.newShare, 0.25);
      expect(listener(400, every: 2).newShare, inInclusiveRange(0.4, 0.55));
      expect(listener(400, every: 50).newShare, lessThan(0.12));
    });

    test('few listens move it little', () {
      expect(listener(12, every: 1).newShare, lessThan(0.4));
    });

    test('new music that is skipped argues against new music', () {
      expect(listener(400, every: 2, likesNew: false).newShare, lessThan(0.15));
    });
  });

  group('groups of artists', () {
    /// Ten days, a session for each of [groups].
    List<PlayEvent> days(List<List<String>> groups, {bool tags = true}) => [
      for (var day = 0; day < 10; day++)
        for (final (g, group) in groups.indexed)
          for (final (i, artist) in group.indexed)
            _play(
              artist,
              track: '$artist$day',
              genres: [if (tags) 'genre $g'],
              ago: Duration(days: day, hours: g * 6, minutes: i * 4),
            ),
    ];
    const rock = ['verdena', 'afterhours', 'marlene', 'baustelle'];
    const jazz = ['davis', 'coltrane', 'evans', 'monk'];

    test('are who is played together, with or without tags', () {
      for (final tags in [true, false]) {
        final p = _of(days([rock, jazz], tags: tags));
        expect(p.clusters.map((c) => c.artistIds.toSet()).toSet(), {
          rock.toSet(),
          jazz.toSet(),
        });
      }
    });

    test('one habit is one group, not none', () {
      final p = _of(days([rock]));
      expect(p.clusters.single.artistIds, unorderedEquals(rock));
      expect(p.clusters.single.genre, genreKey('genre 0'));
      expect(p.clusters.single.topArtistNames, contains('VERDENA'));
    });

    test('two artists are not a group', () {
      expect(_of([_play('a'), _play('b')]).clusters, isEmpty);
    });
  });

  group("the server's history", () {
    final history = [
      for (var i = 0; i < 30; i++)
        _track(
          't$i',
          'a${i % 5}',
          playCount: 9,
          lastPlayedAt: _now.subtract(Duration(days: i)),
        ),
      _track('never', 'z', playCount: 0),
    ];

    test('warms a log that is empty', () {
      final p = TasteProfile.fromEvents(
        const [],
        serverHistory: history,
        now: _now,
      );
      expect(p.isColdStart, isFalse);
      expect(p.topArtists(), hasLength(5));
      expect(p.newShare, 0.25);
    });

    test('says nothing where the log speaks', () {
      final p = TasteProfile.fromEvents(
        [_play('a0', track: 't0', skipped: true)],
        serverHistory: history,
        now: _now,
      );
      expect(p.tracks['t0']!.listens, 0);
    });
  });

  test('no listens is a cold start, an album of them is not', () {
    expect(TasteProfile.empty.isColdStart, isTrue);
    TasteProfile after(int n) =>
        _of([for (var i = 0; i < n; i++) _play('a', track: '$i')]);
    expect(after(11).isColdStart, isTrue);
    expect(after(12).isColdStart, isFalse);
  });
}
