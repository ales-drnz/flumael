// The questions of the setup: what is offered, in what order, for how many
// requests, and that the answers are worth asking for. The figures behind the
// bounds come from taste_bench_test.dart.

import 'package:flumael/infrastructure/for_you/candidate_harvester.dart';
import 'package:flumael/infrastructure/for_you/day_draw.dart';
import 'package:flumael/infrastructure/for_you/feed_builder.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/for_you/taste_questions.dart';
import 'package:flumael/infrastructure/for_you/taste_survey.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_music_service.dart';
import 'listener_simulation.dart';
import 'taste_simulation.dart';

MediaEntity _album(
  String id,
  String artist, {
  List<String> genres = const [],
  int plays = 0,
}) => MediaEntity(
  id: id,
  name: 'Album $id',
  type: MediaItemType.album,
  artist: 'Artist $artist',
  artistId: artist,
  genres: genres,
  childCount: 10,
  playCount: plays,
);

MediaEntity _genre(String name) =>
    MediaEntity(id: 'id $name', name: name, type: MediaItemType.genre);

/// [artists] artists of one album each, tagged [genres].
List<MediaEntity> _artistsOf(String tag, int artists, List<String> genres) => [
  for (var i = 0; i < artists; i++) _album('$tag-$i', '$tag$i', genres: genres),
];

TasteQuestions _questions(List<MediaEntity> albums, [List<String>? names]) =>
    TasteQuestions(draw: DayDraw('server', 1))
      ..addGenres([
        for (final n in names ?? {for (final a in albums) ...a.genres}.toList())
          _genre(n),
      ])
      ..addAlbums(albums);

class _Broken extends FakeMusicService {
  @override
  Future<List<MediaEntity>> getGenres({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    bool enrich = true,
  }) => throw StateError('down');
}

