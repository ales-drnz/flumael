// A mix is proposed only when its premise holds: nothing to rediscover, no
// Rediscover.

import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 8, 24, 12);

/// Each of [artists] heard once a day for [days], [tracks] tracks in turn, in
/// one session.
List<PlayEvent> _days(
  List<String> artists, {
  int days = 10,
  int tracks = 2,
  Duration ago = Duration.zero,
  String genre = 'rock',
}) => [
  for (var day = 0; day < days; day++)
    for (final (i, artist) in artists.indexed)
      PlayEvent(
        trackId: '$artist-${day % tracks}',
        artistId: artist,
        artistName: artist,
        genres: [genre],
        startedAt: _now.subtract(ago + Duration(days: day, minutes: i * 4)),
        completed: true,
      ),
];

MediaEntity _genre(String id, String name) =>
    MediaEntity(id: id, name: name, type: MediaItemType.genre);

final _genres = [_genre('1', 'Rock'), _genre('2', 'Jazz'), _genre('3', 'Pop')];

List<MixSpec> _specs(
  List<PlayEvent> events, {
  List<MediaEntity> sample = const [],
}) => MixCatalog.forProfile(
  TasteProfile.fromEvents(events, now: _now),
  genres: _genres,
  sample: sample,
  draw: DayDraw('s', 1),
  now: _now,
);

Set<MixKind> _kinds(List<MixSpec> specs) => {for (final s in specs) s.kind};

const _band = ['a', 'b', 'c', 'd', 'e', 'f'];

void main() {
  test('with no taste: what the library is made of, and what is new', () {
    final specs = _specs(
      const [],
      sample: [
        for (final (i, g) in ['Jazz', 'Pop', 'Jazz', 'Jazz', 'Pop'].indexed)
          MediaEntity(
            id: '$i',
            name: '',
            type: MediaItemType.song,
            genres: [g],
          ),
      ],
    );
    expect(
      [for (final s in specs) s.id],
      ['genre_2', 'genre_3', 'fresh_finds'],
    );
    expect(specs.first.reason, contains('library'));
  });

  test('Fresh Finds looks far back, and takes only what suits', () {
    MediaEntity song(String artist) => MediaEntity(
      id: 'new-$artist',
      name: 'new',
      type: MediaItemType.song,
      artistId: artist,
    );
    MixSpec fresh(List<PlayEvent> events) =>
        _specs(events).firstWhere((s) => s.kind == MixKind.freshFinds);
    final known = fresh(_days(_band));
    expect((known.sources.single as RecentlyAddedSource).limit, 500);
    expect(known.filter!(song('a')), isTrue);
    expect(known.filter!(song('stranger')), isFalse);
    // Nobody known yet: nothing to choose by.
    expect(fresh(const []).filter!(song('stranger')), isTrue);
  });

  test('a rotation needs tracks heard again lately', () {
    expect(_kinds(_specs(_days(_band))), contains(MixKind.heavyRotation));
    expect(
      _kinds(_specs(_days(_band, tracks: 99))),
      isNot(contains(MixKind.heavyRotation)),
    );
  });

  test('Rediscover needs tracks left behind, and takes no other', () {
    expect(_kinds(_specs(_days(_band))), isNot(contains(MixKind.rediscover)));
    final spec = _specs([
      ..._days(_band, ago: const Duration(days: 90)),
      ..._days(['x', 'y', 'z']),
    ]).firstWhere((s) => s.kind == MixKind.rediscover);
    MediaEntity song(String id) =>
        MediaEntity(id: id, name: id, type: MediaItemType.song);
    expect(spec.filter!(song('a-0')), isTrue);
    expect(spec.filter!(song('x-0')), isFalse);
    expect(spec.filter!(song('never')), isFalse);
  });

  test('genres stand in only until there are two Daily Mixes', () {
    final one = _specs([
      ..._days(_band),
      // Two artists are no group of their own.
      ..._days(['m', 'n'], genre: 'jazz', ago: const Duration(hours: 8)),
    ]);
    expect([for (final s in one.take(2)) s.id], ['daily_mix_1', 'genre_2']);
    final two = _specs([
      ..._days(_band),
      ..._days(['m', 'n', 'o'], genre: 'jazz', ago: const Duration(hours: 8)),
    ]);
    expect(
      [for (final s in two.take(2)) s.title],
      ['Daily Mix 1', 'Daily Mix 2'],
    );
    expect(_kinds(two), isNot(contains(MixKind.genre)));
  });

  test('a Daily Mix says who it is built around, and lets others in', () {
    final spec = _specs(_days(_band)).first;
    expect(spec.reason, startsWith('Built around '));
    expect(spec.sources.last, isA<GenreTracksSource>());
  });

  test('ids are unique, and the day only changes the artists', () {
    final events = _days([..._band, 'g', 'h', 'i', 'j', 'k']);
    final profile = TasteProfile.fromEvents(events, now: _now);
    List<MixSpec> on(int day) => MixCatalog.forProfile(
      profile,
      genres: _genres,
      draw: DayDraw('s', day),
      now: _now,
    );
    List<String> artists(MixSpec s) =>
        (s.sources.first as ArtistTracksSource).artistIds;
    expect({for (final s in on(1)) s.id}, hasLength(on(1).length));
    expect(artists(on(1).first), artists(on(1).first));
    expect(
      {for (var day = 1; day < 6; day++) artists(on(day).first).join()}.length,
      greaterThan(2),
    );
  });
}
