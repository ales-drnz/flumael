import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/own_track_factory.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/player/room/room_pictures.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';

import 'room_fakes.dart';

/// Leaving a room puts the guest's own queue back, rebuilt.
///
/// The `PlayableTrack`s set aside on joining cannot be used again: their stream
/// URLs carry Plex transcode sessions, and a session lives only as long as its
/// track is queued. The room's queue replaces them and the sessions are reaped.

class _Player implements Player {
  @override
  PlayerState get state => const PlayerState();
  @override
  final PlayerStream stream = _PlayerStream();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _PlayerStream implements PlayerStream {
  @override
  Stream<PlayerError> get error => const Stream.empty();
  @override
  Stream<Duration> get duration => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Playback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  @override
  final Player player = _Player();
  @override
  Duration position = const Duration(seconds: 95);
  @override
  bool pitchCorrection = true;

  final played = <({List<PlayableTrack> tracks, int index, Duration? at})>[];
  final roomModes = <bool>[];
  final normalSpeed = <bool>[];
  @override
  List<int>? startRanks;
  @override
  List<String>? startOrder;

  @override
  Future<void> holdNormalSpeed(bool on) async => normalSpeed.add(on);
  @override
  Future<void> setRepeat(TrackRepeatMode mode) async =>
      snapshot.add(snapshot.value.copyWith(repeatMode: mode));
  @override
  Future<void> skipToIndex(int index) async {
    skipped.add(index);
    current.add(queue.value[index]);
    snapshot.add(snapshot.value.copyWith(queueIndex: index));
  }

  final skipped = <int>[];

  /// Runs as the player goes into room mode: the guest is halfway in.
  void Function()? onRoomMode;

  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<void> get seekCompletedStream => const Stream.empty();
  @override
  Future<void> pause() async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> setRate(double rate) async {}
  @override
  Future<void> setPitchCorrection(bool on) async => pitchCorrection = on;
  @override
  Future<void> setRoomMode(bool on) async {
    roomModes.add(on);
    if (on) onRoomMode?.call();
  }

  /// Holds the taking of an entry out of the queue until it completes.
  Completer<void>? holdRemove;
  final removed = <int>[];
  final added = <String>[];

  @override
  Future<void> removeQueueItem(int index, {int count = 1}) async {
    removed.add(index);
    await holdRemove?.future;
  }

  @override
  Future<void> addAllToQueue(
    List<PlayableTrack> tracks, {
    bool byHand = true,
  }) async => added.addAll([for (final t in tracks) t.itemId]);

  @override
  Future<void> clear() async {
    queue.add(const []);
    current.add(null);
  }

  @override
  Future<void> playQueue(
    List<PlayableTrack> tracks, {
    int index = 0,
    bool play = true,
    Duration? at,
    List<String>? startOrder,
  }) async {
    expect(play, isFalse, reason: 'the queue comes back paused');
    this.startOrder = startOrder;
    played.add((tracks: tracks, index: index, at: at));
    queue.add(tracks);
    current.add(tracks[index]);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Door implements RoomHostDelegate {
  final requests = <RoomJoinRequest>[];

  /// Holds the guest at the door until it completes.
  Completer<void>? hold;

  @override
  Future<RoomAdmission> admit(RoomJoinRequest request) async {
    requests.add(request);
    await hold?.future;
    return const RoomAdmit(RoomPermissions.listenOnly);
  }

  @override
  void onIntent(String memberId, RoomIntent intent) {}
  @override
  Future<Object?> onRequest(
    String memberId,
    String op,
    Map<String, dynamic> args,
  ) async => throw ArgumentError('unknown request $op');
  @override
  Future<RoomAudio?> openAudio(String itemId) async => null;
  @override
  Future<Uint8List?> artwork(String itemId, String? albumId) async => null;
  @override
  void onMembersChanged() {}
}

class _Me extends RoomSettingsController {
  @override
  RoomSettings build() => const RoomSettings(displayName: 'Marco');
}

MediaEntity _song(String id) =>
    MediaEntity(id: id, name: 'Song $id', type: MediaItemType.song);

/// Two pictures: PNGs that hash apart.
final Uint8List _hostPicture = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, //
  0x49, 0x48, 0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1, 1, //
]);
final Uint8List _myPicture = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, //
  0x49, 0x48, 0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1, 2, //
]);

