import 'package:flumael/infrastructure/room/room_library_host.dart';
import 'package:flutter/foundation.dart';

/// The lists that the car can open.
enum CarList {
  /// The tabs.
  root,
  forYou(tab: true),
  playlists(tab: true),
  library(tab: true),
  downloads(tab: true),

  albums,
  artists,

  /// The songs played last, which stand in For You and have no list to open.
  recent,

  /// All the songs on this device.
  savedSongs,

  /// Lists of one thing, by its id.
  mix(ofOne: true, asked: false),
  playlist(ofOne: true),
  album(ofOne: true),
  artist(ofOne: true),

  /// What was downloaded of an album, a playlist or a mix.
  saved(ofOne: true, asked: false);

  const CarList({this.tab = false, this.ofOne = false, this.asked = true});

  final bool tab;
  final bool ofOne;

  /// Whether the id of the one goes to a server. The others are looked up here.
  final bool asked;
}

/// The id of a list, or of a [song] in one. The car keeps it and hands it back,
/// maybe much later or not as it was: only [parse] reads one.
@immutable
class CarId {
  const CarId(
    this.list, {
    this.server = '',
    this.of = '',
    this.song,
    this.place = 0,
  });

  static const root = CarId(CarList.root);

  final CarList list;

  /// The server it is of: another can have an item of the same id.
  final String server;

  /// What the list is of, where it is of one thing.
  final String of;
  final String? song;

  /// Where in the list the [song] was: a playlist can have it twice.
  final int place;

  CarId songOf(String id, int place) =>
      CarId(list, server: server, of: of, song: id, place: place);

  /// The list a song is in.
  CarId get asList => song == null ? this : CarId(list, server: server, of: of);

  /// Null for anything that [toString] does not write. The id of an item goes
  /// into a request to its server, so it must be a plain one.
  static CarId? parse(Object? raw) {
    if (raw is! String || raw.length > 1024) return null;
    if (raw == '$root') return root;
    final parts = raw.split('/');
    if (parts.length < 2 || parts.length > 5) return null;
    try {
      final [name, server, ...rest] = [
        for (final part in parts) Uri.decodeComponent(part),
      ];
      final list = CarList.values.asNameMap()[name];
      if (list == null || list == CarList.root || server.isEmpty) return null;
      final of = rest.elementAtOrNull(0) ?? '';
      final song = rest.elementAtOrNull(1);
      if (list.ofOne ? of.isEmpty : of.isNotEmpty) return null;
      if (list.ofOne && list.asked && !isPlainItemId(of)) return null;
      if (song == null) return CarId(list, server: server, of: of);
      final digits = rest.elementAtOrNull(2) ?? '';
      final place = int.tryParse(digits);
      if (song.isEmpty || place == null || place < 0 || '$place' != digits) {
        return null;
      }
      return CarId(list, server: server, of: of, song: song, place: place);
    } on ArgumentError {
      return null;
    } on FormatException {
      return null;
    }
  }

  @override
  String toString() => list == CarList.root
      ? list.name
      : [
          list.name,
          server,
          if (list.ofOne || song != null) of,
          if (song case final song?) ...[song, '$place'],
        ].map(Uri.encodeComponent).join('/');

  @override
  bool operator ==(Object other) =>
      other is CarId &&
      other.list == list &&
      other.server == server &&
      other.of == of &&
      other.song == song &&
      other.place == place;

  @override
  int get hashCode => Object.hash(list, server, of, song, place);
}
