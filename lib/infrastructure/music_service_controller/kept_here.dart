import 'package:drift/drift.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';

/// What of a server exists on this device alone, and is lost when the server is
/// removed: how many of each.
typedef KeptHere = ({int favourites, int playlists, int chosen, int pinned});

/// Counts it for the server [id], also where it is set aside: the favourites of
/// a server that keeps its own again, a Library that shows everything.
Future<KeptHere> readKeptHere(LocalMusicDatabase db, String id) async {
  final row = await db
      .customSelect(
        'SELECT '
        '(SELECT COUNT(*) FROM local_favorites WHERE server_id = ?1) AS f, '
        '(SELECT COUNT(*) FROM local_playlists '
        'WHERE server_id = ?1 AND source_path IS NULL) AS p, '
        '(SELECT COUNT(*) FROM collection_pieces '
        "WHERE server_id = ?1 AND mark = 'added') AS c, "
        // The favourite songs are pinned by themselves.
        '(SELECT COUNT(*) FROM pins WHERE server_id = ?1 '
        "AND position >= 0 AND item_id <> '$favouriteSongsId') AS pinned",
        variables: [Variable(id)],
      )
      .getSingle();
  return (
    favourites: row.read<int>('f'),
    playlists: row.read<int>('p'),
    chosen: row.read<int>('c'),
    pinned: row.read<int>('pinned'),
  );
}
