import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart' as native;
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/room/room_library_service.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_database.dart';
import 'room_fakes.dart';

const _own = 'aaaaaaaa-1111-4222-8333-444444444444';

/// The user's own server, as the controller has it: what room mode must
/// never touch.
class _Controller extends MusicServiceController {
  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  var builds = 0;
  @override
  Future<MusicServiceControllerState> build() async {
    builds++;
    return const MusicServiceControllerState(
      servers: [
        MusicServer(id: _own, name: 'Casa', url: 'http://x', type: 'plex'),
      ],
      currentServer: MusicServer(
        id: _own,
        name: 'Casa',
        url: 'http://x',
        type: 'plex',
      ),
      deviceId: 'device',
    );
  }
}

class _Own extends NullMusicService {
  @override
  String get name => 'Casa';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  late ProviderContainer c;
  late RoomModeGuest guest;
  late _Controller controller;
  final own = _Own();

  Future<ProviderContainer> make(
    RoomGuestState? initial, {
    LocalMusicDatabase? db,
  }) async {
    guest = RoomModeGuest(initial);
    controller = _Controller();
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        roomGuestProvider.overrideWith(() => guest),
        musicServiceControllerProvider.overrideWith(() => controller),
        ownMusicServiceProvider.overrideWithValue(own),
        localMusicDatabaseProvider.overrideWithValue(db ?? memoryDatabase()),
      ],
    );
    addTearDown(container.dispose);
    // Keep the chain alive the way the shell does.
    container.listen(currentServerIdProvider, (_, _) {});
    container.listen(musicServiceProvider, (_, _) {});
    await container.read(musicServiceControllerProvider.future);
    return container;
  }

  String? id() => c.read(currentServerIdProvider);
  MusicService service() => c.read(musicServiceProvider);

  test('a guest in room mode browses the host library', () async {
    c = await make(fakeGuestState());
    expect(id(), fakeRoomServerId);
    expect(service(), isA<RoomLibraryService>());
    expect(c.read(isAuthenticatedProvider), isTrue);
    // What is the user's own stays the user's own.
    expect(c.read(ownServerIdProvider), _own);
    expect(c.read(ownMusicServiceProvider), same(own));
    expect(c.read(roomLibrarySourceProvider), LibrarySource.host);
  });

  test('"My library" goes back to the own server, and back again', () async {
    c = await make(fakeGuestState());
    c.read(roomLibraryModeProvider.notifier).select(LibrarySource.own);
    expect(id(), _own);
    expect(service(), same(own));
    expect(c.read(roomBrowseProvider), isNotNull);
    c.read(roomLibraryModeProvider.notifier).select(LibrarySource.host);
    expect(id(), fakeRoomServerId);
  });

  test('leaving restores the own library, untouched', () async {
    c = await make(fakeGuestState());
    final before = c.read(musicServiceControllerProvider).value;
    guest.value = null;
    expect(id(), _own);
    expect(service(), same(own));
    expect(c.read(roomBrowseProvider), isNull);
    // The controller was never rebuilt nor written: same servers, same
    // current one.
    expect(controller.builds, 1);
    expect(c.read(musicServiceControllerProvider).value, same(before));
    expect(before!.servers.map((s) => s.id), [_own]);
  });

  test('a new room starts on the host library', () async {
    c = await make(fakeGuestState());
    c.read(roomLibraryModeProvider.notifier).select(LibrarySource.own);
    guest.value = null;
    guest.value = fakeGuestState();
    expect(c.read(roomLibrarySourceProvider), LibrarySource.host);
    expect(id(), fakeRoomServerId);
  });

  test('no room mode with an older host, or with browsing off', () async {
    c = await make(fakeGuestState(caps: null));
    expect(id(), _own);
    expect(c.read(roomBrowseProvider), isNull);

    guest.value = fakeGuestState(live: const RoomLibraryShare(browse: false));
    expect(id(), _own);
    expect(service(), same(own));

    // Turned on again mid-room.
    guest.value = fakeGuestState();
    expect(id(), fakeRoomServerId);
  });

  test('playlists follow the host setting', () async {
    c = await make(fakeGuestState());
    expect(c.read(roomBrowseProvider)!.playlists, isFalse);
    guest.value = fakeGuestState(live: const RoomLibraryShare(playlists: true));
    expect(c.read(roomBrowseProvider)!.playlists, isTrue);
  });

  test('listens are never recorded under the room library', () async {
    final db = LocalMusicDatabase.forTesting(native.NativeDatabase.memory());
    addTearDown(db.close);
    c = await make(fakeGuestState(), db: db);
    expect(id(), fakeRoomServerId);
    await c
        .read(playEventStoreProvider)
        .record(PlayEvent(trackId: 't1', startedAt: DateTime(2026)));
    final rows = await db
        .customSelect(
          'SELECT server_id FROM play_events WHERE server_id = ?',
          variables: [Variable.withString(fakeRoomServerId)],
        )
        .get();
    expect(rows, isEmpty);
    final all = await db
        .customSelect('SELECT server_id FROM play_events')
        .get();
    expect(all.map((r) => r.read<String>('server_id')), [_own]);
  });
}
