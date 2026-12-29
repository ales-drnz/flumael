import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/id_groups.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/db_music_service.dart'
    show keyContains;

/// A piece whose albums or songs are still to be read, or read again.
typedef CollectionWant = ({
  MediaEntity piece,
  CollectionMark mark,
  DateTime addedAt,
  bool first,
});

/// The albums and the songs of each genre, by its name.
typedef CollectionGenres =
    Map<String, ({Set<String> albums, Set<String> songs})>;

/// The user's Library on disk, one server at a time: what was chosen, and the
/// albums, artists and songs that follow from it.
class CollectionStore {
  CollectionStore(this._db, this.serverId);

  final LocalMusicDatabase _db;
  final String serverId;

  static final String _added = CollectionMark.added.name;
  static final String _excepted = CollectionMark.excepted.name;

  Future<Collection> load({required bool on}) async {
    final rows =
        await (_db.select(_db.collectionPieces)
              ..where((t) => t.serverId.equals(serverId))
              ..orderBy([(t) => OrderingTerm(expression: t.rowId)]))
            .get();
    List<MediaEntity> of(CollectionMark mark) => [
      for (final r in rows)
        if (r.mark == mark.name) ?_entity(r.itemJson),
    ];
    return Collection(
      on: on,
      pieces: of(CollectionMark.added),
      excepted: of(CollectionMark.excepted),
      setAside: of(CollectionMark.setAside),
      throughArtist: await throughArtist(),
    );
  }

  static MediaEntity? _entity(String json) {
    try {
      return MediaEntity.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      // Best effort: one row gone bad costs itself alone.
      return null;
    }
  }

  /// The albums that are in with their artist.
  Future<Set<String>> throughArtist() async => {
    for (final r
        in await _db
            .customSelect(
              'SELECT item_id FROM collection_items WHERE server_id = ?1 '
              "AND kind = 'album' AND item_id NOT IN ($_pieces)",
              variables: [Variable(serverId)],
            )
            .get())
      r.read<String>('item_id'),
  };

  static final String _pieces =
      'SELECT item_id FROM collection_pieces '
      "WHERE server_id = ?1 AND mark = '$_added'";
  static final String _out =
      'SELECT item_id FROM collection_pieces '
      "WHERE server_id = ?1 AND mark = '$_excepted'";

  /// Writes what changed from [before] to [now], and what follows from it.
  Future<void> write(
    Collection before,
    Collection now,
  ) => _db.transaction(() async {
    final at = DateTime.now();
    final marks = {
      for (final (mark, was, items) in [
        (CollectionMark.setAside, before.setAside, now.setAside),
        (CollectionMark.excepted, before.excepted, now.excepted),
        // The last wins: what is in is in.
        (CollectionMark.added, before.pieces, now.pieces),
      ])
        mark: (
          gone: {for (final e in was) e.id}
            ..removeAll([for (final e in items) e.id]),
          come: _fresh(was, items),
        ),
    };
    for (final MapEntry(key: mark, value: (:gone, come: _)) in marks.entries) {
      for (final id in gone) {
        await (_db.delete(_db.collectionPieces)..where(
              (t) =>
                  t.serverId.equals(serverId) &
                  t.itemId.equals(id) &
                  t.mark.equals(mark.name),
            ))
            .go();
      }
    }
    for (final MapEntry(key: mark, value: (gone: _, :come)) in marks.entries) {
      await _db.batch((b) {
        b.insertAllOnConflictUpdate(_db.collectionPieces, [
          for (final e in come)
            CollectionPiecesCompanion.insert(
              serverId: serverId,
              itemId: e.id,
              kind: e.type.name,
              mark: mark.name,
              itemJson: jsonEncode(e.toJson()),
              addedAt: at,
              filledAt: const Value(null),
            ),
        ]);
      });
    }
    await _put(marks[CollectionMark.added]!.come, at);
    // What is back in is not among the rows any more: its artist or its
    // album is read again.
    final wasOut = {for (final e in before.excepted) e.id}
      ..removeAll([for (final e in now.excepted) e.id]);
    final back = [
      for (final e in before.excepted)
        if (wasOut.contains(e.id) && now.holds(e)) e,
    ];
    await _put(back, at);
    for (final e in back) {
      await _wantAgain([?e.artistId, ?e.albumId]);
    }
    await _settle();
  });

