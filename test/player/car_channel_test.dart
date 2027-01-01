import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed_store.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/player/car/car_channel.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart' show FakeRoomGuest;
import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';
import '../helpers/memory_path_provider.dart';
import 'player_harness.dart'
    show FakeEngine, FakePlayer, QuietDownloads, paused;

const _channel = MethodChannel('flumael/car');

class _Playback implements PlaybackService {
  @override
  final FakeEngine player = FakeEngine();
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(paused);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Saved implements QueuePersistence {
  @override
  Future<void> get restored async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Server extends FakeMusicService {
  final toggled = <(String, bool)>[];
  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) async =>
      toggled.add((itemId, isFavorite));
}

class _Here extends FavouritesPlace {
  @override
  bool build() => false;
}

class _Pins extends PinsController {
  @override
  List<MediaEntity>? build() => const [];
}

class _Downloads extends QuietDownloads {
  @override
  Future<MediaEntity?> savedTrack(String itemId) async => null;
  @override
  List<MediaEntity> downloadedTracksSync() => const [];
  @override
  Future<List<AlbumSnapshot>> getAllAlbumSnapshots() async =>
      broken ? throw StateError('a broken disk') : const [];
  static bool broken = false;
}

class _Player extends FakePlayer {
  _Player() : super(paused);
  final modes = <Object>[];

  @override
  void play() => calls.add('play');
  @override
  void setShuffle(bool enabled) => modes.add(enabled);
  @override
  void setRepeat(TrackRepeatMode mode) => modes.add(mode);
}

PlayableTrack _track(String id, {String server = 's1'}) => PlayableTrack(
  track: MediaEntity(id: id, name: 'Song $id', type: MediaItemType.song),
  mediaId: 'http://server/$id',
  playSessionId: id,
  playbackSource: 'Streaming',
  serverId: server,
);

final _car = Provider<int>((ref) => 0);

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late List<MethodCall> told;
  late _Playback playback;
  late _Server server;
  late _Player player;
  late FakeRoomGuest guest;
  late ProviderContainer container;

