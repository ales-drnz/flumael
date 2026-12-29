// The made-up listeners of listener_simulation.dart in front of the questions
// of the setup, answering as people do: they look at the first of the genres
// and miss one now and then, do not know most artists, are wrong about some,
// and pick a few of what they are shown.
//
// They know their own taste; the questions see only the picks. What they press
// is drawn from the listener's seed and the item, never from the order it is
// shown in, so that two ways of asking meet the same person.

import 'dart:math';

import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_survey.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

import 'listener_simulation.dart';

/// How far a listener goes with the questions.
class Asked {
  final bool genres;
  final int artists;
  final int albums;
  const Asked({this.genres = false, this.artists = 0, this.albums = 0});
}

class SimAnswers {
  final TasteAnswers answers;
  final TasteSurvey survey;
  final Set<String> artistsShown;
  final Set<String> albumsShown;

  /// How many artists they went past, and picked before the wall grew.
  final int artistsLooked;
  final int inFirstWall;

  /// The calls each step made.
  final List<int> requests;

  SimAnswers(
    this.answers,
    this.survey,
    this.artistsShown,
    this.albumsShown,
    this.requests,
    this.artistsLooked,
    this.inFirstWall,
  );
}

/// Shown at once, added after a pick, and looked at before one has had enough.
const wall = 18;
const moreAfterPick = 3;
const patience = 60;

/// [who] answers up to [asked].
Future<SimAnswers> answer(
  SimListener who,
  SimServer server, {
  required Asked asked,
  int seed = 0,
  bool adaptive = true,
  bool atRandom = false,
}) async {
  final survey = TasteSurvey(server, serverId: 'server', day: seed);
  var answers = TasteAnswers.none;
  final requests = <int>[];
  var before = server.requests;
  void step() {
    requests.add(server.requests - before);
    before = server.requests;
  }

  // Not `Object.hash`, which is another one at every launch.
  double chance(String id, String what) => Random(
    '$seed|$what|$id'.codeUnits.fold<int>(
      7,
      (h, c) => (h * 31 + c) & 0x3fffffff,
    ),
  ).nextDouble();

  final library = who.library;
  final kindOf = <String, int>{};
  for (final t in library.tracks) {
    for (final g in t.entity.genres) {
      kindOf[genreKey(g)] ??= t.genre;
    }
  }

  if (asked.genres) {
    final genres = (await survey.genres()).take(16).toList();
    for (final g in genres) {
      final picks =
          chance(g.key, 'genre') < (who.caresFor(kindOf[g.key]!) ? 0.8 : 0.06);
      if (picks && answers.genres.length < 6) answers = answers.toggleGenre(g);
    }
  }
  step();

  bool knows(int artist, String id, double like) =>
      chance(id, 'knows') < 0.1 + 0.5 * library.fame[artist] + 0.3 * like;
  double judged(double like, String id) =>
      like + 0.25 * (chance(id, 'judges it') - 0.5);

  var looked = 0;
  var early = 0;
  Future<Set<String>> press(
    int upTo,
    Future<List<MediaEntity>> Function(Set<String> shown, int count) next,
    bool Function(MediaEntity) likes,
    TasteAnswers Function(MediaEntity) toggle,
  ) async {
    final shown = <String>{};
    if (upTo == 0) return shown;
    final queue = <MediaEntity>[];
    Future<void> show(int count) async {
      final items = await next(shown, count);
      queue.addAll(items);
      shown.addAll([for (final i in items) i.id]);
    }

    await show(adaptive ? wall : patience);
    var picked = 0;
    while (picked < upTo) {
      if (queue.isEmpty) {
        if (shown.length >= patience) break;
        final had = shown.length;
        await show(wall);
        if (shown.length == had) break;
        continue;
      }
      final item = queue.removeAt(0);
      looked++;
      if (!likes(item)) continue;
      if (looked <= wall) early++;
      answers = toggle(item);
      picked++;
      if (adaptive && shown.length < patience) await show(moreAfterPick);
    }
    return shown;
  }

  int artistOf(String id) => int.parse(id.substring(1).split('-').first);
  int genreOf(int artist) => library.scene[artist] ~/ 4;

  final artistsShown = await press(
    asked.artists,
    (shown, count) async {
      if (!atRandom) {
        return survey.artists(answers, shown: shown, count: count);
      }
      // The rival: any artist with an album in the genres picked.
      await survey.artists(answers, count: 1);
      final seen = {...shown};
      final any = [...survey.pool]..shuffle(Random(seed + shown.length));
      return [
        for (final a in any)
          if (seen.length < shown.length + count &&
              a.genres.any((g) => answers.hasGenre(genreKey(g))) &&
              seen.add(a.artistId!))
            MediaEntity(
              id: a.artistId!,
              name: a.artist!,
              type: MediaItemType.artist,
              genres: a.genres,
            ),
      ];
    },
    (a) {
      final at = artistOf(a.id);
      final like = who.likingOfArtist(at, genreOf(at));
      return knows(at, a.id, like) && judged(like, a.id) > 0.5;
    },
    (a) => answers.toggleArtist(a),
  );
  step();
  final artistsLooked = looked;
  final inFirstWall = early;
  final albumsShown = await press(
    asked.albums,
    (shown, count) => survey.albums(answers, shown: shown, count: count),
    (a) {
      final like = who.likingOfAlbum(a.id);
      return knows(artistOf(a.id), a.artistId!, like) &&
          judged(like, a.id) > 0.42;
    },
    (a) => answers.toggleAlbum(a),
  );
  step();
  return SimAnswers(
    answers,
    survey,
    artistsShown,
    albumsShown,
    requests,
    artistsLooked,
    inFirstWall,
  );
}