  static List<MediaEntity> _fresh(
    List<MediaEntity> was,
    List<MediaEntity> now,
  ) {
    final had = {for (final e in was) e.id};
    return [
      for (final e in now)
        if (!had.contains(e.id)) e,
    ];
  }

  Future<void> _wantAgain(List<String> ids) => _db.transaction(() async {
    for (final some in idGroups(ids)) {
      await (_db.update(_db.collectionPieces)
            ..where((t) => t.serverId.equals(serverId) & t.itemId.isIn(some)))
          .write(const CollectionPiecesCompanion(filledAt: Value(null)));
    }
  });

  /// Writes [items], new ones as added [at]; those already there keep their
  /// day.
  Future<void> _put(List<MediaEntity> items, DateTime at) => _db.batch((b) {
    for (final e in items) {
      final row = CollectionItemsCompanion.insert(
        serverId: serverId,
        itemId: e.id,
        kind: e.type.name,
        name: e.name,
        nameKey: Value(nameKey(e.name)),
        artistId: Value(e.artistId),
        artistName: Value(e.artist),
        albumId: Value(e.albumId),
        year: Value(e.productionYear),
        playCount: Value(e.playCount),
        lastPlayedAt: Value(e.lastPlayedAt),
        addedAt: at,
        genres: Value(e.genres.isEmpty ? '' : jsonEncode(e.genres)),
        itemJson: jsonEncode(e.toJson()),
      );
      b.insert(
        _db.collectionItems,
        row,
        onConflict: DoUpdate(
          (_) => row.copyWith(addedAt: const Value.absent()),
        ),
      );
    }
  });

  /// Puts the rest in order after [fill]. It goes over everything, so once for
  /// many pieces.
  Future<void> settle() => _db.transaction(_settle);

  /// Takes away what nothing chosen holds any more, and leaves one row for
  /// each artist of what is left, as new as the last of it.
  Future<void> _settle() async {
    final v = [Variable<Object>(serverId)];
    Future<void> run(String sql, [List<Variable> more = const []]) =>
        _db.customUpdate(
          sql,
          variables: [...v, ...more],
          updates: {_db.collectionItems},
        );
    await run(
      "DELETE FROM collection_items WHERE server_id = ?1 AND kind = 'album' "
      'AND item_id NOT IN ($_pieces) AND (item_id IN ($_out) '
      'OR artist_id IS NULL OR artist_id NOT IN ($_pieces))',
    );
    await run(
      "DELETE FROM collection_items WHERE server_id = ?1 AND kind = 'song' "
      'AND item_id NOT IN ($_pieces) AND (item_id IN ($_out) '
      'OR album_id IS NULL OR album_id NOT IN ('
      'SELECT item_id FROM collection_items WHERE server_id = ?1 '
      "AND kind = 'album'))",
    );
    // An artist is there for one album too, or for one song added alone.
    const withArtists =
        'FROM collection_items i WHERE i.server_id = ?1 '
        "AND i.artist_id IS NOT NULL AND (i.kind = 'album' OR "
        "i.kind = 'song' AND i.item_id IN (";
    await run(
      "DELETE FROM collection_items WHERE server_id = ?1 AND kind = 'artist' "
      'AND item_id NOT IN ($_pieces) '
      'AND item_id NOT IN (SELECT i.artist_id $withArtists$_pieces)))',
    );
    final missing = await _db
        .customSelect(
          'SELECT i.artist_id AS id, MIN(i.artist_name) AS name, '
          'MAX(i.added_at) AS at $withArtists$_pieces)) '
          'AND i.artist_id NOT IN (SELECT item_id FROM collection_items '
          'WHERE server_id = ?1) GROUP BY i.artist_id',
          variables: v,
        )
        .get();
    for (final r in missing) {
      await _put([
        MediaEntity(
          id: r.read<String>('id'),
          name: r.readNullable<String>('name') ?? 'Unknown Artist',
          type: MediaItemType.artist,
        ),
      ], r.read<DateTime>('at'));
    }
  }

