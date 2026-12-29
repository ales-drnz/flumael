import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// What the user did with an item.
enum CollectionMark {
  /// In the Library.
  added,

  /// Taken out of an artist or an album that is in.
  excepted,

  /// Not to be suggested again.
  setAside,
}

/// What the user chose for their Library, out of all their server has. It
/// lives in this app alone: the server hears nothing of it.
@immutable
class Collection {
  /// The Library shows only what was chosen. Off, it shows everything, and
  /// what was chosen is kept.
  final bool on;

  /// Read from the disk: until then nothing is known of what was chosen.
  final bool loaded;

  /// Albums, artists and single songs, in the order they were added.
  final List<MediaEntity> pieces;

  /// Albums taken out of an artist who is in, songs out of an album.
  final List<MediaEntity> excepted;

  /// What is not suggested any more.
  final List<MediaEntity> setAside;

  /// The albums that are in because their artist is, as far as they are known.
  final Set<String> throughArtist;

  final Set<String> _pieceIds;
  final Set<String> _exceptedIds;
  final Set<String> _setAsideIds;
  final Set<String> _shownArtists;

  Collection({
    this.on = false,
    this.loaded = true,
    this.pieces = const [],
    this.excepted = const [],
    this.setAside = const [],
    this.throughArtist = const {},
  }) : _pieceIds = {for (final p in pieces) p.id},
       _exceptedIds = {for (final p in excepted) p.id},
       _setAsideIds = {for (final p in setAside) p.id},
       _shownArtists = {for (final p in pieces) ?p.artistId};

  bool get isEmpty => pieces.isEmpty;

  /// Whether [e] is in: by itself, or with its album or its artist. Playlists
  /// are the user's own already, and genres follow from the rest.
  bool holds(MediaEntity e) => switch (e.type) {
    MediaItemType.artist => _pieceIds.contains(e.id),
    MediaItemType.album => _holdsAlbum(e.id, e.artistId),
    // One added alone does not bring its album.
    MediaItemType.song =>
      _pieceIds.contains(e.id) ||
          (_holdsAlbum(e.albumId, e.artistId) && !_exceptedIds.contains(e.id)),
    _ => true,
  };

  bool _holdsAlbum(String? id, String? artistId) =>
      id != null &&
      (_pieceIds.contains(id) ||
          !_exceptedIds.contains(id) &&
              (throughArtist.contains(id) ||
                  artistId != null && _pieceIds.contains(artistId)));

  bool isSetAside(MediaEntity e) => _setAsideIds.contains(e.id);

  /// What a sign says of [e]: that it is in, that it is not, or null for
  /// nothing. An artist who is there for some of the albums is neither.
  bool? says(MediaEntity e) => switch (e.type) {
    MediaItemType.album || MediaItemType.song => holds(e),
    MediaItemType.artist =>
      holds(e)
          ? true
          : _shownArtists.contains(e.id)
          ? null
          : false,
    _ => null,
  };

  /// With [piece] in.
  Collection adding(MediaEntity piece) {
    if (!_addable(piece) || holds(piece)) return this;
    final back = copyWith(
      excepted: [
        for (final e in excepted)
          // All of an artist, or of an album: what was out of it too.
          if (e.id != piece.id &&
              e.artistId != piece.id &&
              e.albumId != piece.id)
            e,
      ],
      setAside: _without(setAside, piece),
    );
    // Back into an artist who is in: only the exception goes.
    return back.holds(piece) ? back : back.copyWith(pieces: [...pieces, piece]);
  }

  /// With [piece] out, and only it: the rest of its album or artist stays.
  Collection removing(MediaEntity piece) {
    if (!_addable(piece)) return this;
    final out = copyWith(pieces: _without(pieces, piece));
    return out.holds(piece)
        ? out.copyWith(excepted: [...excepted, piece])
        : out;
  }

  Collection settingAside(MediaEntity item) =>
      isSetAside(item) ? this : copyWith(setAside: [...setAside, item]);

  Collection suggestingAgain(MediaEntity item) =>
      copyWith(setAside: _without(setAside, item));

  /// With everything of [other] too. What it leaves out of an artist or an
  /// album that comes with it stays out, but for what was in already.
  Collection joining(Collection other) {
    var all = this;
    for (final p in other.pieces) {
      all = all.adding(p);
    }
    for (final e in other.excepted) {
      if (!holds(e) && all.holds(e)) all = all.removing(e);
    }
    for (final e in other.setAside) {
      if (!all.holds(e)) all = all.settingAside(e);
    }
    return all;
  }

  /// This, with what changed from [before] to [after] done to it too. [ids] are
  /// the new ids of the pieces that have moved since, by the old ones.
  Collection following(
    Collection before,
    Collection after,
    Map<String, String> ids,
  ) {
    if (identical(before, after)) return this;
    List<MediaEntity> change(
      List<MediaEntity> now,
      List<MediaEntity> was,
      List<MediaEntity> wanted,
    ) {
      final had = {for (final e in was) e.id};
      final kept = {for (final e in wanted) e.id};
      final gone = {
        for (final id in had)
          if (!kept.contains(id)) ids[id] ?? id,
      };
      final here = {for (final e in now) e.id};
      return [
        for (final e in now)
          if (!gone.contains(e.id)) e,
        for (final e in wanted)
          if (!had.contains(e.id) && here.add(e.id)) e,
      ];
    }

    return copyWith(
      pieces: change(pieces, before.pieces, after.pieces),
      excepted: change(excepted, before.excepted, after.excepted),
      setAside: change(setAside, before.setAside, after.setAside),
    );
  }

  static bool _addable(MediaEntity e) => switch (e.type) {
    MediaItemType.album || MediaItemType.artist || MediaItemType.song => true,
    _ => false,
  };

  static List<MediaEntity> _without(List<MediaEntity> of, MediaEntity item) =>
      of.any((e) => e.id == item.id)
      ? [
          for (final e in of)
            if (e.id != item.id) e,
        ]
      : of;

  Collection copyWith({
    bool? on,
    List<MediaEntity>? pieces,
    List<MediaEntity>? excepted,
    List<MediaEntity>? setAside,
    Set<String>? throughArtist,
  }) => Collection(
    on: on ?? this.on,
    loaded: loaded,
    pieces: pieces ?? this.pieces,
    excepted: excepted ?? this.excepted,
    setAside: setAside ?? this.setAside,
    throughArtist: throughArtist ?? this.throughArtist,
  );
}
