// What removing a server takes away for good is counted, also where it is set
// aside, and never another server's.
import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_store.dart';
import 'package:flumael/infrastructure/favourites/favourites_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/kept_here.dart';
import 'package:flumael/infrastructure/pins/pin_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/memory_database.dart';

void main() {
  test('favourites and chosen music, of the one server', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    const album = MediaEntity(id: 'a', name: 'A', type: MediaItemType.album);
    await FavouritesStore(db, 'one').put(album, DateTime(2026));
    await FavouritesStore(db, 'two').put(album, DateTime(2026));
    await CollectionStore(
      db,
      'one',
    ).write(Collection(), Collection(on: true, pieces: const [album]));
    // The favourite songs are pinned from the start: they do not count.
    await PinStore(db, 'one').edit((pins) => [...pins, album]);
    expect(await readKeptHere(db, 'one'), (
      favourites: 1,
      playlists: 0,
      chosen: 1,
      pinned: 1,
    ));
    expect(await readKeptHere(db, 'two'), (
      favourites: 1,
      playlists: 0,
      chosen: 0,
      pinned: 0,
    ));
    expect(await readKeptHere(db, 'three'), (
      favourites: 0,
      playlists: 0,
      chosen: 0,
      pinned: 0,
    ));
  });
}
