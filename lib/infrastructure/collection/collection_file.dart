import 'dart:convert';

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// Why a file was not taken.
enum CollectionFileProblem {
  /// Not a Library of this app, or a broken one.
  notALibrary,

  /// Written by a later version of the app.
  tooNew,

  tooLarge,
}

class CollectionFileException implements Exception {
  const CollectionFileException(this.problem);
  final CollectionFileProblem problem;

  @override
  String toString() => 'CollectionFileException: ${problem.name}';
}

/// One entry of a file: names, by which it is found on any server, and the id
/// it had where it was chosen, which is only a hint.
@immutable
class CollectionEntry {
  final MediaItemType type;
  final CollectionMark mark;
  final String name;
  final String? artist;
  final String? album;
  final int? year;
  final String? id;

  const CollectionEntry({
    required this.type,
    required this.name,
    this.mark = CollectionMark.added,
    this.artist,
    this.album,
    this.year,
    this.id,
  });

  factory CollectionEntry.of(MediaEntity e, CollectionMark mark) =>
      CollectionEntry(
        type: e.type,
        mark: mark,
        name: e.name,
        artist: e.type == MediaItemType.artist ? null : e.artist,
        album: e.type == MediaItemType.song ? e.album : null,
        year: e.productionYear,
        id: e.id,
      );
}

/// The Library as a file: what was chosen, by name. No address, no name of a
/// server or a person, no path.
abstract final class CollectionFile {
  static const String format = 'flumael-library';
  static const int version = 1;

  /// Whatever a file says, no more than this of it is read.
  static const int maxBytes = 8 * 1024 * 1024;
  static const int maxEntries = 20000;
  static const int maxName = 512;

  static String nameOn(DateTime day) =>
      'Flumael ${day.toIso8601String().substring(0, 10)}.json';

  static Uint8List encode(Collection collection) => utf8.encode(
    const JsonEncoder.withIndent('  ').convert({
      'format': format,
      'version': version,
      'items': [
        for (final (mark, items) in [
          (CollectionMark.added, collection.pieces),
          (CollectionMark.excepted, collection.excepted),
          (CollectionMark.setAside, collection.setAside),
        ])
          for (final e in items) _json(CollectionEntry.of(e, mark)),
      ],
    }),
  );

  static Map<String, Object> _json(CollectionEntry e) => {
    'type': e.type.name,
    if (e.mark != CollectionMark.added) 'mark': e.mark.name,
    'name': e.name,
    'artist': ?e.artist,
    'album': ?e.album,
    'year': ?e.year,
    'id': ?e.id,
  };

  /// What [bytes] hold, in their order. Throws [CollectionFileException].
  static List<CollectionEntry> decode(Uint8List bytes) {
    if (bytes.length > maxBytes) {
      throw const CollectionFileException(CollectionFileProblem.tooLarge);
    }
    final Object? raw;
    try {
      raw = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const CollectionFileException(CollectionFileProblem.notALibrary);
    }
    if (raw is! Map || raw['format'] != format) {
      throw const CollectionFileException(CollectionFileProblem.notALibrary);
    }
    final written = raw['version'];
    if (written is! int || written < 1) {
      throw const CollectionFileException(CollectionFileProblem.notALibrary);
    }
    if (written > version) {
      throw const CollectionFileException(CollectionFileProblem.tooNew);
    }
    final items = raw['items'];
    if (items is! List) {
      throw const CollectionFileException(CollectionFileProblem.notALibrary);
    }
    if (items.length > maxEntries) {
      throw const CollectionFileException(CollectionFileProblem.tooLarge);
    }
    return [for (final i in items) ?_entry(i)];
  }

  static CollectionEntry? _entry(Object? raw) {
    if (raw is! Map) return null;
    String? text(String key) => switch (raw[key]) {
      final String s when s.trim().isNotEmpty && s.length <= maxName => s,
      _ => null,
    };
    final name = text('name');
    final type = switch (raw['type']) {
      'album' => MediaItemType.album,
      'artist' => MediaItemType.artist,
      'song' => MediaItemType.song,
      _ => null,
    };
    final mark = switch (raw['mark']) {
      null => CollectionMark.added,
      final m => CollectionMark.values.where((v) => v.name == m).firstOrNull,
    };
    if (name == null || type == null || mark == null) return null;
    return CollectionEntry(
      type: type,
      mark: mark,
      name: name,
      artist: text('artist'),
      album: text('album'),
      year: switch (raw['year']) {
        final int y => y,
        _ => null,
      },
      // It goes in the server's addresses: nothing but a plain name.
      id: switch (text('id')) {
        final String id when _plainId.hasMatch(id) => id,
        _ => null,
      },
    );
  }

  static final RegExp _plainId = RegExp(r'^[A-Za-z0-9_-]{1,128}$');
}
