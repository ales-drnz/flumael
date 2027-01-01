// A heart changed while the server is away stays as it is, over a restart too,
// and the server hears of it later: once, the last word only.
import 'dart:async';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:flumael/infrastructure/downloads/download_failure.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/unsent_hearts_sender.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';

class _Service extends FakeMusicService {
  Object? failure = const SocketException('away');
  Completer<void>? held;
  final told = <(String, bool)>[];

  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) async {
    final fails = failure;
    await held?.future;
    if (fails != null) throw fails;
    told.add((itemId, isFavorite));
  }
}

class _Network extends DeviceNetwork {
  final back = StreamController<void>.broadcast();
  @override
  Stream<void> get connections => back.stream;
}

const _song = MediaEntity(id: 's1', name: 'One', type: MediaItemType.song);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Service music;
  late _Network network;
  late ProviderContainer c;
  late LocalMusicDatabase db;
  late SharedPreferences prefs;

  /// The app, opened; [away] with no way to the server since the start.
  void open({bool away = false}) {
    c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(db),
        deviceNetworkProvider.overrideWithValue(network),
        ownServerIdProvider.overrideWithValue('a'),
        ownMusicServiceProvider.overrideWithValue(
          away ? NullMusicService() : music,
        ),
      ],
    )..listen(favoritesRepositoryProvider, (_, _) {});
    c.read(unsentHeartsSenderProvider);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = memoryDatabase();
    music = _Service();
    network = _Network();
    open();
    await pumpEventQueue();
  });
  tearDown(() {
    UnsentHeartsSender.again = const Duration(minutes: 10);
    c.dispose();
  });

  /// Out, with no connection.
  Future<void> tapped() async {
    expect(await toggleFavoriteIn(c, _song), isFalse);
    await pumpEventQueue();
  }

  bool loved() => c.read(favoritesRepositoryProvider).effectiveFavorite('s1');
  Future<int> waiting() async =>
      (await db.select(db.unsentHearts).get()).length;

  test('it stays, and is told when a connection is back', () async {
    expect(await toggleFavoriteIn(c, _song), isFalse);
    expect(loved(), isTrue);
    expect(await waiting(), 1);

    music.failure = null;
    network.back.add(null);
    await pumpEventQueue();
    expect(music.told, [('s1', true)]);
    expect(await waiting(), 0);
    expect(loved(), isTrue);
  });

  test('only the last word is told', () async {
    await tapped();
    await tapped();
    expect(loved(), isFalse);
    expect(await waiting(), 1);
    music.failure = null;
    network.back.add(null);
    await pumpEventQueue();
    expect(music.told, [('s1', false)]);
  });

  test('it is there after a restart, and told then', () async {
    await tapped();
    c.dispose();
    open(away: true);
    await pumpEventQueue();
    expect(loved(), isTrue);
    expect(c.read(favoritesRepositoryProvider).entities['s1']?.name, 'One');
    expect(await waiting(), 1);
    c.dispose();
    music.failure = null;
    open();
    await pumpEventQueue();
    expect(music.told, [('s1', true)]);
    expect(await waiting(), 0);
  });

  test('one taken off is still off after a restart', () async {
    const kept = MediaEntity(
      id: 's1',
      name: 'One',
      type: MediaItemType.song,
      isFavorite: true,
    );
    await toggleFavoriteIn(c, kept);
    c.dispose();
    open();
    await pumpEventQueue();
    expect(
      c
          .read(favoritesRepositoryProvider)
          .effectiveFavorite('s1', serverIsFavorite: true),
      isFalse,
    );
  });

  test('with no service since the launch it waits too', () async {
    c.dispose();
    open(away: true);
    await pumpEventQueue();
    expect(await toggleFavoriteIn(c, _song), isFalse);
    expect(loved(), isTrue);
    expect(await waiting(), 1);
  });

  test('what the server says meanwhile does not undo it', () async {
    await tapped();
    // Of a while ago: what the server lacks of those is let go.
    c.dispose();
    await prefs.setStringList(FavoritesRepository.prefKeyOf('a'), [
      's1|2024-05-01T10:00:00.000',
      's2|2024-05-01T10:00:00.000',
    ]);
    open();
    await pumpEventQueue();
    final repo = c.read(favoritesRepositoryProvider.notifier);
    repo.applyServerFavorite('s1', false);
    // It has none.
    await repo.followServer(NullMusicService());
    expect(c.read(favoritesRepositoryProvider).favoritedAt.keys, ['s1']);
  });

  test('refused for good, it is taken back', () async {
    await tapped();
    music.failure = const DownloadStatusException(404);
    network.back.add(null);
    await pumpEventQueue();
    expect(loved(), isFalse);
    expect(await waiting(), 0);
  });

  test('a server that fails is asked again later', () async {
    UnsentHeartsSender.again = const Duration(milliseconds: 20);
    await tapped();
    music.failure = const JellyfinException(
      'busy',
      type: JellyfinErrorType.serverError,
      statusCode: 503,
    );
    network.back.add(null);
    await pumpEventQueue();
    expect(await waiting(), 1);
    expect(loved(), isTrue);
    music.failure = null;
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await pumpEventQueue();
    expect(music.told, [('s1', true)]);
  });

  test('a change during a send is told after it', () async {
    await tapped();
    music
      ..failure = null
      ..held = Completer();
    network.back.add(null);
    await pumpEventQueue();
    final off = toggleFavoriteIn(c, _song);
    await pumpEventQueue();
    expect(loved(), isFalse);
    music.held!.complete();
    expect(await off, isTrue);
    await pumpEventQueue();
    expect(music.told, [('s1', true), ('s1', false)]);
    expect(await waiting(), 0);
  });
}
