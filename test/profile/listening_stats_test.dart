// The profile's statistics, read from the listening log: what counts as a
// listen, the edges of a period, the rankings, and one server at a time.

import 'package:flumael/infrastructure/models/listening_stats.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flumael/player/services/play_event_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/memory_database.dart';

const _minute = 60000;

/// A Tuesday, in the afternoon.
final _now = DateTime(2026, 12, 22, 15, 30);

DateTime _day(int ago, [int hour = 10]) =>
    DateTime(_now.year, _now.month, _now.day - ago, hour);

PlayEvent _event(
  String track, {
  DateTime? at,
  String? artist = 'ar1',
  String? name = 'Neon',
  String? album = 'al1',
  List<String> genres = const ['Rock'],
  int played = 3 * _minute,
  int? length = 3 * _minute,
  bool completed = true,
  bool skipped = false,
}) => PlayEvent(
  trackId: track,
  artistId: artist,
  artistName: name,
  albumId: album,
  genres: genres,
  startedAt: at ?? _day(0),
  playedMs: played,
  durationMs: length,
  completed: completed,
  skipped: skipped,
);

void main() {
  late PlayEventStore store;
  String? server;

  setUp(() {
    server = 'a';
    store = PlayEventStore(memoryDatabase(), () => server);
  });

  Future<void> log(List<PlayEvent> events) async {
    for (final e in events) {
      await store.record(e);
    }
  }

  Future<ListeningStats> stats([
    ListeningPeriod period = ListeningPeriod.week,
  ]) => store.stats(period, now: _now);

  test(
    'the listens remembered are of the servers named, and no skip',
    () async {
      await log([
        _event('t1'),
        _event('t1', played: 2000, completed: false, skipped: true),
      ]);
      server = 'b';
      await log([_event('t2'), _event('t3')]);
      server = 'gone';
      await log([_event('t4')]);
      server = null;
      expect(await store.countListens(['a', 'b']), 3);
      expect(await store.countListens(['a']), 1);
      expect(await store.countListens([]), 0);
      expect((await store.total()).plays, 0);
      server = 'b';
      final all = await store.total();
      expect((all.plays, all.tracks, all.artists), (2, 2, 1));
      expect(all.time, greaterThan(Duration.zero));
    },
  );

  test('only the server in use is read, and none is no history', () async {
    await log([_event('t1')]);
    server = 'b';
    await log([
      _event('t2', artist: 'ar2', name: 'Other', album: 'al2'),
      _event('t2', artist: 'ar2', name: 'Other', album: 'al2'),
    ]);
    server = 'a';
    final s = await stats();
    expect((s.plays, s.artists, s.tracks), (1, 1, 1));
    expect(s.topArtists.single.id, 'ar1');
    expect(s.topAlbums.single.id, 'al1');
    expect(s.topTracks.single.id, 't1');
    expect(s.bars.last.time, const Duration(minutes: 3));

    server = 'c';
    expect((await stats()).everListened, isFalse);
    server = null;
    final none = await stats();
    expect(none.everListened, isFalse);
    expect(none.plays, 0);
  });

  test('a listen is 30 seconds, or a track to its end; never a skip', () async {
    await log([
      _event('long', played: 30000, completed: false),
      _event('interlude', played: 12000, length: 12000),
      _event('short', played: 29999, completed: false),
      _event('skip', played: 2 * _minute, completed: false, skipped: true),
      // Where it was left is past the end: the track's length counts.
      _event('past', played: 9 * _minute),
      // No length known.
      _event('unknown', played: _minute, length: null),
    ]);
    final s = await stats();
    expect(s.plays, 4);
    expect(s.time, const Duration(seconds: 30 + 12 + 180 + 60));
    expect(s.topTracks.map((t) => t.id), isNot(contains('skip')));
    expect(s.topTracks.map((t) => t.id), isNot(contains('short')));
  });

  test('skips alone are no history', () async {
    await log([_event('skip', completed: false, skipped: true)]);
    expect((await stats()).everListened, isFalse);
  });

  test('each period starts at a midnight, or with a month', () async {
    await log([
      _event('today'),
      _event('w', at: DateTime(2026, 12, 16)),
      _event('before-w', at: DateTime(2026, 12, 15, 23, 59, 59)),
      _event('m', at: DateTime(2026, 11, 23)),
      _event('before-m', at: DateTime(2026, 11, 22, 23, 59, 59)),
      _event('y', at: DateTime(2026)),
      _event('before-y', at: DateTime(2025, 12, 31, 23, 59, 59)),
      // The device's clock was ahead.
      _event('ahead', at: DateTime(2026, 12, 22, 18)),
    ]);
    final week = await stats();
    expect(week.plays, 2);
    expect(week.bars, hasLength(7));
    expect(week.bars.first, (
      start: DateTime(2026, 12, 16),
      time: const Duration(minutes: 3),
    ));
    expect(week.bars[1].time, Duration.zero);
    expect(week.highest, 6);

    final month = await stats(ListeningPeriod.month);
    expect(month.plays, 4);
    expect(month.bars, hasLength(30));
    expect(month.bars.first.time, const Duration(minutes: 3));

    final year = await stats(ListeningPeriod.year);
    expect(year.plays, 6);
    expect(year.bars, hasLength(12));
    expect(year.bars.first.time, const Duration(minutes: 3));
    expect(year.bars.last.time, const Duration(minutes: 9));

    for (final s in [week, month, year]) {
      expect(s.bars.fold(Duration.zero, (a, b) => a + b.time), s.time);
    }
  });

  test('artists and albums rank by time, tracks by plays', () async {
    await log([
      _event('a', played: 10 * _minute, length: 10 * _minute),
      for (var i = 0; i < 3; i++)
        _event(
          'b',
          artist: 'ar2',
          name: 'Two',
          album: 'al2',
          genres: ['Jazz', 'Rock'],
          played: _minute,
          length: _minute,
        ),
    ]);
    final s = await stats();
    expect(s.topArtists.map((a) => a.id), ['ar1', 'ar2']);
    expect(s.topAlbums.map((a) => a.id), ['al1', 'al2']);
    expect(s.topTracks.map((t) => (t.id, t.plays)), [('b', 3), ('a', 1)]);
    expect(s.topTracks.first.time, const Duration(minutes: 3));
    expect(s.genres, ['Rock', 'Jazz']);
  });

  test("a room's track counts, and is in no ranking", () async {
    await log([
      _event('t1'),
      _event('room:9', artist: null, album: null),
      _event('room:8', artist: null, name: 'Guest', album: null),
    ]);
    final s = await stats();
    expect(s.plays, 3);
    // By name it is the artist already here.
    expect(s.artists, 2);
    expect(s.topTracks.single.id, 't1');
  });

  group('the stretch before', () {
    test('is as long, up to the same time of the day', () async {
      await log([
        _event('t'),
        _event('in', at: _day(13, 0)),
        _event('same-hour', at: DateTime(2026, 12, 15, 15, 30)),
        _event('later', at: DateTime(2026, 12, 15, 15, 31)),
        _event('older', at: _day(14, 23)),
      ]);
      expect((await stats()).before, const Duration(minutes: 6));
    });

    test('is not known where the log starts inside it', () async {
      await log([_event('t'), _event('first', at: _day(10))]);
      expect((await stats()).before, isNull);
    });

    test('is never offered for the year', () async {
      await log([_event('t'), _event('old', at: _day(500))]);
      expect((await stats(ListeningPeriod.year)).before, isNull);
    });
  });
}
