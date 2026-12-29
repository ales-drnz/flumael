// What is pinned of each server: its order on disk, what follows a rename or
// another id, and what a server switch, a failure or a removal does to it.
import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/pins/pin_store.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/room/room_library_service.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/providers/shown_pins.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_music_service.dart';
import 'helpers/memory_database.dart';

const _album = MediaEntity(id: 'a', name: 'A', type: MediaItemType.album);
const _list = MediaEntity(id: 'p', name: 'P', type: MediaItemType.playlist);

class _Server extends FakeMusicService {
  _Server({this.favourites = true});

  final bool favourites;
  final items = <String, MediaEntity>{};
  Object? failure;
  final asked = <String>[];

  @override
  bool get isAuthenticated => true;

  @override
  ServiceCapabilities get capabilities =>
      ServiceCapabilities(favourites: favourites);

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    asked.add(itemId);
    if (failure case final f?) throw f;
    return items[itemId];
  }
}

class _Room extends Fake implements RoomLibraryService {}

final _id = NotifierProvider<_Id, String?>(_Id.new);

class _Id extends Notifier<String?> {
  @override
  String? build() => 'one';
  void to(String? id) => state = id;
}

void main() {
  late LocalMusicDatabase db;
  setUp(() => db = memoryDatabase());

  ProviderContainer container(_Server server) {
    final c = ProviderContainer(
      overrides: [
        localMusicDatabaseProvider.overrideWithValue(db),
        ownServerIdProvider.overrideWith((ref) => ref.watch(_id)),
        ownMusicServiceProvider.overrideWithValue(server),
        musicServiceProvider.overrideWithValue(server),
      ],
    );
    addTearDown(c.dispose);
    c.listen(pinsProvider, (_, _) {});
    return c;
  }

  List<String>? ids(ProviderContainer c) =>
      c.read(pinsProvider)?.map((p) => p.id).toList();
  Future<List<String>> kept([String server = 'one']) async => [
    for (final p in await PinStore(db, server).load()) p.id,
  ];

  test('at first the favourite songs alone, and let go they stay so', () async {
    final c = container(_Server());
    expect(ids(c), isNull, reason: 'not read yet');
    await pumpEventQueue();
    expect(ids(c), [favouriteSongsId]);
    await c.read(pinsProvider.notifier).unpin(favouriteSongsId);
    expect(ids(c), isEmpty);
    expect(await kept(), isEmpty);
    await c.read(pinsProvider.notifier).pin(favouriteSongsPlaylist('Loved'));
    expect(await kept(), [favouriteSongsId]);
  });

  test('a library without favourites shows none of them', () async {
    final c = container(_Server(favourites: false));
    await pumpEventQueue();
    expect(c.read(shownPinsProvider), isEmpty);
  });

  test('albums and playlists alone, in the order given', () async {
    final c = container(_Server());
    await pumpEventQueue();
    final pins = c.read(pinsProvider.notifier);
    await pins.pin(_album);
    await pins.pin(_list, before: favouriteSongsId);
    await pins.pin(
      const MediaEntity(id: 'x', name: 'X', type: MediaItemType.artist),
    );
    expect(ids(c), ['p', favouriteSongsId, 'a']);
    await pins.pin(_album, before: 'p');
    expect(ids(c), ['a', 'p', favouriteSongsId]);
    expect(await kept(), ids(c));
  });

  test('two changes at once are both kept', () async {
    final c = container(_Server());
    await pumpEventQueue();
    final pins = c.read(pinsProvider.notifier);
    await Future.wait([pins.pin(_album), pins.pin(_list), pins.unpin('a')]);
    expect(await kept(), [favouriteSongsId, 'p']);
    expect(ids(c), await kept());
  });

  test('of one server alone, a change in flight included', () async {
    final c = container(_Server());
    await pumpEventQueue();
    final writing = c.read(pinsProvider.notifier).pin(_album);
    c.read(_id.notifier).to('two');
    expect(ids(c), isNull);
    await writing;
    await pumpEventQueue();
    expect(ids(c), [favouriteSongsId]);
    expect(await kept(), [favouriteSongsId, 'a']);
    expect(await kept('two'), [favouriteSongsId]);
  });

  test('a rename follows, in the app and on the server', () async {
    await PinStore(db, 'one').edit((_) => const [_album, _list]);
    final server = _Server()
      ..items['a'] = _album.copyWith(name: 'A, remastered');
    final c = container(server);
    await pumpEventQueue();
    // What the server no longer has stays.
    expect(server.asked, ['a', 'p']);
    expect(c.read(pinsProvider)!.map((p) => p.name), ['A, remastered', 'P']);
    c.read(nameOverridesProvider.notifier).set('p', 'Party');
    await pumpEventQueue();
    expect((await PinStore(db, 'one').load()).map((p) => p.name), [
      'A, remastered',
      'Party',
    ]);
  });

  test('a server that is away changes nothing', () async {
    await PinStore(db, 'one').edit((_) => const [_album, _list]);
    final server = _Server()..failure = const SocketException('away');
    final c = container(server);
    await pumpEventQueue();
    expect(ids(c), ['a', 'p']);
    expect(server.asked, ['a'], reason: 'the first failure is enough');
  });

  test('what an index turned to another id shows at once', () async {
    await PinStore(db, 'one').edit((_) => const [_album]);
    final c = container(_Server());
    await pumpEventQueue();
    await PinStore(db, 'one').edit((_) => [_album.copyWith(id: 'b')]);
    await c.read(pinsProvider.notifier).rowsChanged('two');
    expect(ids(c), ['a']);
    await c.read(pinsProvider.notifier).rowsChanged('one');
    expect(ids(c), ['b']);
  });

  test('a removal waits for what is being written', () async {
    final c = container(_Server());
    await pumpEventQueue();
    var written = false;
    unawaited(
      c.read(pinsProvider.notifier).pin(_album).then((_) => written = true),
    );
    await c.read(serverPurgeHooksProvider).run('one');
    expect(written, isTrue);
  });

  test("in a room host's library none shows, and all are kept", () async {
    final c = ProviderContainer(
      overrides: [
        localMusicDatabaseProvider.overrideWithValue(db),
        ownServerIdProvider.overrideWithValue('one'),
        ownMusicServiceProvider.overrideWithValue(_Server()),
        musicServiceProvider.overrideWithValue(_Server()),
        activeRoomLibraryProvider.overrideWith(
          (ref) => RoomBrowse(
            serverId: 'room',
            service: _Room(),
            hostName: 'Marco',
            hostColor: 0,
            playlists: true,
          ),
        ),
      ],
    );
    addTearDown(c.dispose);
    c.listen(pinsProvider, (_, _) {});
    await pumpEventQueue();
    expect(c.read(shownPinsProvider), isNull);
    expect(c.read(pinsProvider), hasLength(1));
  });
}
