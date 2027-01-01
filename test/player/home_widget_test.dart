import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/favourites/favourites_place.dart';
import 'package:flumael/infrastructure/favourites/unsent_hearts.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed_store.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/home_widget.dart';
import 'package:flumael/player/audio/services/home_widget_mixes.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/no_unsent_hearts.dart';
import 'player_harness.dart';

const _blue = Color(0xFF2A5BD7);
const _channel = MethodChannel('flumael/home_widget');
final _cover = Uint8List.fromList([1, 2, 3]);

class _Playback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(paused);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

PlayableTrack _track(String id, {String server = 's1', String? album}) =>
    PlayableTrack(
      track: MediaEntity(
        id: id,
        name: 'Song $id',
        type: MediaItemType.song,
        artist: 'Somebody',
        albumId: album ?? 'album',
      ),
      mediaId: 'http://server/$id',
      playSessionId: id,
      playbackSource: 'Streaming',
      serverId: server,
    );

/// What the launch before left.
class _Saved implements QueuePersistence {
  final back = Completer<void>();
  @override
  Future<void> get restored => back.future;
  @override
  Duration place = Duration.zero;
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

class _Paths extends PathProviderPlatform {
  _Paths(this.root);
  final Directory root;
  @override
  Future<String?> getApplicationSupportPath() async => root.path;
  @override
  Future<String?> getApplicationCachePath() async => root.path;
}

ForYouMixResult _mix(String id, List<String> albums) => ForYouMixResult(
  id: id,
  kind: MixKind.dailyMix,
  title: 'Mix $id',
  artists: const ['One', 'Two', 'Three', 'Four'],
  tracks: [_track('$id song').track],
  coverAlbumIds: albums,
);

final _widget = Provider<int>((ref) => 0);

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late List<MethodCall> told;
  late List<MethodCall> next;
  late List<MethodCall> mixes;
  late _Playback playback;
  late _Saved saved;
  late ProviderContainer container;
  late FakePlayer player;
  late _Server server;
  late Future<Uint8List?> Function() cover;
  late Future<Color?> Function() color;

