// Behaviour of the album snapshots (`AlbumSnapshotStore`), which live in Drift
// (`album_snapshots` + `album_snapshot_tracks`).
//
// The store keeps a cache of the active server's snapshots, so every round
// trip below is checked from a *fresh* store reading the same database — the
// cache agreeing with itself proves nothing about what survives a restart.

import 'package:flumael/infrastructure/downloads/album_snapshot_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/memory_database.dart';

MediaEntity _album(
  String id, {
  String name = 'E poi siamo finiti nel vortice',
  MediaItemType type = MediaItemType.album,
}) => MediaEntity(id: id, name: name, type: type, artist: 'Annalisa');

MediaEntity _track(String id, {String name = 'Sinceramente'}) => MediaEntity(
  id: id,
  name: name,
  type: MediaItemType.song,
  artist: 'Annalisa',
  albumId: 'alb1',
);

void main() {
  const serverA = 'aaaaaaaa-0000-0000-0000-000000000001';
  const serverB = 'bbbbbbbb-0000-0000-0000-000000000002';

  late LocalMusicDatabase db;
  late String? activeServer;
  late AlbumSnapshotStore store;

  setUp(() {
    db = memoryDatabase();
    activeServer = serverA;
    store = AlbumSnapshotStore(db, () => activeServer);
  });

  AlbumSnapshotStore fresh() => AlbumSnapshotStore(db, () => activeServer);

  test('save round-trips through the database', () async {
    await store.save(_album('alb1'), [
      _track('t1'),
      _track('t2', name: 'Ragazza sola'),
    ]);

    final snap = await fresh().get('alb1');
    expect(snap, isNotNull);
    expect(snap!.album.name, 'E poi siamo finiti nel vortice');
    expect(snap.tracks.map((t) => t.id), ['t1', 't2']);
    final head = await db.select(db.albumSnapshots).getSingle();
    expect(head.kind, 'album');
    expect(head.serverId, serverA);
  });

  test('the kind follows the snapshot entity', () async {
    await store.save(
      _album('pl1', name: 'Estate', type: MediaItemType.playlist),
      [_track('t1')],
    );
    final head = await db.select(db.albumSnapshots).getSingle();
    expect(head.kind, 'playlist');
    expect((await fresh().get('pl1'))!.album.type, MediaItemType.playlist);
  });

  test('saving again replaces the track list, not appends to it', () async {
    await store.save(_album('alb1'), [_track('t1'), _track('t2')]);
    await store.save(_album('alb1'), [_track('t3')]);

    expect((await fresh().get('alb1'))!.tracks.map((t) => t.id), ['t3']);
    expect(await db.select(db.albumSnapshotTracks).get(), hasLength(1));
  });

  test('get returns null for an album that was never saved', () async {
    expect(await store.get('nope'), isNull);
  });

  test('delete reports whether it changed anything, rows included', () async {
    await store.save(_album('alb1'), [_track('t1')]);

    // The return value is what lets the caller skip a pointless rebuild.
    expect(await store.delete('alb1'), isTrue);
    expect(await store.delete('alb1'), isFalse);
    expect(await store.get('alb1'), isNull);
    expect(await db.select(db.albumSnapshots).get(), isEmpty);
    expect(await db.select(db.albumSnapshotTracks).get(), isEmpty);
  });

  test('a row that no longer parses is skipped, not thrown', () async {
    await store.save(_album('good'), [_track('t1')]);
    await db
        .into(db.albumSnapshots)
        .insert(
          AlbumSnapshotsCompanion.insert(
            serverId: serverA,
            albumId: 'junk',
            kind: 'album',
            entityJson: '{not json',
            savedAt: DateTime(2026),
          ),
        );

    final all = await fresh().getAll();
    expect(all.map((s) => s.album.id), ['good']);
  });

  test('appendTrack adds one row and leaves the snapshot alone', () async {
    await store.save(_album('alb1'), [_track('t1')]);
    expect(
      await store.appendTrack('alb1', _track('t3', name: 'Euforia')),
      isTrue,
    );
    // Already listed, or no snapshot: nothing to do.
    expect(await store.appendTrack('alb1', _track('t3')), isFalse);
    expect(await store.appendTrack('nope', _track('t9')), isFalse);

    final snap = await fresh().get('alb1');
    expect(snap!.tracks.map((t) => t.id), ['t1', 't3']);
    expect(snap.album.name, 'E poi siamo finiti nel vortice');
    expect(store.trackIdsOf('alb1'), ['t1', 't3']);
  });

  test('tracks of one album appended together all land, in order', () async {
    // Two downloads of one album finishing at once: positions come from the
    // cache, and without the store's write queue both would take the same one.
    await store.save(_album('alb1'), [_track('t0')]);
    await Future.wait([
      for (var i = 1; i <= 10; i++) store.appendTrack('alb1', _track('t$i')),
    ]);
    expect((await fresh().get('alb1'))!.tracks.map((t) => t.id), [
      for (var i = 0; i <= 10; i++) 't$i',
    ]);
  });

  test('albumIds and trackIdsOf answer from the loaded cache', () async {
    await store.save(_album('alb1'), [_track('t1')]);
    await store.save(_album('alb2', name: 'Nuda10'), [_track('t2')]);
    final other = fresh();
    expect(other.trackIdsOf('alb1'), isNull, reason: 'not loaded yet');
    await other.ensureLoaded();
    expect(other.albumIds.toSet(), {'alb1', 'alb2'});
    expect(other.trackIdsOf('alb2'), ['t2']);
  });

  test('the cache follows the active server', () async {
    await store.save(_album('alb1'), [_track('t1')]);

    // Serving server A's snapshots under server B is the bug this store's
    // lifecycle exists to prevent; it reloads even without a reset().
    activeServer = serverB;
    expect(await store.getAll(), isEmpty);

    await store.save(_album('alb9', name: 'Bellissimissima'), [_track('t9')]);
    expect((await store.getAll()).single.album.id, 'alb9');

    activeServer = serverA;
    store.reset();
    expect((await store.getAll()).single.album.id, 'alb1');
  });

  test('each server keeps its own rows', () async {
    await store.save(_album('alb1'), [_track('t1')]);
    activeServer = serverB;
    await store.save(_album('alb1', name: 'Same id, other server'), [
      _track('t9'),
    ]);

    final heads = await db.select(db.albumSnapshots).get();
    expect({for (final h in heads) h.serverId}, {serverA, serverB});
    activeServer = serverA;
    expect((await fresh().get('alb1'))!.tracks.single.id, 't1');
  });

  test('concurrent saves all reach the database', () async {
    await Future.wait([
      for (var i = 0; i < 20; i++) store.save(_album('alb$i'), [_track('t$i')]),
    ]);
    await store.delete('alb3');
    expect(await fresh().getAll(), hasLength(19));
  });

  test('reads tolerate no active server, writes refuse', () async {
    activeServer = null;

    // Startup can run before a server is connected; an empty Downloads
    // screen is the right answer there.
    expect(await store.getAll(), isEmpty);
    expect(await store.get('alb1'), isNull);

    // A write has no correct destination. No-oping would leave a phantom in
    // the cache that getAll would then report as a real snapshot.
    expect(() => store.save(_album('alb1'), [_track('t1')]), throwsStateError);
    expect(await store.getAll(), isEmpty);
    expect(await db.select(db.albumSnapshots).get(), isEmpty);
  });
}
