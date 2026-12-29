import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/home_widget.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

final _widget = Provider<int>((ref) => 0);

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late List<MethodCall> told;
  late _Playback playback;
  late _Saved saved;
  late ProviderContainer container;
  late FakePlayer player;
  late Future<Uint8List?> Function() cover;
  late Future<Color?> Function() color;

  Future<void> settle([int ms = 250]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  setUp(() async {
    HomeWidget.debugSupported = true;
    HomeWidget.patience = const Duration(milliseconds: 100);
    HomeWidget.sounding = const Duration(milliseconds: 600);
    told = [];
    cover = () async => _cover;
    color = () async => _blue;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      if (call.method != 'hello') told.add(call);
      return null;
    });
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    playback = _Playback();
    player = FakePlayer(paused);
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackServiceProvider.overrideWithValue(playback),
        ownServerIdProvider.overrideWithValue('s1'),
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
    expect(player.calls, ['play', 'pause', 'next']);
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
    final colours = HomeWidget.coloursOf(null);
    const names = ['ground', 'ink', 'soft', 'action', 'on_action', 'fill'];
    for (final (i, dir) in ['values', 'values-night'].indexed) {
      final xml = File(
        'android/app/src/main/res/$dir/home_widget_colors.xml',
      ).readAsStringSync();
      for (final (j, name) in names.indexed) {
        expect(
          xml,
          contains(
            '<color name="home_widget_$name">#${hex(colours[i * 6 + j])}<',
          ),
        );
      }
    }
    final swift = File('ios/Shared/NowPlaying.swift').readAsStringSync();
    for (final c in colours) {
      expect(swift, contains('0xFF${hex(c)}'));
    }
  });
}