  Future<void> settle([int ms = 250]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  setUp(() async {
    HomeWidget.debugSupported = true;
    HomeWidget.patience = const Duration(milliseconds: 100);
    HomeWidget.sounding = const Duration(milliseconds: 600);
    told = [];
    next = [];
    mixes = [];
    cover = () async => _cover;
    color = () async => _blue;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      switch (call.method) {
        case 'hello':
          break;
        case 'upNext':
          next.add(call);
        case 'mixes':
          mixes.add(call);
        default:
          told.add(call);
      }
      return null;
    });
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    playback = _Playback();
    player = FakePlayer(paused);
    server = _Server();
    HomeWidgetMixes.launch = const Duration(hours: 1);
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackServiceProvider.overrideWithValue(playback),
        ownServerIdProvider.overrideWithValue('s1'),
        unsentHeartsProvider.overrideWithValue(NoUnsentHearts()),
        ownMusicServiceProvider.overrideWithValue(server),
        favouritesOnDeviceProvider.overrideWith(_Here.new),
        queuePersistenceProvider.overrideWithValue(saved = _Saved()),
        currentServerIdProvider.overrideWithValue('s1'),
        artworkBytesProvider.overrideWith((ref, ArtworkRef art) => cover()),
        coverColorProvider.overrideWith((ref, art) => color()),
        _widget.overrideWith((ref) {
          initHomeWidget(ref, player);
          return 0;
        }),
      ],
    )..read(_widget);
  });

  tearDown(() {
    container.dispose();
    HomeWidget.debugSupported = null;
    messenger.setMockMethodCallHandler(_channel, null);
  });

  Map<Object?, Object?> last() => told.last.arguments as Map<Object?, Object?>;

  Future<Object?> press(String name) async {
    final answer = Completer<Object?>();
    await messenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(MethodCall(name)),
      (data) => answer.complete(_channel.codec.decodeEnvelope(data!)),
    );
    return answer.future;
  }

  test('a song is told once, with its cover and colours', () async {
    playback.current.add(_track('1'));
    playback.snapshot.add(playing);
    await settle();
    expect(told, hasLength(1));
    expect(last()['title'], 'Song 1');
    expect(last()['artist'], 'Somebody');
    expect(last()['playing'], true);
    expect(last()['cover'], _cover);
    expect(last()['colours'], HomeWidget.coloursOf(_blue));

    // Buffering, a new length: nothing the widget shows.
    playback.snapshot.add(buffering);
    playback.current.add(_track('1').copyWith(lyrics: 'la'));
    await settle();
    expect(told, hasLength(1));

    playback.snapshot.add(paused);
    await settle();
    expect(last()['playing'], false);
    expect(last().containsKey('cover'), isFalse, reason: 'the same cover');
  });

  test('a slow cover does not hold the song back', () async {
    final slow = Completer<Uint8List?>();
    cover = () => slow.future;
    playback.current.add(_track('1'));
    await settle();
    expect(told, hasLength(1));
    expect(last()['cover'], isNull);
    slow.complete(_cover);
    await settle();
    expect(told, hasLength(2));
    expect(last()['cover'], _cover);
  });

  test('a colour that does not come leaves the cover', () async {
    // iOS with the app out of sight: what the engine decodes waits there.
    final never = Completer<Color?>();
    color = () => never.future;
    playback.current.add(_track('1'));
    await settle(400);
    expect(last()['cover'], _cover);
    expect(last()['colours'], HomeWidget.coloursOf(null));
    never.complete(_blue);
    await settle();
    expect(last()['colours'], HomeWidget.coloursOf(_blue));
    expect(last().containsKey('cover'), isFalse, reason: 'the same cover');
  });

  test('a cover that did not come is told of when it does', () async {
    // The app has just started, and its server does not answer yet.
    cover = () async => null;
    playback.current.add(_track('1'));
    await settle();
    expect(last()['cover'], isNull);
    final art = _track('1').track.toArtworkRef('s1')!;
    // What `ArtworkRetries` does for a cover that is listened to.
    cover = () async => _cover;
    container.invalidate(artworkBytesProvider(art));
    await settle();
    expect(told, hasLength(2));
    expect(last()['cover'], _cover);
  });

  test('a cover that fails does not hold the next song back', () async {
    cover = () async => throw StateError('no');
    playback.current.add(_track('1'));
    await settle(400);
    expect(last()['title'], 'Song 1');
    expect(last()['cover'], isNull);
    cover = () async => _cover;
    playback.current.add(_track('2', album: 'other'));
    await settle();
    expect(last()['title'], 'Song 2');
    expect(last()['cover'], _cover);
  });

  test('what is up next is told after the song, and when it changes', () async {
    final queue = [for (var i = 1; i <= 9; i++) _track('$i')];
    playback.queue.add(queue);
    playback.current.add(queue[1]);
    playback.snapshot.add(playing.copyWith(queueIndex: 1));
    await settle();
    List<Object?> ids() => [
      for (final song in next.last.arguments as List)
        (song as Map<Object?, Object?>)['id'],
    ];
    expect(next, hasLength(1));
    expect(ids(), ['3', '4', '5', '6', '7'], reason: 'as many as fit');
    expect((next.last.arguments as List).first, {
      'id': '3',
      'title': 'Song 3',
      'artist': 'Somebody',
      'cover': _cover,
    });

    playback.snapshot.add(paused.copyWith(queueIndex: 1));
    await settle();
    expect(next, hasLength(1), reason: 'a pause changes nothing of it');

    playback.queue.add(queue.sublist(0, 3));
    await settle();
    expect(ids(), ['3']);

    expect(await press('jump:3'), true);
    expect(player.calls, ['skip 2', 'play']);
    expect(await press('jump:8'), true, reason: 'no longer in the queue');
    expect(player.calls, hasLength(2));
  });

  test('the heart is told, and turns', () async {
    playback.current.add(_track('1'));
    await settle();
    expect(last()['favourite'], false);
    container
        .read(favoritesRepositoryProvider.notifier)
        .setFavorite(_track('1').track, true);
    await settle();
    expect(last()['favourite'], true);
    expect(last().containsKey('cover'), isFalse);

    expect(await press('favourite'), true);
    await settle();
    expect(last()['favourite'], false);
    expect(server.toggled, [('1', false)]);

    // One of a server no longer in use has none to press.
    playback.current.add(_track('2', server: 's2'));
    await settle();
    expect(last()['favourite'], isNull);
    expect(await press('favourite'), true);
    expect(server.toggled, hasLength(1));
  });

  test('an emptied queue leaves the last song, at rest', () async {
    await settle();
    expect(told, isEmpty, reason: 'nothing to say at launch');
    playback.current.add(_track('1'));
    await settle();
    playback.current.add(null);
    await settle();
    expect(told.last.method, 'rest');
  });

  test('the buttons act on the player, or say there is nothing', () async {
    saved.back.complete();
    expect(await press('play'), false);
    playback.current.add(_track('1'));
    expect(await press('play'), true);
    expect(await press('pause'), true);
    expect(await press('next'), true);
    expect(await press('previous'), true);
    expect(player.calls, ['play', 'pause', 'next', 'previous']);
  });

  test('a press that started the app waits for the queue left', () async {
    final answer = press('play');
    await settle();
    expect(player.calls, isEmpty);
    playback.current.add(_track('1'));
    saved.back.complete();
    expect(await answer, true);
    expect(player.calls, ['play']);
  });

  test('Play is answered once it is heard, or after a while', () async {
    playback.current.add(_track('1'));
    saved.back.complete();
    var answered = false;
    final heard = press('play').whenComplete(() => answered = true);
    await settle();
    expect(player.calls, ['play']);
    expect(answered, isFalse, reason: 'the system would put the app to sleep');
    playback.snapshot.add(playing);
    expect(await heard, true);

    // One that takes too long is on its way all the same.
    playback.snapshot.add(paused);
    expect(await press('play'), true);
  });

  test('where a pause left it is told, and not while it plays', () async {
    saved.place = const Duration(minutes: 1, seconds: 23);
    playback.current.add(_track('1'));
    playback.snapshot.add(playing);
    await settle();
    expect(last()['at'], 0);
    playback.snapshot.add(paused);
    await settle();
    expect(last()['at'], 83);
  });

  test('the mixes are told when they are saved, and one plays', () async {
    final root = Directory.systemTemp.createTempSync('home_widget_test');
    addTearDown(() => root.deleteSync(recursive: true));
    PathProviderPlatform.instance = _Paths(root);
    ServerStoragePaths.resetRootsForTesting();
    addTearDown(ServerStoragePaths.resetRootsForTesting);
    saved.back.complete();

    await ForYouFeedStore(() => 's1').save(
      ForYouFeed(
        serverId: 's1',
        day: 1,
        listens: 0,
        mixes: [
          _mix('a', ['x', 'y']),
          _mix('b', ['x', 'z']),
        ],
      ),
    );
    await settle();
    final arguments = mixes.single.arguments as Map<Object?, Object?>;
    expect(arguments['server'], 's1');
    expect((arguments['mixes']! as List).first, {
      'id': 'a',
      'title': 'Mix a',
      'artists': 'One, Two, Three',
      'cover': _cover,
      'colours': HomeWidget.coloursOf(_blue),
    });

    // The player here puts nothing in the queue: only what it is asked.
    await press('mix:b');
    expect(player.calls, ['album b song']);
    expect(await press('mix:gone'), false);
  });

  test('a removed server leaves nothing, though its song goes on', () async {
    playback.current.add(_track('1'));
    await settle();
    await container.read(serverPurgeHooksProvider).run('s1');
    expect(told.last.method, 'forget');
    expect(told.last.arguments, 's1');
    playback.snapshot.add(playing);
    await settle();
    expect(told.last.method, 'forget');
    playback.current.add(_track('2', server: 's2'));
    await settle();
    expect(last()['title'], 'Song 2');
  });

  test('without a cover it has the colours of the player with none', () {
    // In the order of `HomeWidget.coloursOf`.
    String hex(int argb) =>
        argb.toRadixString(16).toUpperCase().padLeft(8, '0').substring(2);
    final shared = {
      'home_widget': (HomeWidget.coloursOf(null), 'NowPlaying'),
      // The mixes stand on the app's own page.
      'home_mixes': (
        [
          for (final t in [FlumaelTokens.light, FlumaelTokens.dark])
            for (final color in [
              t.ground,
              t.onSurface,
              t.inkMuted,
              t.primary,
              t.onPrimary,
              t.surfaceContainerHigh,
            ])
              color.toARGB32(),
        ],
        'Mixes',
      ),
    };
    const names = ['ground', 'ink', 'soft', 'action', 'on_action', 'fill'];
    for (final MapEntry(key: widget, value: (colours, file))
        in shared.entries) {
      for (final (i, dir) in ['values', 'values-night'].indexed) {
        final xml = File(
          'android/app/src/main/res/$dir/home_widget_colors.xml',
        ).readAsStringSync();
        for (final (j, name) in names.indexed) {
          final color = hex(colours[i * 6 + j]);
          expect(xml, contains('<color name="${widget}_$name">#$color<'));
        }
      }
      final swift = File('ios/Shared/$file.swift').readAsStringSync();
      final told = RegExp(
        'neutral: \\[UInt32\\] = \\[([^\\]]+)\\]',
      ).firstMatch(swift)![1]!;
      expect([
        for (final m in RegExp('0xFF(\\w{6})').allMatches(told)) m[1],
      ], colours.map(hex));
    }
  });
}