void main() {
  late RoomServer server;
  late _Door door;
  late FakeRoomPictures pictures;
  late _Playback playback;
  late ProviderContainer container;
  String? own;
  var built = 0;

  setUp(() async {
    final hostId = await RoomIdentity.ephemeral();
    final guestId = await RoomIdentity.ephemeral();
    door = _Door();
    pictures = FakeRoomPictures(mine: _myPicture);
    server = RoomServer(
      identity: hostId,
      delegate: door,
      host: RoomMember(
        id: hostId.id,
        name: 'Filip',
        color: 0,
        device: 'PC',
        isHost: true,
        avatarKey: friendImageKeyOfBytes(_hostPicture),
      ),
      name: 'Serata',
      code: 'K7Q2M9',
      readAvatar: (key) async =>
          key == friendImageKeyOfBytes(_hostPicture) ? _hostPicture : null,
    );
    await server.start(port: 0);
    playback = _Playback();
    own = 'plex-1';
    built = 0;
    container = ProviderContainer(
      overrides: [
        playbackServiceProvider.overrideWithValue(playback),
        roomIdentityProvider.overrideWith((ref) async => guestId),
        roomSettingsControllerProvider.overrideWith(_Me.new),
        // A real room, no friends controller (it would start a node).
        roomPicturesProvider.overrideWithValue(pictures),
        ownServerIdProvider.overrideWith((ref) => own),
        ownTrackFactoryProvider.overrideWithValue(() async {
          built++;
          return PlayableTrackFactory(
            service: NullMusicService(),
            serverId: own,
            wifiQuality: AudioQuality.max,
            mobileQuality: AudioQuality.max,
            transcodingBitrate: TranscodingBitrate.kb256,
            transcodingCodec: AudioCodec.aac,
            isMobile: false,
            isDownloaded: (_) async => true,
            localPath: (id) async => '/fresh/$id',
          );
        }),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await server.close();
  });

  Future<RoomGuest> joinWithQueue(List<String> ids, {int index = 0}) async {
    final tracks = [
      for (final id in ids)
        PlayableTrack(
          track: _song(id),
          mediaId: 'plex-transcode://stale-session-$id',
          playSessionId: 's-$id',
          playbackSource: 'Streaming',
          serverId: 'plex-1',
        ),
    ];
    playback.queue.add(tracks);
    playback.current.add(tracks[index]);
    final guest = container.read(roomGuestProvider.notifier);
    final outcome = await guest.join([RoomAddress('127.0.0.1', server.port)]);
    expect(outcome, isA<RoomJoined>());
    expect(playback.roomModes, [true]);
    return guest;
  }

  test('the queue set aside is rebuilt on leaving, where it was', () async {
    final guest = await joinWithQueue(['a', 'b', 'c'], index: 1);
    await guest.leave();
    expect(built, 1);
    expect(playback.played, hasLength(1));
    final back = playback.played.single;
    expect(back.tracks.map((t) => t.itemId), ['a', 'b', 'c']);
    // Fresh stream URLs from the factory, not the stale ones set aside.
    expect(back.tracks.map((t) => t.mediaId), [
      '/fresh/a',
      '/fresh/b',
      '/fresh/c',
    ]);
    expect(back.index, 1);
    expect(back.at, const Duration(seconds: 95));
    expect(playback.roomModes, [true, false]);
  });

  test('speed, repeat and the order before a shuffle come back', () async {
    playback
      ..startRanks = [2, 0, 1]
      ..snapshot.add(
        const PlaybackSnapshot(repeatMode: TrackRepeatMode.one, shuffle: true),
      );
    final guest = await joinWithQueue(['c', 'a', 'b']);
    // The host moves on: a guest's own repeat would play its track again.
    expect(playback.normalSpeed, [true]);
    expect(playback.snapshot.value.repeatMode, TrackRepeatMode.off);
    await guest.leave();
    expect(playback.normalSpeed, [true, false]);
    expect(playback.snapshot.value.repeatMode, TrackRepeatMode.one);
    expect(playback.startOrder, ['/fresh/a', '/fresh/b', '/fresh/c']);
  });

  test('the second copy queued is the one put back', () async {
    playback.snapshot.add(const PlaybackSnapshot(queueIndex: 2));
    final guest = await joinWithQueue(['a', 'b', 'a'], index: 2);
    await guest.leave();
    expect(playback.played.single.index, 2);
  });

  test('an edit of the room under way ends with it', () async {
    const one = RoomTrack(key: 'k1', itemId: 's1', title: 'One');
    const two = RoomTrack(key: 'k2', itemId: 's2', title: 'Two');
    const three = RoomTrack(key: 'k3', itemId: 's3', title: 'Three');
    server.setRoom(queue: const [one, two]);
    final guest = await joinWithQueue(['a']);
    final hold = playback.holdRemove = Completer<void>();
    server.setRoom(queue: const [one, three]);
    for (var i = 0; i < 100 && playback.removed.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(playback.removed, isNotEmpty);

    await guest.leave();
    hold.complete();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(playback.added, isEmpty);
  });

  group('a lost connection', () {
    late ServerSocket relay;
    final pipes = <Socket>[];

    /// The way to the room that can be cut.
    setUp(() async {
      pipes.clear();
      RoomGuest.reconnectFor = const Duration(milliseconds: 300);
      RoomGuest.reconnectEvery = const Duration(milliseconds: 20);
      relay = await ServerSocket.bind('127.0.0.1', 0);
      relay.listen((guest) async {
        final room = await Socket.connect('127.0.0.1', server.port);
        pipes.addAll([guest, room]);
        unawaited(guest.cast<List<int>>().pipe(room).catchError((_) {}));
        unawaited(room.cast<List<int>>().pipe(guest).catchError((_) {}));
      });
    });
    tearDown(() async {
      RoomGuest.reconnectFor = const Duration(seconds: 30);
      RoomGuest.reconnectEvery = const Duration(seconds: 3);
      await relay.close();
    });

    Future<void> cut() async {
      await relay.close();
      for (final s in pipes) {
        s.destroy();
      }
    }

    Future<void> until(bool Function() ok) async {
      for (var i = 0; i < 300 && !ok(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(ok(), isTrue);
    }

    test('is mended by any address of the invite, with its code', () async {
      server.setRoom(visibility: RoomVisibility.codeOnly);
      RoomGuest.reconnectFor = const Duration(seconds: 5);
      final guest = container.read(roomGuestProvider.notifier);
      final outcome = await guest.join([
        RoomAddress('127.0.0.1', relay.port),
        RoomAddress('127.0.0.1', server.port),
      ], code: 'K7Q2M9');
      expect(outcome, isA<RoomJoined>());
      // Mended faster than anyone looks.
      final phases = <RoomGuestPhase?>[];
      container.listen(
        roomGuestProvider.select((s) => s?.phase),
        (_, phase) => phases.add(phase),
      );
      await cut();
      await until(() => phases.length == 2);
      expect(phases, [RoomGuestPhase.reconnecting, RoomGuestPhase.joined]);
      expect(server.guests, hasLength(1));
      expect(container.read(roomNoticesProvider), isNull);
      await guest.leave();
    });

    test('its queue is asked of the address that answered', () async {
      RoomGuest.reconnectFor = const Duration(seconds: 5);
      server.setRoom(
        queue: const [
          RoomTrack(key: 'k1', itemId: 's1', title: 'One'),
          RoomTrack(key: 'k2', itemId: 's2', title: 'Two'),
        ],
      );
      final guest = container.read(roomGuestProvider.notifier);
      await guest.join([
        RoomAddress('127.0.0.1', relay.port),
        RoomAddress('127.0.0.1', server.port),
      ]);
      Set<int> ports() => {
        for (final t in playback.queue.value) Uri.parse(t.mediaId).port,
      };
      await until(() => ports().isNotEmpty);
      expect(ports(), {relay.port});
      final old = relay.port;
      await cut();
      await until(() => !ports().contains(old));
      expect(ports(), {server.port});
      expect(playback.queue.value, hasLength(2));
      await guest.leave();
    });

    test('left while a host is asked again, the question goes', () async {
      RoomGuest.reconnectFor = const Duration(seconds: 5);
      // The host's room opened again: it knows nobody.
      final asking = _Door()..hold = Completer<void>();
      final reopened = RoomServer(
        identity: server.identity,
        delegate: asking,
        host: server.state.members.first,
        name: 'Serata',
        code: 'K7Q2M9',
      );
      await reopened.start(port: 0);
      addTearDown(reopened.close);
      final guest = container.read(roomGuestProvider.notifier);
      await guest.join([
        RoomAddress('127.0.0.1', relay.port),
        RoomAddress('127.0.0.1', reopened.port),
      ]);
      await cut();
      await until(() => asking.requests.isNotEmpty);
      await guest.leave();
      await asking.requests.single.withdrawn.timeout(
        const Duration(seconds: 2),
      );
      expect(container.read(roomGuestProvider), isNull);
    });

    test('that stays lost leaves the way back in', () async {
      final guest = container.read(roomGuestProvider.notifier);
      final way = RoomAddress('127.0.0.1', relay.port);
      await guest.join([way], code: 'K7Q2M9');
      await cut();
      await until(() => container.read(roomNoticesProvider) != null);
      final notice = container.read(roomNoticesProvider)!;
      expect(notice.kind, RoomNoticeKind.dropped);
      expect(notice.back!.addresses, [way]);
      expect(notice.back!.code, 'K7Q2M9');
      expect(notice.back!.hostId, server.identity.id);
      expect(container.read(roomGuestProvider), isNull);
    });
  });

  test('a queue of another server is not put back', () async {
    final guest = await joinWithQueue(['a', 'b']);
    // The user switched servers while in the room: those ids are the old
    // server's.
    own = 'jellyfin-2';
    container.invalidate(ownServerIdProvider);
    await guest.leave();
    expect(playback.played, isEmpty);
    expect(built, 0);
  });

  test('a pause of this device alone is known to its controls', () async {
    final guest = await joinWithQueue(['a']);
    RoomControls controls() => container.read(roomControlsProvider);
    expect(controls().canControl, isFalse);
    expect(guest.send(const RoomPause()), isFalse);
    expect(controls().held, isFalse);
    guest.holdLocally();
    expect(controls().held, isTrue);
    expect(guest.releaseHold(), isTrue);
    expect(controls().held, isFalse);
    await guest.leave();
  });

  test('the guest shows its picture and keeps the host\'s', () async {
    final guest = await joinWithQueue(['a']);
    // Announced in `hello`, sent when the host asked, on the request.
    expect(door.requests.single.avatarKey, friendImageKeyOfBytes(_myPicture));
    expect(door.requests.single.avatar, _myPicture);
    // The host's picture, fetched from /avatar and kept with the others.
    final hostKey = friendImageKeyOfBytes(_hostPicture);
    for (var i = 0; i < 50 && !pictures.kept.contains(hostKey); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(pictures.kept, [hostKey]);
    expect(pictures.files[hostKey], _hostPicture);
    await guest.leave();
  });

  group('given up while entering', () {
    /// Starts joining with 'a' and 'b' queued, 'b' playing.
    Future<RoomJoinOutcome> join(RoomGuest guest) {
      final tracks = [
        for (final id in ['a', 'b'])
          PlayableTrack(
            track: _song(id),
            mediaId: 'http://plex/$id',
            playSessionId: 's-$id',
            playbackSource: 'Streaming',
            serverId: 'plex-1',
          ),
      ];
      playback.queue.add(tracks);
      playback.current.add(tracks[1]);
      return guest.join([RoomAddress('127.0.0.1', server.port)]);
    }

    /// Long enough for the wait for the host's clock to be over.
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 1300));

    void expectOut() {
      expect(container.read(roomGuestProvider), isNull);
      expect(server.guests, isEmpty);
      expect(playback.roomModes, [true, false]);
      expect(playback.pitchCorrection, isTrue);
      expect(playback.played, hasLength(1), reason: 'the own queue is back');
      expect(playback.queue.value.map((t) => t.itemId), ['a', 'b']);
      expect(playback.played.single.index, 1);
    }

    for (final (moment, delay) in [
      ('before the room is attached', Duration.zero),
      ('while waiting for its clock', const Duration(milliseconds: 15)),
    ]) {
      test('cancelled $moment, it stays out', () async {
        final guest = container.read(roomGuestProvider.notifier);
        playback.onRoomMode = () => delay == Duration.zero
            ? guest.cancel()
            : Timer(delay, guest.cancel);
        expect(await join(guest), isA<RoomRefused>());
        await settle();
        expectOut();
      });

      test('left $moment, it stays out', () async {
        final guest = container.read(roomGuestProvider.notifier);
        playback.onRoomMode = () => delay == Duration.zero
            ? unawaited(guest.leave())
            : Timer(delay, () => unawaited(guest.leave()));
        expect(await join(guest), isA<RoomRefused>());
        await settle();
        expectOut();
      });
    }

    test('a room that ends meanwhile is not joined', () async {
      final guest = container.read(roomGuestProvider.notifier);
      playback.onRoomMode = () => unawaited(server.close());
      expect(await join(guest), isNot(isA<RoomJoined>()));
      await settle();
      expectOut();
    });

    test('left at the door, the own queue is not touched', () async {
      final guest = container.read(roomGuestProvider.notifier);
      final held = door.hold = Completer<void>();
      final outcome = join(guest);
      while (container.read(roomGuestProvider)?.phase !=
          RoomGuestPhase.waiting) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await guest.leave();
      held.complete();
      expect(await outcome, isA<RoomRefused>());
      expect(container.read(roomGuestProvider), isNull);
      expect(playback.queue.value.map((t) => t.itemId), ['a', 'b']);
      expect(playback.roomModes, isEmpty);
    });

    test('a second join waits for the first to be undone', () async {
      final guest = container.read(roomGuestProvider.notifier);
      Future<RoomJoinOutcome>? second;
      playback.onRoomMode = () {
        playback.onRoomMode = null;
        guest.cancel();
        second = guest.join([RoomAddress('127.0.0.1', server.port)]);
      };
      expect(await join(guest), isA<RoomRefused>());
      expect(await second, isA<RoomJoined>());
      await settle();
      expect(container.read(roomGuestProvider)?.joined, isTrue);
      expect(playback.roomModes, [true, false, true]);
      // What comes back is still the queue of before the first.
      await guest.leave();
      expect(playback.queue.value.map((t) => t.itemId), ['a', 'b']);
    });
  });

  test('the room plays when its host says so', () async {
    final guest = await joinWithQueue(['a']);
    bool playing() => container.read(roomGuestProvider)!.playing;
    Future<void> publish({required bool on}) async {
      server.publishClock(RoomClock(hostMs: server.nowMs, playing: on));
      for (var i = 0; i < 50 && playing() != on; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    expect(playing(), isFalse);
    await publish(on: true);
    expect(playing(), isTrue);
    await publish(on: false);
    expect(playing(), isFalse);
    await guest.leave();
  });
}