  /// The pieces whose albums or songs are not known yet, then those read
  /// longest ago: an artist's before [artistsBefore], an album's before
  /// [albumsBefore]. Then too, songs and what was taken out are looked at, for
  /// their id alone, and what was taken out comes first: an album read before
  /// it would bring it back.
  Future<List<CollectionWant>> wanted({
    required DateTime artistsBefore,
    required DateTime albumsBefore,
  }) async {
    final t = _db.collectionPieces;
    final rows =
        await (_db.select(t)
              ..where(
                (t) =>
                    t.serverId.equals(serverId) &
                    (t.filledAt.isSmallerThanValue(albumsBefore) |
                        t.filledAt.isNull() &
                            (_brings(t) |
                                t.addedAt.isSmallerThanValue(albumsBefore)) |
                        _brings(t) &
                            t.kind.equals(MediaItemType.artist.name) &
                            t.filledAt.isSmallerThanValue(artistsBefore)),
              )
              // Null first.
              ..orderBy([(t) => OrderingTerm(expression: t.filledAt)]))
            .get();
    final wants = [for (final r in rows) ?_want(r)];
    return [
      ...wants.where((w) => w.mark != CollectionMark.added),
      ...wants.where((w) => w.mark == CollectionMark.added),
    ];
  }

  /// Albums or songs come with it.
  static Expression<bool> _brings($CollectionPiecesTable t) =>
      t.mark.equals(_added) &
      t.kind.isIn([MediaItemType.artist.name, MediaItemType.album.name]);

  static CollectionWant? _want(CollectionPieceRow r) {
    final piece = _entity(r.itemJson);
    final mark = CollectionMark.values.asNameMap()[r.mark];
    if (piece == null || mark == null) return null;
    return (
      piece: piece,
      mark: mark,
      addedAt: r.addedAt,
      first:
          r.filledAt == null &&
          mark == CollectionMark.added &&
          (r.kind == MediaItemType.artist.name ||
              r.kind == MediaItemType.album.name),
    );
  }

  /// The [count] pieces looked at longest ago, none of them after [before]:
  /// enough to tell a server that gives its ids anew.
  Future<List<CollectionWant>> oldest(int count, DateTime before) async {
    final rows =
        await (_db.select(_db.collectionPieces)
              ..where(
                (t) =>
                    t.serverId.equals(serverId) &
                    coalesce([
                      t.filledAt,
                      t.addedAt,
                    ]).isSmallerThanValue(before),
              )
              ..orderBy([
                (t) =>
                    OrderingTerm(expression: coalesce([t.filledAt, t.addedAt])),
              ])
              ..limit(count))
            .get();
    return [for (final r in rows) ?_want(r)];
  }

  /// Every piece is to be looked at again. One never read stays so.
  Future<void> wantAll() =>
      (_db.update(_db.collectionPieces)..where(
            (t) =>
                t.serverId.equals(serverId) &
                (t.filledAt.isNotNull() | _brings(t).not()),
          ))
          .write(
            CollectionPiecesCompanion(
              filledAt: Value(DateTime.fromMillisecondsSinceEpoch(0)),
            ),
          );

  /// The names of what is known under [piece]: an artist's albums, an
  /// album's songs.
  Future<Set<String>> namesUnder(MediaEntity piece) async {
    final artist = piece.type == MediaItemType.artist;
    return {
      ...await (_db.select(_db.collectionItems)..where(
            (t) =>
                t.serverId.equals(serverId) &
                (artist
                    ? t.artistId.equals(piece.id) &
                          t.kind.equals(MediaItemType.album.name)
                    : t.albumId.equals(piece.id) &
                          t.kind.equals(MediaItemType.song.name)),
          ))
          .map((r) => r.name)
          .get(),
    };
  }

