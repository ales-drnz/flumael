// A heart the server did not take is put back as it was: its date, and the
// server it was changed on.
import 'dart:async';

import 'package:flumael/infrastructure/downloads/download_failure.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';

class _Refusing extends FakeMusicService {
  Completer<void>? held;

  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) async {
    await held?.future;
    throw const DownloadStatusException(403);
  }
}

class _Server extends Notifier<String> {
  @override
  String build() => 'a';
  void use(String id) => state = id;
}

final _server = NotifierProvider<_Server, String>(_Server.new);

const _song = MediaEntity(
  id: 's1',
  name: 'One',
  type: MediaItemType.song,
  isFavorite: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Refusing music;
  late ProviderContainer c;
  late LocalMusicDatabase db;
  setUp(() async {
    db = memoryDatabase();
    SharedPreferences.setMockInitialValues({
      FavoritesRepository.prefKeyOf('a'): [
        's1|2024-05-01T10:00:00.000',
        's2|2026-11-01T10:00:00.000',
      ],
    });
    music = _Refusing();
    c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        ownServerIdProvider.overrideWith((ref) => ref.watch(_server)),
        ownMusicServiceProvider.overrideWithValue(music),
        localMusicDatabaseProvider.overrideWithValue(db),
      ],
    );
    c.listen(favoritesRepositoryProvider, (_, _) {});
  });
  tearDown(() => c.dispose());

  test('a heart the server will not take off keeps its day', () async {
    await expectLater(
      toggleFavoriteIn(c, _song),
      throwsA(isA<DownloadStatusException>()),
    );
    expect(
      c.read(favoritesRepositoryProvider).favoritedAt['s1'],
      DateTime(2024, 5, 1, 10),
    );
  });

  test('nor does it land among those of the server chosen since', () async {
    music.held = Completer();
    final toggled = toggleFavoriteIn(c, _song).catchError((Object _) => false);
    c.read(_server.notifier).use('b');
    await pumpEventQueue();
    expect(c.read(favoritesRepositoryProvider).favoritedAt, isEmpty);
    music.held!.complete();
    await toggled;
    expect(c.read(favoritesRepositoryProvider).favoritedAt, isEmpty);

    // Back on the first, and for its songs still in the queue.
    final day = DateTime(2024, 5, 1, 10);
    final queued = c.read(favoritesOfServerProvider('a'));
    expect(queued.favoritedAt['s1'], day);
    expect(queued.effectiveFavorite('s1'), isTrue);
    c.read(_server.notifier).use('a');
    await pumpEventQueue();
    final back = c.read(favoritesRepositoryProvider);
    expect(back.favoritedAt['s1'], day);
    expect(back.unfavoritedThisSession, isEmpty);
  });

  test('one that could not be added leaves nothing', () async {
    const other = MediaEntity(
      id: 's3',
      name: 'Three',
      type: MediaItemType.song,
    );
    await expectLater(
      toggleFavoriteIn(c, other),
      throwsA(isA<DownloadStatusException>()),
    );
    final now = c.read(favoritesRepositoryProvider);
    expect(now.favoritedAt.keys, ['s1', 's2']);
    expect(now.entities, isEmpty);
    expect(now.unfavoritedThisSession, isEmpty);
  });
}