void main() {
  group('genres', () {
    test('spellings of one word are one', () {
      for (final same in [
        ['Hip-Hop', 'hip hop', 'HipHop', 'Hip-Hop/Rap'],
        ['R&B', 'RnB', 'R & B', 'Rhythm and Blues'],
        ['Drum & Bass', 'Drum and Bass', "Drum'n'Bass", 'DnB'],
        ['Électronique', 'electronique'],
      ]) {
        expect(
          {for (final s in same) genreKey(s)},
          hasLength(1),
          reason: '$same',
        );
      }
      expect(genreKey('Rock'), isNot(genreKey('Punk Rock')));
      expect(genreKey('邦楽'), isNotEmpty);
      expect(genreKey(' / '), isEmpty);
    });

    test(
      'one tile for all of them, by its commonest name and with every id',
      () {
        final g = _questions([
          ..._artistsOf('a', 5, ['Hip-Hop']),
          ..._artistsOf('b', 2, ['hip hop']),
        ]).genres();
        expect(g.single.name, 'Hip-Hop');
        expect(g.single.ids, ['id Hip-Hop', 'id hip hop']);
        expect(g.single.covers, hasLength(4));
      },
    );

    test('no catch-alls, numbers or crumbs', () {
      final g = _questions([
        ..._artistsOf('a', 60, ['Rock', 'Other', '17', 'Unknown']),
        _album('x', 'x', genres: ['Polka']),
      ]).genres();
      expect([for (final x in g) x.name], ['Rock']);
    });

    test('spread over the library, not ten kinds of rock', () {
      final g = _questions([
        for (final kind in ['Indie', 'Hard', 'Classic', 'Garage', 'Surf'])
          ..._artistsOf(kind, 20, ['$kind Rock']),
        ..._artistsOf('jazz', 6, ['Jazz']),
        ..._artistsOf('folk', 6, ['Folk']),
      ]).genres();
      final names = [for (final x in g.take(4)) x.name];
      expect(names, containsAll(['Jazz', 'Folk']));
      expect(g, hasLength(7));
    });

    test('what the server saw played comes first', () {
      final q = _questions([
        ..._artistsOf('rock', 50, ['Rock']),
        ..._artistsOf('jazz', 3, ['Jazz']),
        _album('p', 'p', genres: ['Jazz'], plays: 9),
      ]);
      expect(q.genres().first.name, 'Jazz');
      expect(q.genres().first.known, isTrue);
      expect(q.genres().last.known, isFalse);
    });
  });

  group('artists', () {
    final library = [
      ..._artistsOf('rock', 40, ['Rock']),
      ..._artistsOf('jazz', 10, ['Jazz']),
      ..._artistsOf('bop', 5, ['Jazz', 'Bebop']),
      ..._artistsOf('folk', 10, ['Folk']),
      _album('many-2', 'rock7', genres: ['Rock']),
      _album('many-3', 'rock7', genres: ['Rock']),
      _album('va', 'va').copyWith(artist: 'Various Artists', genres: ['Rock']),
    ];
    TasteAnswers pick(List<String> genres) =>
        TasteAnswers(genres: {for (final g in genres) genreKey(g): g});

    test('an equal share of each genre, the best represented first', () {
      final wall = _questions(
        library,
      ).artists(pick(['Rock', 'Jazz']), count: 12);
      expect(wall.where((a) => a.genres.contains('Rock')), hasLength(6));
      expect(wall.where((a) => a.genres.contains('Jazz')), hasLength(6));
      expect(wall.first.id, 'rock7');
      expect(wall.map((a) => a.name), isNot(contains('Various Artists')));
      expect(wall.every((a) => a.type == MediaItemType.artist), isTrue);
    });

    test('a pick brings near ones and leaves room for others', () {
      final q = _questions(library);
      final answers = pick(['Rock', 'Jazz']).toggleArtist(
        const MediaEntity(
          id: 'bop0',
          name: 'Artist bop0',
          type: MediaItemType.artist,
          genres: ['Jazz', 'Bebop'],
        ),
      );
      final more = q.artists(answers, shown: {'bop0', 'rock7'}, count: 6);
      expect(more.first.genres, contains('Bebop'));
      expect(more.where((a) => a.genres.contains('Rock')), isNotEmpty);
      expect(more.map((a) => a.id), isNot(contains('bop0')));
    });

    test('never twice, and it ends', () {
      final q = _questions(library);
      final shown = <String>{};
      while (true) {
        final next = q.artists(pick(['Folk']), shown: shown, count: 4);
        if (next.isEmpty) break;
        for (final a in next) {
          expect(shown.add(a.id), isTrue);
          expect(a.genres, ['Folk']);
        }
      }
      expect(shown, hasLength(10));
    });

    test('genres passed: from the whole library', () {
      final wall = _questions(library).artists(TasteAnswers.none, count: 9);
      expect({for (final a in wall) a.genres.first}, hasLength(3));
    });

    test('no genres at all: still artists, no genres to ask', () {
      final q = _questions(_artistsOf('x', 9, const []));
      expect(q.genres(), isEmpty);
      expect(q.artists(TasteAnswers.none, count: 5), hasLength(5));
    });
  });

  test('albums: one an artist, the picked ones and their neighbours', () {
    final q = _questions([
      for (final n in ['1', '2', '3']) _album('own-$n', 'own', genres: ['Dub']),
      ..._artistsOf('dub', 6, ['Dub']),
      ..._artistsOf('rock', 6, ['Rock']),
    ]);
    final answers = TasteAnswers.none.toggleArtist(
      const MediaEntity(id: 'own', name: 'Own', type: MediaItemType.artist),
    );
    final wall = q.albums(answers, count: 7);
    expect(wall.first.artistId, 'own');
    expect({for (final a in wall) a.artistId}, hasLength(7));
    expect(wall.skip(1).every((a) => a.artistId!.startsWith('dub')), isTrue);
  });

  group('answers', () {
    final artist = _album('a', 'x').copyWith(type: MediaItemType.artist);

    test('press again and it is gone; saved and read back', () {
      final genre = GenreChoice(key: genreKey('Hip-Hop'), name: 'Hip-Hop');
      final some = TasteAnswers.none
          .toggleGenre(genre)
          .toggleArtist(artist)
          .toggleAlbum(_album('b', 'x'));
      expect(some.has(artist), isTrue);
      expect(some.toggleArtist(artist).has(artist), isFalse);
      expect(some.toggleGenre(genre).genres, isEmpty);
      final read = TasteAnswers.fromJson(some.toJson());
      expect(read.genres, some.genres);
      expect(read.artists, some.artists);
      expect(read.albums, some.albums);
      for (final bad in [
        null,
        3,
        <String, dynamic>{},
        <String, dynamic>{
          'version': 1,
          'genres': 'x',
          'artists': [1, <String, dynamic>{}],
        },
      ]) {
        expect(TasteAnswers.fromJson(bad).isEmpty, isTrue);
      }
    });

    test('a pick is never a play', () {
      final p = TasteProfile.fromEvents(
        const [],
        answers: TasteAnswers.none
            .toggleArtist(artist)
            .toggleAlbum(_album('b', 'x', genres: ['Rock'])),
      );
      expect(p.eventCount, 0);
      expect(p.tracks, isEmpty);
      const song = MediaEntity(
        id: 's',
        name: 's',
        type: MediaItemType.song,
        artistId: 'x', //
      );
      expect(p.isHeard(song), isFalse);
      expect(p.isFamiliar(song), isTrue);
      expect(p.appeal(song), greaterThan(0.3));
    });

    test('it gives way to what is heard', () {
      double share(int listens) {
        final p = TasteProfile.fromEvents(
          [
            for (var i = 0; i < listens; i++)
              PlayEvent(
                trackId: 't$i',
                artistId: 'heard${i % 5}',
                startedAt: simulationEnd,
                completed: true,
              ),
          ],
          now: simulationEnd,
          answers: TasteAnswers(artists: [artist]),
        );
        return p.artists['a']!.now / p.artists['heard0']!.now;
      }

      expect(share(10), greaterThan(1));
      expect(share(200), lessThan(0.02));
    });
  });

  group('against made-up listeners', () {
    final library = SimLibrary.untidy();

    test('few requests at each step, none for asking again', () async {
      final who = SimListener(library, Habit.all[1]);
      for (final bare in [false, true]) {
        final server = who.server(bareAlbums: bare);
        final a = await answer(
          who,
          server,
          asked: const Asked(genres: true, artists: 30, albums: 12),
        );
        expect(a.requests[0], lessThanOrEqualTo(TasteSurvey.maxOpening));
        expect(a.requests[1], lessThanOrEqualTo(TasteSurvey.maxGenresRead));
        expect(a.requests[2], lessThanOrEqualTo(TasteSurvey.maxArtistsRead));
        expect(a.survey.failed, isFalse);
      }
    });

    test('each of the first two steps makes the first day better', () async {
      final means = <String, double>{};
      for (final (i, habit) in Habit.all.indexed) {
        for (final (name, asked) in const [
          ('nothing', Asked()),
          ('genres', Asked(genres: true)),
          ('artists', Asked(genres: true, artists: 5)),
        ]) {
          final who = SimListener(library, habit, seed: 50 + i);
          final server = who.server();
          final a = await answer(who, server, asked: asked, seed: i);
          final mixes = await buildMixes(
            harvester: CandidateHarvester(server),
            events: const [],
            serverId: 'server',
            day: i,
            now: simulationEnd,
            answers: a.answers,
          );
          final tracks = [for (final m in mixes) ...m.tracks];
          means[name] =
              (means[name] ?? 0) +
              tracks.fold(0.0, (s, t) => s + who.liking(t.id)) /
                  tracks.length /
                  Habit.all.length;
        }
      }
      expect(means['genres'], greaterThan(means['nothing']! * 1.4));
      expect(means['artists'], greaterThan(means['genres']! * 1.08));
    });

    test('near one artist: those who share its genres come first', () async {
      final who = SimListener(library, Habit.all[1]);
      final survey = TasteSurvey(who.server());
      final wall = await survey.artists(TasteAnswers.none);
      final picked = wall.firstWhere((a) => a.genres.isNotEmpty);
      final beside = await survey.artists(
        TasteAnswers.none.toggleArtist(picked),
        shown: {for (final a in wall) a.id},
        count: 3,
        near: picked,
      );
      expect(beside, hasLength(3));
      final tags = {for (final g in picked.genres) genreKey(g)};
      for (final a in beside) {
        expect(a.genres.map(genreKey).any(tags.contains), isTrue);
      }
    });

    test('thirty albums: no dead end', () async {
      final who = SimListener(SimLibrary.untidy(artists: 7), Habit.all[0]);
      final survey = TasteSurvey(who.server());
      expect(await survey.worthAsking, isFalse);
      expect(await survey.genres(), isNotEmpty);
      expect(await survey.artists(TasteAnswers.none), isNotEmpty);
      expect(await survey.albums(TasteAnswers.none), isNotEmpty);
    });

    test('years of plays: asked all the same, what is known first', () async {
      final who = SimListener(library, Habit.all[0])
        ..listen(until: simulationEnd, days: 200, perDay: 10);
      final survey = TasteSurvey(who.server());
      expect(await survey.knowsAlready, isTrue);
      expect(await survey.worthAsking, isTrue);
      expect((await survey.genres()).first.known, isTrue);
    });
  });

  test('a server that does not answer leaves empty walls, no error', () async {
    final survey = TasteSurvey(_Broken());
    expect(await survey.genres(), isEmpty);
    expect(await survey.artists(TasteAnswers.none), isEmpty);
    expect(await survey.albums(TasteAnswers.none), isEmpty);
    expect(survey.failed, isTrue);
  });
}