  /// Keeps what came with [want]'s piece: [albums] and [songs] whole, so what
  /// is not among them any more goes. One found on a later reading is as new
  /// as that day. [settle] comes after, once for many.
  Future<void> fill(
    CollectionWant want, {
    required List<MediaEntity> albums,
    required List<MediaEntity> songs,
  }) => _db.transaction(() async {
    final piece = want.piece;
    final now = DateTime.now();
    // Taken out while it was read.
    final still =
        await (_db.select(_db.collectionPieces)..where(
              (t) =>
                  t.serverId.equals(serverId) &
                  t.itemId.equals(piece.id) &
                  t.mark.equals(_added),
            ))
            .getSingleOrNull();
    if (still == null) return;
    final artist = piece.type == MediaItemType.artist;
    final keep = {for (final e in artist ? albums : songs) e.id};
    final before =
        await (_db.select(_db.collectionItems)..where(
              (t) =>
                  t.serverId.equals(serverId) &
                  (artist
                      ? t.artistId.equals(piece.id) &
                            t.kind.equals(MediaItemType.album.name)
                      : t.albumId.equals(piece.id) &
                            t.kind.equals(MediaItemType.song.name)),
            ))
            .map((r) => r.itemId)
            .get();
    Future<List<String>> idsOf(String sql) => _db
        .customSelect(sql, variables: [Variable(serverId)])
        .map((r) => r.read<String>('item_id'))
        .get();
    final chosen = {...await idsOf(_pieces)};
    // Never written, or a list would show it until [settle].
    final out = {...await idsOf(_out)}..removeAll(chosen);
    bool isIn(MediaEntity e) =>
        !out.contains(e.id) &&
        (chosen.contains(e.id) || !out.contains(e.albumId));
    final gone = {...before}
      ..removeAll(keep)
      ..removeAll(chosen);
    for (final id in gone) {
      await (_db.delete(
        _db.collectionItems,
      )..where((t) => t.serverId.equals(serverId) & t.itemId.equals(id))).go();
    }
    final at = want.first ? want.addedAt : now;
    await _put([
      // Filed under the piece, whatever other name the server gives them.
      for (final a in albums)
        if (isIn(a)) artist ? a.copyWith(artistId: piece.id) : a,
      for (final s in songs)
        if (isIn(s)) s,
    ], at);
    await (_db.update(_db.collectionPieces)..where(
          (t) => t.serverId.equals(serverId) & t.itemId.equals(piece.id),
        ))
        .write(CollectionPiecesCompanion(filledAt: Value(now)));
  });

  /// Writes [items] again where they are in the Library already.
  Future<bool> refresh(List<MediaEntity> items) async {
    final here = await known({for (final e in items) e.id});
    if (here.isEmpty) return false;
    await _put([
      for (final e in items)
        if (here.contains(e.id)) e,
    ], DateTime.now());
    return true;
  }

  /// Which of [ids] are in the Library.
  Future<Set<String>> known(Set<String> ids) async => {
    for (final some in idGroups(ids))
      ...await (_db.select(_db.collectionItems)
            ..where((t) => t.serverId.equals(serverId) & t.itemId.isIn(some)))
          .map((r) => r.itemId)
          .get(),
  };

  /// What follows from [piece] is as it was: asked again when it is old.
  Future<void> keep(MediaEntity piece) =>
      (_db.update(_db.collectionPieces)..where(
            (t) => t.serverId.equals(serverId) & t.itemId.equals(piece.id),
          ))
          .write(CollectionPiecesCompanion(filledAt: Value(DateTime.now())));

  /// [want]'s piece is [now], under the same id: its name was corrected.
  Future<void> rename(CollectionWant want, MediaEntity now) =>
      _db.transaction(() async {
        await _write(want, now, from: want.piece.id);
        await _settle();
      });

