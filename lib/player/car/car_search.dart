import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// What a voice asked for: the fields the system made out, and all of it as it
/// was said.
@immutable
class CarSearch {
  const CarSearch({
    this.query,
    this.title,
    this.artist,
    this.album,
    this.playlist,
    this.genre,
  });

  factory CarSearch.of(Map<Object?, Object?> given) {
    String? field(String name) {
      final value = given[name];
      if (value is! String) return null;
      final text = value.trim();
      if (text.isEmpty) return null;
      return text.length > _longest ? text.substring(0, _longest) : text;
    }

    return CarSearch(
      query: field('query'),
      title: field('title'),
      artist: field('artist'),
      album: field('album'),
      playlist: field('playlist'),
      genre: field('genre'),
    );
  }

  static const _longest = 200;

  final String? query;
  final String? title;
  final String? artist;
  final String? album;
  final String? playlist;
  final String? genre;

  /// "Play some music".
  bool get isEmpty =>
      (query ?? title ?? artist ?? album ?? playlist ?? genre) == null;

  /// The one name the fields are about; null with none, or only a genre.
  (MediaItemType, String)? get named => switch (this) {
    CarSearch(:final playlist?) => (MediaItemType.playlist, playlist),
    CarSearch(:final title?) => (MediaItemType.song, title),
    CarSearch(:final album?) => (MediaItemType.album, album),
    CarSearch(:final artist?) => (MediaItemType.artist, artist),
    _ => null,
  };

  /// The part of [query] that a server can find, of one that also says whose
  /// it is ("a song by somebody"): a server looks for all of it in one name.
  String? get queryName {
    final at = query?.lastIndexOf(_whose) ?? -1;
    return at <= 0 ? null : query!.substring(0, at).trim();
  }

  static final _whose = RegExp(
    r'\s(by|from|di|dei|degli|delle|della|del|da)\s',
    caseSensitive: false,
  );
  static const _between = {
    'by',
    'from',
    'di',
    'dei',
    'degli',
    'delle',
    'della',
    'del',
    'da',
  };

  /// How well [e] is what the fields say, 0 for not at all.
  int fits(MediaEntity e) {
    final (kind, name) = named!;
    if (e.type != kind) return 0;
    var fit = _alike(name, e.name) * 10;
    if (fit == 0 || kind == MediaItemType.artist) return fit;
    if (artist case final artist? when kind != MediaItemType.playlist) {
      final whose = _artistsOf(e);
      if (whose.isEmpty) {
        fit -= 5;
      } else if (!whose.any((n) => _alike(artist, n) + _alike(n, artist) > 0)) {
        return 0;
      }
    }
    // The same song is on more than one album.
    if (album case final album? when kind == MediaItemType.song) {
      if (_alike(album, e.album ?? '') == 0) fit -= 3;
    }
    return fit;
  }

  /// How well [e] is what was said, whatever it is. Of the same name an artist
  /// comes before a playlist, a song and an album.
  int fitsQuery(MediaEntity e) {
    final said = query!;
    final kind = switch (e.type) {
      MediaItemType.artist => 3,
      MediaItemType.playlist => 2,
      MediaItemType.song => 1,
      MediaItemType.album => 0,
      _ => null,
    };
    if (kind == null) return 0;
    final alike = _alike(said, e.name) * 10;
    // Its name and whose it is: better than a name that only has it all.
    final fit = alike < 35 && _withArtist(said, e) ? 35 : alike;
    return fit == 0 ? 0 : fit + kind;
  }

  static List<String> _artistsOf(MediaEntity e) => [
    ?e.artist,
    ...e.artistNames,
  ];

  static bool _withArtist(String said, MediaEntity e) {
    if (e.type != MediaItemType.song && e.type != MediaItemType.album) {
      return false;
    }
    final rest = _words(said);
    final name = _words(e.name);
    if (name.isEmpty || !name.every(rest.remove)) return false;
    rest.removeWhere(_between.contains);
    return rest.isNotEmpty &&
        _artistsOf(e).any((n) => _words(n).toSet().containsAll(rest));
  }

  /// 4 for the same name, 3 where [name] goes on after it, 2 where it has all
  /// of its words, 0 for another.
  static int _alike(String wanted, String name) {
    final (a, b) = (_words(wanted), _words(name));
    if (a.isEmpty || b.isEmpty) {
      return a.isEmpty && b.isEmpty && nameKey(wanted) == nameKey(name) ? 4 : 0;
    }
    if (a.join() == b.join()) return 4;
    if (a.length <= b.length && listEquals(a, b.sublist(0, a.length))) return 3;
    return b.toSet().containsAll(a) ? 2 : 0;
  }

  /// Without the signs, which nobody says.
  static List<String> _words(String name) => [
    for (final word in nameKey(name).split(_signs))
      if (word.isNotEmpty) word,
  ];
  static final _signs = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  /// How well a genre [name] is the one asked for.
  int fitsGenre(String name) => _alike(genre!, name);

  /// The one of [all] that [fit] likes most, the first of those alike.
  static T? best<T>(Iterable<T> all, int Function(T) fit) {
    T? best;
    var most = 0;
    for (final one in all) {
      final f = fit(one);
      if (f > most) (best, most) = (one, f);
    }
    return best;
  }
}
