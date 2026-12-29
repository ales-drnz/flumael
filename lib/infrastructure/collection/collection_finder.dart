import 'dart:math' as math;

import 'package:flumael/infrastructure/collection/collection_file.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';

/// Finds on a server what was chosen on another, or before it was read anew.
class CollectionFinder {
  const CollectionFinder(this._service);

  /// All the server has, never the Library.
  final MusicService _service;

  static const int _atOnce = 4;

  /// How many of a search's answers are looked at.
  static const int _looked = 40;

  /// The item each of [entries] is here, or null for one that is not, or that
  /// could be several: it is never guessed. A server that does not answer
  /// throws. [onProgress] goes from 0 to 1.
  Future<List<MediaEntity?>> findAll(
    List<CollectionEntry> entries, {
    void Function(double done)? onProgress,
    bool Function()? stopped,
  }) async {
    final found = List<MediaEntity?>.filled(entries.length, null);
    var next = 0;
    var done = 0;
    Future<void> work() async {
      while (next < entries.length && !(stopped?.call() ?? false)) {
        final i = next++;
        found[i] = await find(entries[i]);
        done++;
        onProgress?.call(done / entries.length);
      }
    }

    await Future.wait([
      for (var i = 0; i < math.min(_atOnce, entries.length); i++) work(),
    ]);
    return found;
  }

  Future<MediaEntity?> find(CollectionEntry entry) async {
    if (entry.id case final id? when id.isNotEmpty) {
      if (await _byId(id) case final item? when same(entry, item)) {
        return item;
      }
    }
    final answers = await switch (entry.type) {
      MediaItemType.album => _service.getAlbums(
        searchTerm: entry.name,
        limit: _looked,
      ),
      MediaItemType.artist => _service.getArtists(
        searchTerm: entry.name,
        limit: _looked,
        enrich: false,
      ),
      _ => _service.getSongs(searchTerm: entry.name, limit: _looked),
    };
    final alike = [
      for (final e in answers)
        if (same(entry, e)) e,
    ];
    if (alike.length < 2) return alike.firstOrNull;
    // The same album twice: told apart by its year, and a song by its album.
    final exact = [
      for (final e in alike)
        if (entry.type == MediaItemType.song
            ? entry.album != null &&
                  foldedName(e.album ?? '') == foldedName(entry.album!)
            : entry.year != null && e.productionYear == entry.year)
          e,
    ];
    return exact.length == 1 ? exact.single : null;
  }

  Future<MediaEntity?> _byId(String id) async {
    try {
      return await _service.getItem(id);
    } on Exception {
      // Another server's id may be anything here: the name decides.
      return null;
    }
  }

  /// Whether [b] is what [a] names: same kind, name and artist.
  static bool same(CollectionEntry a, MediaEntity b) {
    if (a.type != b.type || foldedName(a.name) != foldedName(b.name)) {
      return false;
    }
    if (a.type == MediaItemType.artist || a.artist == null) return true;
    final by = foldedName(a.artist!);
    return foldedName(b.artist ?? '') == by ||
        b.artistNames.any((n) => foldedName(n) == by);
  }
}

/// A name without what two servers write differently: case, accents,
/// punctuation, spaces. "(Deluxe)" stays: it is another album.
String foldedName(String name) {
  final folded = StringBuffer();
  for (final m in _letters.allMatches(name.toLowerCase())) {
    folded.write(_plain[m[0]] ?? m[0]);
  }
  // A name all of signs is itself.
  return folded.isEmpty ? name.trim().toLowerCase() : '$folded';
}

final RegExp _letters = RegExp(r'[\p{L}\p{N}]', unicode: true);

const Map<String, String> _plain = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'æ': 'ae', //
  'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', //
  'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', //
  'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'œ': 'oe', 'ß': 'ss', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y',
};