  /// The pieces the server knows by another id now, in one go: with ids given
  /// anew, one's new id is often another's old one. [checked] are the ids
  /// looked at: a piece among them that stands on such an id is no longer on
  /// the server, and gives it up ([goneId]). One not looked at yet keeps it,
  /// and who should have it waits. Answers the new id of each that moved,
  /// by the old one.
  Future<Map<String, String>> move(
    List<({CollectionWant want, MediaEntity to})> moves,
    Set<String> checked,
  ) => _db.transaction(() async {
    final from = {for (final m in moves) m.want.piece.id};
    final standing = {
      for (final r in await (_db.select(
        _db.collectionPieces,
      )..where((t) => t.serverId.equals(serverId))).get())
        if (!from.contains(r.itemId)) r.itemId: r,
    };
    final ids = <String, String>{};
    final going = <({CollectionWant want, MediaEntity to})>[];
    final taken = <String>{};
    for (final m in moves) {
      final there = standing[m.to.id];
      final gone = there != null && checked.contains(there.itemId);
      // Another piece that is the same thing: one of the two is enough.
      if (!taken.add(m.to.id)) continue;
      if (there != null && !gone) continue;
      if (gone) {
        final id = ids[there.itemId] = goneId(there.itemId);
        await _setId(there.itemId, id);
      }
      going.add(m);
    }
    // Out of each other's way first.
    for (final m in going) {
      await _setId(m.want.piece.id, _between(m.want.piece.id));
    }
    for (final m in going) {
      ids[m.want.piece.id] = m.to.id;
      await _write(m.want, m.to, from: _between(m.want.piece.id));
    }
    await _settle();
    return ids;
  });

  /// The id of a piece whose own the server gave to something else: it is not
  /// asked for, only looked for by name.
  static String goneId(String id) => id.startsWith(_gone) ? id : '$_gone$id';
  static bool isGone(String id) => id.startsWith(_gone);
  static const String _gone = 'gone-';
  static String _between(String id) => 'moving-$id';

  Future<void> _setId(String from, String to) async {
    if (from == to) return;
    final row =
        await (_db.select(_db.collectionPieces)..where(
              (t) => t.serverId.equals(serverId) & t.itemId.equals(from),
            ))
            .getSingleOrNull();
    if (row == null) return;
    await (_db.update(
      _db.collectionPieces,
    )..where((t) => t.serverId.equals(serverId) & t.itemId.equals(from))).write(
      CollectionPiecesCompanion(
        itemId: Value(to),
        itemJson: Value(switch (_entity(row.itemJson)) {
          final e? => jsonEncode(e.copyWith(id: to).toJson()),
          null => row.itemJson,
        }),
      ),
    );
  }

  Future<void> _write(
    CollectionWant want,
    MediaEntity to, {
    required String from,
  }) async {
    final added = want.mark == CollectionMark.added;
    // Its albums or songs are read under the id it has now.
    final brings = added && to.type != MediaItemType.song;
    await (_db.update(
      _db.collectionPieces,
    )..where((t) => t.serverId.equals(serverId) & t.itemId.equals(from))).write(
      CollectionPiecesCompanion(
        itemId: Value(to.id),
        itemJson: Value(jsonEncode(to.toJson())),
        filledAt: Value(brings ? null : DateTime.now()),
      ),
    );
    if (added) await _put([to], want.addedAt);
  }

  /// The artists read before the server's lists changed, at [changedAt], are
  /// read again at the next occasion, but not those read after [restedBefore]:
  /// says whether there are any.
  Future<bool> wantArtists({
    required DateTime changedAt,
    required DateTime restedBefore,
  }) => _db.transaction(() async {
    // On the disk a time has no less than a second: the same one counts.
    Expression<bool> before($CollectionPiecesTable t) =>
        t.serverId.equals(serverId) &
        t.kind.equals(MediaItemType.artist.name) &
        t.filledAt.isSmallerOrEqualValue(changedAt);
    await (_db.update(_db.collectionPieces)..where(
          (t) => before(t) & t.filledAt.isSmallerOrEqualValue(restedBefore),
        ))
        .write(
          CollectionPiecesCompanion(
            filledAt: Value(DateTime.fromMillisecondsSinceEpoch(0)),
          ),
        );
    final left =
        await (_db.select(_db.collectionPieces)
              ..where(
                (t) => before(t) & t.filledAt.isBiggerThanValue(restedBefore),
              )
              ..limit(1))
            .get();
    return left.isNotEmpty;
  });

