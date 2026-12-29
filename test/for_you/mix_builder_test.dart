// What makes a list of tracks a mix: variety, a little that is new, no artist
// twice in a row, little that another mix has. And no mix rather than a thin
// one.

import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/for_you/mix_builder.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 8, 24, 12);

/// [perArtist] tracks for each of [artists], five to a record. The first
/// [known] of each were played elsewhere.
List<MediaEntity> _pool(
  List<String> artists, {
  int perArtist = 10,
  int known = 0,
}) => [
  for (final artist in artists)
    for (var i = 0; i < perArtist; i++)
      MediaEntity(
        id: '$artist-$i',
        name: '$artist $i',
        type: MediaItemType.song,
        artist: artist,
        artistId: artist,
        albumId: '$artist-album-${i ~/ 5}',
        playCount: i < known ? 5 : 0,
      ),
];

MixSpec _spec({double? newShare, bool Function(MediaEntity)? filter}) =>
    MixSpec(
      id: 'test',
      kind: MixKind.dailyMix,
      title: 'Test',
      sources: const [],
      newShare: newShare,
      filter: filter,
    );

BuiltMix? _build(
  List<MediaEntity> pool, {
  double? newShare,
  bool Function(MediaEntity)? filter,
  TasteProfile profile = TasteProfile.empty,
  MixLedger? ledger,
  int day = 1,
}) => MixBuilder(
  profile: profile,
  ledger: ledger ?? MixLedger(),
  draw: DayDraw('server', day, 'test'),
  now: _now,
).build(_spec(newShare: newShare, filter: filter), pool);

List<String> _ids(BuiltMix? mix) => [for (final t in mix!.tracks) t.id];

const _six = ['a', 'b', 'c', 'd', 'e', 'f'];

int _most(Iterable<String?> of) {
  final counts = <String?, int>{};
  for (final x in of) {
    counts[x] = (counts[x] ?? 0) + 1;
  }
  return counts.values.reduce((a, b) => a > b ? a : b);
}

void main() {
  group('no mix rather than a bad one', () {
    test('too few tracks', () {
      expect(_build(_pool(_six, perArtist: 1)), isNull);
    });
    test('too few artists', () {
      expect(_build(_pool(['a', 'b', 'c'], perArtist: 30)), isNull);
    });
    test('mostly what another mix has', () {
      final pool = _pool(['a', 'b', 'c', 'd'], perArtist: 5);
      final ledger = MixLedger();
      final first = _build(pool, ledger: ledger);
      ledger.add(_ids(first));
      expect(_build(pool, ledger: ledger), isNull);
    });
  });

  test('songs only, each once, none the filter refuses', () {
    final pool = _pool(_six);
    final ids = _ids(
      _build([
        ...pool,
        ...pool,
        const MediaEntity(id: 'x', name: 'x', type: MediaItemType.album),
      ], filter: (t) => t.artistId != 'a'),
    );
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids, isNot(contains('x')));
    expect(ids.where((id) => id.startsWith('a')), isEmpty);
  });

  group('variety', () {
    // Everything by 'a' appeals more than anything else.
    final profile = TasteProfile.fromEvents([
      for (var i = 0; i < 30; i++)
        PlayEvent(
          trackId: 'heard-$i',
          artistId: 'a',
          startedAt: _now.subtract(const Duration(days: 9)),
          completed: true,
        ),
    ], now: _now);

    test('a favourite opens the mix and does not fill it', () {
      final mix = _build(_pool(_six), profile: profile)!;
      expect(mix.tracks.first.artistId, 'a');
      final most = _most(mix.tracks.map((t) => t.artistId));
      expect(most, lessThanOrEqualTo(MixBuilder.maxPerArtist));
      expect(mix.tracks, hasLength(MixBuilder.size));
    });

    test('several records of an artist, not one from end to end', () {
      final mix = _build(_pool(_six), profile: profile)!;
      expect(_most(mix.tracks.map((t) => t.albumId)), lessThan(5));
    });

    test('never the same artist twice in a row', () {
      for (final artists in [_six, _six.take(4).toList()]) {
        for (var day = 0; day < 20; day++) {
          final mix = _build(_pool(artists), profile: profile, day: day)!;
          for (var i = 1; i < mix.tracks.length; i++) {
            expect(mix.tracks[i].artistId, isNot(mix.tracks[i - 1].artistId));
          }
        }
      }
    });
  });

  group('new music', () {
    int news(BuiltMix? mix) =>
        mix!.tracks.where((t) => t.playCount == 0).length;

    test('has the share asked for, spread, and does not open', () {
      final mix = _build(_pool(_six, known: 5), newShare: 0.3)!;
      expect(news(mix), 9);
      expect(mix.tracks.take(15).where((t) => t.playCount == 0), hasLength(4));
      expect(mix.tracks.first.playCount, isNot(0));
    });

    test('none left: the mix is what is known; nothing known: a short one', () {
      expect(news(_build(_pool(_six, known: 10), newShare: 0.5)), 0);
      expect(news(_build(_pool(_six), newShare: 0.1)), MixBuilder.minTracks);
    });
  });

  test('what was heard an hour ago rests, unless repeating is the point', () {
    final pool = _pool(_six, perArtist: 8);
    final profile = TasteProfile.fromEvents([
      for (final t in pool.take(8))
        PlayEvent(
          trackId: t.id,
          startedAt: _now.subtract(const Duration(hours: 1)),
          completed: true,
        ),
    ], now: _now);
    final heard = {for (final t in pool.take(8)) t.id};
    expect(_ids(_build(pool, profile: profile)).where(heard.contains), isEmpty);
  });

  test('what another mix took comes last, but is not forbidden', () {
    final pool = _pool(_six);
    final ledger = MixLedger();
    final first = _ids(_build(pool, ledger: ledger));
    ledger.add(first);
    // Thirty left of sixty: they are enough.
    expect(
      _ids(_build(pool, ledger: ledger)).where(first.contains).length,
      lessThan(4),
    );
  });

  test('the same all day, another tomorrow', () {
    final pool = _pool(_six, perArtist: 20);
    expect(_ids(_build(pool)), _ids(_build(pool.reversed.toList())));
    final today = _ids(_build(pool)).toSet();
    final kept = _ids(_build(pool, day: 2)).where(today.contains);
    expect(kept.length, lessThan(20));
  });

  test('the draw does not depend on the launch', () {
    // Written down: `Object.hash` would give another number every time.
    expect(DayDraw('s', 1, 'm').factor('t', 1), closeTo(19.713331, 1e-6));
    final mean =
        [
          for (var i = 0; i < 2000; i++) DayDraw('s', i).factor('t', 0.2),
        ].reduce((a, b) => a + b) /
        2000;
    // Gamma(0.8), the mean of what it draws from.
    expect(mean, closeTo(1.164, 0.03));
  });

  test('the card names who is in it and shows different covers', () {
    final mix = _build(_pool(_six))!;
    expect(mix.topArtistNames, hasLength(4));
    expect(mix.coverAlbumIds.toSet(), hasLength(4));
  });
}
