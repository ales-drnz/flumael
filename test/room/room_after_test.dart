import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/player/audio/core/mpv_player.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/own_track_factory.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_pictures.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';

import '../friends/friend_fakes.dart';
import 'room_fakes.dart';

/// A song of one's own after a room, and one that does not open, on the real
/// engine with no sound card: only it tells whether music goes on.

/// A minute of silence.
void _wav(String path) {
  const rate = 8000, bytes = rate * 60 * 2;
  final h = ByteData(44);
  void text(int at, String v) {
    for (var i = 0; i < v.length; i++) {
      h.setUint8(at + i, v.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  h.setUint32(4, 36 + bytes, Endian.little);
  text(8, 'WAVEfmt ');
  h
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  h.setUint32(40, bytes, Endian.little);
  File(path).writeAsBytesSync([...h.buffer.asUint8List(), ...Uint8List(bytes)]);
}

class _Door implements RoomHostDelegate {
  _Door(this.audio);
  final Future<RoomAudio?> Function() audio;
  @override
  Future<RoomAdmission> admit(RoomJoinRequest r) async =>
      const RoomAdmit(RoomPermissions.all);
  @override
  void onIntent(String memberId, RoomIntent intent) {}
  @override
  Future<Object?> onRequest(
    String memberId,
    String op,
    Map<String, dynamic> args,
  ) async => null;
  @override
  Future<RoomAudio?> openAudio(String itemId) => audio();
  @override
  Future<Uint8List?> artwork(String itemId, String? albumId) async => null;
  @override
  void onMembersChanged() {}
}

class _Me extends RoomSettingsController {
  @override
  RoomSettings build() =>
      const RoomSettings(displayName: 'Marco', askBeforeJoin: false);
}

Player? _engine() {
  try {
    return Player();
  } catch (_) {
    // No library of the engine where the tests run.
    return null;
  }
}

Future<void> _until(FutureOr<bool> Function() done, String what) async {
  final clock = Stopwatch()..start();
  while (!await done()) {
    if (clock.elapsed > const Duration(seconds: 10)) fail('never: $what');
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  final probe = _engine();
  final skip = probe == null ? 'no engine here' : null;
  unawaited(probe?.dispose());

  late Directory dir;
  late String song;
  late Player player;
  late PlaybackService service;
  late ProviderContainer container;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('flumael_after');
    song = '${dir.path}/song.wav';
    _wav(song);
    player = Player();
    await player.setRawProperty('ao', 'null');
    service = PlaybackService.withEngine(MpvPlayer.withPlayer(player));
    await service.attach();
    final me = await RoomIdentity.ephemeral();
    container = ProviderContainer(
      overrides: [
        playbackServiceProvider.overrideWithValue(service),
        roomIdentityProvider.overrideWith((ref) async => me),
        roomSettingsControllerProvider.overrideWith(_Me.new),
        roomPicturesProvider.overrideWithValue(FakeRoomPictures()),
        friendsControllerProvider.overrideWith(FakeFriends.new),
        ownServerIdProvider.overrideWith((ref) => 'local'),
        ownMusicServiceProvider.overrideWith((_) => NullMusicService()),
        ownTrackFactoryProvider.overrideWithValue(
          () async => PlayableTrackFactory(
            service: NullMusicService(),
            serverId: 'local',
            wifiQuality: AudioQuality.max,
            mobileQuality: AudioQuality.max,
            transcodingBitrate: TranscodingBitrate.kb256,
            transcodingCodec: AudioCodec.aac,
            isMobile: false,
            isDownloaded: (_) async => true,
            localPath: (_) async => Uri.file(song).toString(),
          ),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await service.dispose();
    dir.deleteSync(recursive: true);
  });

  PlayableTrack own([String? path]) => PlayableTrack(
    track: const MediaEntity(id: 'a', name: 'Own', type: MediaItemType.song),
    mediaId: Uri.file(path ?? song).toString(),
    playSessionId: 's',
    playbackSource: 'Streaming',
    serverId: 'local',
  );

  Duration position() => player.state.playback.position;
  Future<bool> idle() async =>
      await player.getRawProperty('idle-active') == 'yes';

  Future<void> goesOn() async {
    await _until(() => player.state.playback.playing, 'the song plays');
    final from = position();
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(service.playWhenReady, isTrue, reason: 'it did not stop');
    expect(position(), greaterThan(from));
  }

  Future<void> guestThenOwn(
    Future<RoomAudio?> Function() audio, {
    bool hostGoes = false,
  }) async {
    await service.playQueue([own()], at: const Duration(seconds: 20));
    await _until(() => position().inSeconds >= 20, 'the own song');
    final hostId = await RoomIdentity.ephemeral();
    final server = RoomServer(
      identity: hostId,
      delegate: _Door(audio),
      host: RoomMember(
        id: hostId.id,
        name: 'Host',
        color: 0,
        device: 'PC',
        isHost: true,
      ),
      name: 'Evening',
      code: 'K7Q2M9',
    );
    await server.start(port: 0);
    addTearDown(server.close);
    server
      ..setRoom(
        queue: const [
          RoomTrack(key: 'k', itemId: 's', title: 'One', durationMs: 60000),
        ],
      )
      ..publishClock(
        RoomClock(current: 'k', hostMs: server.nowMs, playing: true),
      );
    final guest = container.read(roomGuestProvider.notifier);
    final joining = guest.join([RoomAddress('127.0.0.1', server.port)]);
    await _until(
      () => service.currentEntry?.room?.key == 'k',
      'the song of the room',
    );
    await Future<void>.delayed(const Duration(seconds: 1));
    hostGoes ? await server.close() : await guest.leave();
    await _until(
      () =>
          container.read(roomGuestProvider) == null &&
          service.currentEntry != null &&
          service.currentEntry!.room == null,
      'its own queue back',
    );
    await joining;
    await service.play();
    await goesOn();
    expect(position(), greaterThan(const Duration(seconds: 19)));
  }

  group('after a room its own song plays, and goes on', () {
    test('that played', () => guestThenOwn(() async => FileRoomAudio(song)));
    test('whose song was refused', () => guestThenOwn(() async => null));
    test(
      'whose song never loaded',
      () => guestThenOwn(() => Completer<RoomAudio?>().future),
    );
    test(
      'whose host went away',
      () => guestThenOwn(() => Completer<RoomAudio?>().future, hostGoes: true),
    );
    test('after hosting one first', () async {
      await service.playQueue([own()]);
      final host = container.read(roomHostProvider.notifier);
      await host.start(name: 'Mine');
      await host.end();
      await goesOn();
      await guestThenOwn(() async => FileRoomAudio(song));
    });
  }, skip: skip);

  group('a song that did not open', () {
    late String away;
    late List<int> said;

    setUp(() async {
      away = '${dir.path}/away.wav';
      said = [];
      service.couldNotPlay.listen(said.add);
      await service.playQueue(
        [own(away)],
        play: false,
        at: const Duration(seconds: 20),
      );
      await _until(idle, 'the failure');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(said, isEmpty, reason: 'nobody asked for music');
    });

    test('says so at every Play, and plays once it is back', () async {
      for (var i = 1; i <= 2; i++) {
        await service.play();
        await _until(() => said.length == i, 'failure $i said');
        expect(service.playWhenReady, isFalse);
      }

      File(song).copySync(away);
      await service.play();
      await goesOn();
      expect(position(), greaterThan(const Duration(seconds: 19)));
      expect(said, hasLength(2));
    });

    test('chosen again plays from its start', () async {
      File(song).copySync(away);
      await service.playNow(service.currentEntry!);
      await goesOn();
      expect(position(), lessThan(const Duration(seconds: 15)));
    });

    test('stays paused when Pause comes after Play', () async {
      File(song).copySync(away);
      final playing = service.play();
      await service.pause();
      await playing;
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(service.playWhenReady, isFalse);
    });

    test('is not opened again for a guest', () async {
      File(song).copySync(away);
      await service.setRoomMode(true);
      await service.play();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(await idle(), isTrue);
      expect(said, isEmpty);
    });
  }, skip: skip);
}