  // Lists.

  static const String _plays =
      'IFNULL(i.play_count, (SELECT SUM(s.play_count) FROM collection_items s '
      "WHERE s.server_id = i.server_id AND s.kind = 'song' "
      'AND s.album_id = i.item_id))';
  static const String _heard =
      'IFNULL(i.last_played_at, (SELECT MAX(s.last_played_at) '
      'FROM collection_items s WHERE s.server_id = i.server_id '
      "AND s.kind = 'song' AND s.album_id = i.item_id))";
  static const String _artistPlays =
      '(SELECT SUM(s.play_count) FROM collection_items s '
      "WHERE s.server_id = i.server_id AND s.kind = 'song' "
      'AND s.artist_id = i.item_id)';
  static const String _artistHeard =
      '(SELECT MAX(s.last_played_at) FROM collection_items s '
      "WHERE s.server_id = i.server_id AND s.kind = 'song' "
      'AND s.artist_id = i.item_id)';

  static String _playsOf(MediaItemType kind) => switch (kind) {
    MediaItemType.album => _plays,
    MediaItemType.artist => _artistPlays,
    _ => 'i.play_count',
  };
  static String _heardOf(MediaItemType kind) => switch (kind) {
    MediaItemType.album => _heard,
    MediaItemType.artist => _artistHeard,
    _ => 'i.last_played_at',
  };

  (String, List<Variable>) _where(
    MediaItemType kind, {
    String? searchTerm,
    PlayedFilter plays = PlayedFilter.any,
    Set<String>? only,
  }) {
    final variables = <Variable>[Variable(serverId), Variable(kind.name)];
    final sql = StringBuffer('i.server_id = ?1 AND i.kind = ?2');
    if (searchTerm != null && searchTerm.isNotEmpty) {
      variables.add(Variable(keyContains(searchTerm)));
      sql.write(" AND i.name_key LIKE ?3 ESCAPE '\\'");
    }
    final heard =
        '(IFNULL(${_playsOf(kind)}, 0) > 0 OR ${_heardOf(kind)} IS NOT NULL)';
    switch (plays) {
      case PlayedFilter.any:
        break;
      case PlayedFilter.played:
        sql.write(' AND $heard');
      case PlayedFilter.unplayed:
        sql.write(' AND NOT $heard');
    }
    if (only != null) {
      sql.write(
        ' AND i.item_id IN (SELECT value FROM json_each('
        '?${variables.length + 1}))',
      );
      variables.add(Variable(jsonEncode(only.toList())));
    }
    return ('$sql', variables);
  }

  /// A page of the Library's [kind]. [seed] is the order of
  /// [SortField.random].
  Future<List<MediaEntity>> page(
    MediaItemType kind, {
    required int startIndex,
    required int limit,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    PlayedFilter plays = PlayedFilter.any,
    Set<String>? only,
    int seed = 0,
  }) async {
    final (where, variables) = _where(
      kind,
      searchTerm: searchTerm,
      plays: plays,
      only: only,
    );
    if (sortBy == SortField.random) {
      final ids = await _db
          .customSelect(
            'SELECT i.item_id FROM collection_items i WHERE $where '
            'ORDER BY i.item_id',
            variables: variables,
          )
          .map((r) => r.read<String>('item_id'))
          .get();
      ids.shuffle(Random(seed));
      return _byIds(ids.skip(startIndex).take(limit).toList());
    }
    final way = descending ? 'DESC' : 'ASC';
    const name = 'i.name_key';
    final order = switch (sortBy) {
      SortField.year => 'i.year $way, $name',
      SortField.dateAdded => 'i.added_at $way, $name',
      SortField.playCount => 'IFNULL(${_playsOf(kind)}, 0) $way, $name',
      SortField.lastPlayed => '${_heardOf(kind)} $way, $name',
      _ => '$name $way',
    };
    // An artist says how many albums are here.
    final count = kind == MediaItemType.artist
        ? ', (SELECT COUNT(*) FROM collection_items a WHERE a.server_id = '
              "i.server_id AND a.kind = 'album' AND a.artist_id = i.item_id) "
              'AS albums'
        : '';
    final n = variables.length;
    final rows = await _db
        .customSelect(
          'SELECT i.item_json AS json$count FROM collection_items i '
          'WHERE $where ORDER BY $order, i.item_id '
          'LIMIT ?${n + 1} OFFSET ?${n + 2}',
          variables: [...variables, Variable(limit), Variable(startIndex)],
        )
        .get();
    return [
      for (final r in rows)
        if (_entity(r.read<String>('json')) case final e?)
          kind == MediaItemType.artist
              ? e.copyWith(childCount: r.read<int>('albums'))
              : e,
    ];
  }

