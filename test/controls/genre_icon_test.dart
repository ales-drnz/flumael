import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/genre_icon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a genre finds its icon in English and in Italian', () {
    for (final (name, icon) in [
      ('Pop', AppIcons.star),
      ('K-Pop', AppIcons.auto_awesome),
      ('Hip-Hop/Rap', AppIcons.mic_external_on),
      ('hip hop', AppIcons.mic),
      ('Alternativa', AppIcons.headphones),
      ('Alternative Rock', AppIcons.speaker),
      ('alternative dance', AppIcons.blur_on),
      ('alternative hip hop', AppIcons.mic_double),
      ('R&B/Soul', AppIcons.favorite),
      ('Dance', AppIcons.nightlife),
      ('Elettronica', AppIcons.graphic_eq),
      ('Electronic', AppIcons.graphic_eq),
      ('Colonne sonore', AppIcons.movie),
      ('Soundtrack', AppIcons.movie),
      ('Classica', AppIcons.piano),
      ('Classic Rock', AppIcons.album),
      ('Heavy Metal', AppIcons.local_fire_department),
      ('Hardcore', AppIcons.fitness_center),
      ('Reggaeton', AppIcons.celebration),
      ('Something of its own', AppIcons.music_note),
    ]) {
      expect(genreIcon(name), icon, reason: name);
    }
  });

  test('genres shown together never share an icon', () {
    final icons = genreIcons(_library);
    final twice = [
      for (final (i, name) in _library.indexed)
        if (icons.indexOf(icons[i]) != i)
          '$name = ${_library[icons.indexOf(icons[i])]}',
    ];
    expect(twice, isEmpty);
  });

  test('a genre made of two leaves theirs to each', () {
    expect(
      genreIcons([
        'art pop',
        'folk rock',
        'pop rock',
        'Folk',
        'Pop',
        'Rock',
      ]).skip(3),
      [AppIcons.forest, AppIcons.star, AppIcons.bolt],
    );
  });

  test('the genres that come later leave those before as they were', () {
    expect(genreIcons(_library).take(20), genreIcons(_library.take(20)));
  });

  test('with more genres than icons the same one stands far away', () {
    final icons = genreIcons([for (var i = 0; i < 200; i++) 'Unknown $i']);
    for (var i = 0; i < icons.length; i++) {
      expect(icons.skip(i + 1).take(18), isNot(contains(icons[i])));
    }
  });
}

/// As a server lists them, in two languages.
const _library = [
  'acoustic rock', 'Alternativa', 'Alternative', 'alternative dance', //
  'alternative hip hop', 'alternative pop', 'alternative r&b',
  'alternative rock', 'Ambient', 'art pop', 'Blues', 'blues rock',
  'chillout', 'Classica', 'classic rock', 'contemporary r&b', 'Country',
  'Dance', 'dance-pop', 'dream pop', 'drum and bass', 'dubstep', 'edm',
  'electro house', 'electronic', 'electropop', 'Elettronica', 'emo', 'Folk',
  'funk', 'garage rock', 'grunge', 'hard rock', 'heavy metal', 'hip hop',
  'Hip-Hop/Rap', 'house', 'indie folk', 'indie pop', 'indie rock',
  'industrial metal', 'Jazz', 'k-pop', 'Latin', 'metalcore', 'new wave',
  'nu metal', 'Pop', 'pop punk', 'pop rock', 'post-hardcore', 'post-rock',
  'progressive rock', 'psychedelic rock', 'Punk', 'R&B/Soul', 'Reggae',
  'Rock', 'shoegaze', 'singer-songwriter', 'Soundtrack', 'synth-pop',
  'techno', 'trap', 'trip hop',
];