  Future<void> settle([int ms = 250]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  setUp(() async {
    final root = installMemoryPathProvider();
    addTearDown(() => removeMemoryPathProvider(root));
    CarChannel.debugSupported = true;
    CarChannel.together = const Duration(milliseconds: 20);
    told = [];
    messenger.setMockMethodCallHandler(_channel, (call) async {
      told.add(call);
      return null;
    });
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    playback = _Playback();
    server = _Server();
    player = _Player();
    guest = FakeRoomGuest();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        playbackServiceProvider.overrideWithValue(playback),
        queuePersistenceProvider.overrideWithValue(_Saved()),
        ownServerIdProvider.overrideWithValue('s1'),
        ownMusicServiceProvider.overrideWithValue(server),
        collectionLibraryProvider.overrideWithValue(null),
        favouritesOnDeviceProvider.overrideWith(_Here.new),
        downloadServiceProvider.overrideWith(_Downloads.new),
        pinsProvider.overrideWith(_Pins.new),
        roomGuestProvider.overrideWith(() => guest),
        deviceOfflineProvider.overrideWith((ref) => Stream.value(false)),
        _car.overrideWith((ref) {
          initCar(ref, player);
          return 0;
        }),
      ],
    )..read(_car);
  });

  tearDown(() {
    container.dispose();
    CarChannel.debugSupported = null;
    messenger.setMockMethodCallHandler(_channel, null);
  });

  Future<Object?> ask(String method, [Object? arguments]) async {
    ByteData? answer;
    await messenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      (data) => answer = data,
    );
    final given = answer;
    return given == null ? #absent : _channel.codec.decodeEnvelope(given);
  }

  List<Object?> of(String method) => [
    for (final call in told)
      if (call.method == method) call.arguments,
  ];

  Future<void> feed() => ForYouFeedStore(() => 's1').save(
    ForYouFeed(
      serverId: 's1',
      day: 1,
      listens: 0,
      mixes: [
        ForYouMixResult(
          id: 'a',
          kind: MixKind.dailyMix,
          title: 'Mix a',
          artists: const ['One'],
          tracks: [_track('1').track],
          coverAlbumIds: const ['x'],
        ),
      ],
    ),
  );

  test('says hello, and no more until it is asked', () async {
    playback.current.add(_track('1'));
    await settle();
    expect(told.map((c) => c.method), ['hello']);
  });

  test('answers a list as the contract has it', () async {
    await feed();
    final answer = await ask('children', {'id': 'mix/s1/a', 'limit': 50});
    expect(answer, {
      'items': [
        {
          'id': 'mix/s1/a/1/0',
          'title': 'Song 1',
          'subtitle': null,
          'art': isA<String>(),
          'icon': null,
          'kind': 'play',
          'style': 'row',
          'section': null,
        },
      ],
      'error': null,
      'empty': isA<String>(),
    });
  });

  test('what is broken or unknown never throws', () async {
    _Downloads.broken = true;
    addTearDown(() => _Downloads.broken = false);
    final root = await ask('children', {'id': 'root'}) as Map;
    expect(root['items'], isEmpty);
    expect(root['error'], isA<String>());
    for (final arguments in <Object?>[null, 'root', 7, <Object?>[], {}]) {
      expect((await ask('children', arguments) as Map)['items'], isEmpty);
      expect(await ask('play', arguments), false);
      expect(await ask('cover', arguments), isNull);
    }
    expect(await ask('erase'), #absent);
  });

  test('tells what plays, and turns its heart', () async {
    await ask('children', {'id': 'root'});
    await settle();
    expect(of('state').single, {
      'favourite': false,
      'canFavourite': false,
      'playingId': null,
    });
    expect(await ask('favourite'), false, reason: 'nothing plays');

    container
        .read(queueSourceProvider.notifier)
        .set(const QueueSource.mix(id: 'a', name: 'Mix a', serverId: 's1'));
    playback.current.add(_track('1'));
    await settle();
    expect(of('state').last, {
      'favourite': false,
      'canFavourite': true,
      'playingId': 'mix/s1/a/1/0',
    });

    expect(await ask('favourite'), true);
    await settle();
    expect((of('state').last! as Map)['favourite'], true);
    expect(server.toggled, [('1', true)]);
    expect(
      container.read(favoritesRepositoryProvider).effectiveFavorite('1'),
      isTrue,
    );

    // Another server's: its heart is not this one's to turn.
    playback.current.add(_track('2', server: 's2'));
    await settle();
    expect(of('state').last, {
      'favourite': false,
      'canFavourite': false,
      'playingId': null,
    });
    expect(await ask('favourite'), false);
  });

  test('shuffle and repeat are set, but not in a host\'s room', () async {
    expect(await ask('shuffle', {'on': true}), false, reason: 'no queue');
    playback.current.add(_track('1'));
    expect(await ask('shuffle', {'on': true}), true);
    for (final mode in ['off', 'all', 'one']) {
      expect(await ask('repeat', {'mode': mode}), true);
    }
    expect(await ask('shuffle', {'on': 'yes'}), false);
    expect(await ask('repeat', {'mode': 'twice'}), false);
    guest.value = const RoomGuestState(
      phase: RoomGuestPhase.joined,
      address: RoomAddress('10.0.0.9', 45654),
    );
    expect(await ask('shuffle', {'on': false}), false);
    expect(await ask('repeat', {'mode': 'one'}), false);
    expect(player.modes, [
      true,
      TrackRepeatMode.off,
      TrackRepeatMode.all,
      TrackRepeatMode.one,
    ]);
  });

  test('the same song twice in a row moves the mark', () async {
    await ask('children', {'id': 'root'});
    container
        .read(queueSourceProvider.notifier)
        .set(const QueueSource.mix(id: 'a', name: 'Mix a', serverId: 's1'));
    playback.queue.add([_track('1'), _track('1')]);
    playback.current.add(_track('1'));
    await settle();
    expect((of('state').last! as Map)['playingId'], 'mix/s1/a/1/0');
    playback.snapshot.add(paused.copyWith(queueIndex: 1));
    await settle();
    expect((of('state').last! as Map)['playingId'], 'mix/s1/a/1/1');
  });

  test('a list that was opened is told of when it changes', () async {
    await feed();
    await ask('children', {'id': 'forYou/s1'});
    await settle();
    expect(of('changed'), isEmpty);
    await feed();
    await settle();
    expect(of('changed'), [
      {'id': 'forYou/s1'},
    ]);
  });

  test('a removed server is told of at once', () async {
    await feed();
    await ask('children', {'id': 'root'});
    await ask('children', {'id': 'forYou/s1'});
    await container.read(serverPurgeHooksProvider).run('s1');
    await settle();
    expect(of('changed'), [
      {'id': 'root'},
    ]);
    expect(
      (await ask('children', {'id': 'root'}) as Map)['error'],
      'No music has been added yet.',
    );
  });

  test('a voice is heard with the names of the contract', () async {
    await feed();
    playback.current.add(_track('0'));
    final asked = {
      'query': 'mix a',
      for (final f in ['title', 'artist', 'album', 'playlist', 'genre'])
        f: null,
    };
    expect(await ask('search', asked), true);
    expect(player.calls, contains('album 1'));
    expect(await ask('search', {'query': null}), true);
    expect(player.calls.last, 'play');
  });

  test('why nothing plays is said before the answer', () async {
    expect(await ask('play', {'id': 'mix/s1/gone'}), false);
    expect(of('problem'), [
      {'text': "This can't be played right now."},
    ]);
  });
}