  Future<List<MediaEntity>> _byIds(List<String> ids) async {
    final byId = {
      for (final some in idGroups(ids))
        for (final r
            in await (_db.select(_db.collectionItems)..where(
                  (t) => t.serverId.equals(serverId) & t.itemId.isIn(some),
                ))
                .get())
          r.itemId: r.itemJson,
    };
    return [
      for (final id in ids)
        if (byId[id] case final json?) ?_entity(json),
    ];
  }

  Future<LibraryCounts> counts() async {
    final rows = await _db
        .customSelect(
          'SELECT kind, COUNT(*) AS n FROM collection_items '
          'WHERE server_id = ?1 GROUP BY kind',
          variables: [Variable(serverId)],
        )
        .get();
    final by = {for (final r in rows) r.read<String>('kind'): r.read<int>('n')};
    return LibraryCounts(
      albums: by[MediaItemType.album.name] ?? 0,
      artists: by[MediaItemType.artist.name] ?? 0,
      songs: by[MediaItemType.song.name] ?? 0,
    );
  }

  /// The songs' names in the order of [page] by name.
  Future<List<String>> songNames() => _db
      .customSelect(
        'SELECT name FROM collection_items WHERE server_id = ?1 '
        "AND kind = 'song' ORDER BY name_key, item_id",
        variables: [Variable(serverId)],
      )
      .map((r) => r.read<String>('name'))
      .get();

  (int, CollectionGenres)? _genres;

  /// The genres of the Library's albums and songs: for each name as written,
  /// the albums and the songs of it. A song's genre is its album's too.
  ///
  /// Kept until something is written, whoever wrote it: every page of a genre
  /// asks.
  Future<CollectionGenres> genres() async {
    // Read first: what is written meanwhile only makes it read again.
    final changes = await _db
        .customSelect('SELECT total_changes() AS n')
        .map((r) => r.read<int>('n'))
        .getSingle();
    if (_genres case (final at, final kept) when at == changes) return kept;
    final read = await _readGenres();
    _genres = (changes, read);
    return read;
  }

  Future<CollectionGenres> _readGenres() async {
    final rows = await _db
        .customSelect(
          'SELECT kind, item_id, album_id, genres FROM collection_items '
          "WHERE server_id = ?1 AND genres != ''",
          variables: [Variable(serverId)],
        )
        .get();
    final CollectionGenres out = {};
    final here = await _db
        .customSelect(
          'SELECT item_id FROM collection_items WHERE server_id = ?1 '
          "AND kind = 'album'",
          variables: [Variable(serverId)],
        )
        .map((r) => r.read<String>('item_id'))
        .get()
        .then((l) => l.toSet());
    for (final r in rows) {
      final names = jsonDecode(r.read<String>('genres'));
      if (names is! List) continue;
      final album = r.read<String>('kind') == MediaItemType.album.name;
      final id = r.read<String>('item_id');
      final albumId = r.readNullable<String>('album_id');
      for (final name in names) {
        final of = out['$name'] ??= (albums: {}, songs: {});
        if (album) {
          of.albums.add(id);
        } else {
          of.songs.add(id);
          if (albumId != null && here.contains(albumId)) of.albums.add(albumId);
        }
      }
    }
    return out;
  }
}
