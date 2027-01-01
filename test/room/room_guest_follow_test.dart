import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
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
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/player/room/room_pictures.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';

import 'room_fakes.dart';

/// How a guest gets to the room's playhead over a slow network: a real room,
/// and a player whose every request to the host takes [_Slow.far].

class _Player implements Player {
  _Player(this.slow);
  final _Slow slow;

  @override
  PlayerState get state => PlayerState(
    playback: PlaybackState(
      playing: slow.wanted && !slow.waits,
      playWhenReady: slow.wanted,
      position: slow.position,
    ),
    network: NetworkState(
      buffer: Duration(milliseconds: slow.readTo),
      pausedForCache: slow.starved,
    ),
  );
  @override
  final PlayerStream stream = _PlayerStream();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _PlayerStream implements PlayerStream {
  final errors = StreamController<PlayerError>.broadcast();
  @override
  Stream<PlayerError> get error => errors.stream;
  @override
  Stream<Duration> get duration => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A place not read yet is there after [far], and from then on is read at
/// [speed] times the music. A new request throws away the one on its way.
class _Slow implements PlaybackService {
  _Slow() {
    _beat = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (wanted && !waits) _positions.add(position);
    });
  }

  Duration far = const Duration(milliseconds: 100);

  /// The host never answers.
  bool dead = false;

  /// The host answers that it has no such file.
  bool refuses = false;

  /// What was read has all been played.
  bool starved = false;
  static const speed = 8;

  /// The places asked of the host, in milliseconds.
  final asked = <int>[];

  late final Timer _beat;
  final _clock = Stopwatch()..start();
  final _positions = StreamController<Duration>.broadcast();
  final _seeks = StreamController<void>.broadcast();
  Timer? _coming;
  bool wanted = false;
  bool _loading = false;
  int _at = 0;
  int _atSince = 0;
  int _from = 0;
  int _readSince = 0;

  bool get waits => _loading || starved;
  int get _now => _clock.elapsedMilliseconds;
  int get readTo =>
      _loading || asked.isEmpty ? 0 : _from + (_now - _readSince) * speed;

  @override
  Duration get position =>
      Duration(milliseconds: wanted && !waits ? _at + _now - _atSince : _at);

  void _place(int ms) {
    _at = ms;
    _atSince = _now;
  }

  void _go(int ms) {
    if (!_loading && asked.isNotEmpty && ms >= _from && ms <= readTo) {
      _place(ms);
      Timer.run(() => _seeks.add(null));
      return;
    }
    asked.add(ms);
    _loading = true;
    _coming?.cancel();
    if (refuses) {
      _coming = Timer(far, () {
        _loading = false;
        (player.stream as _PlayerStream).errors.add(
          const EndFileError(
            reason: MpvEndFileReason.error,
            code: -13,
            message: 'loading failed',
          ),
        );
      });
      return;
    }
    if (dead) return;
    _coming = Timer(far, () {
      _loading = false;
      _from = ms;
      _readSince = _now;
      _place(ms);
      _seeks.add(null);
    });
  }

  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  @override
  late final Player player = _Player(this);
  @override
  bool pitchCorrection = false;
  @override
  List<int>? get startRanks => null;
  @override
  Stream<Duration> get positionStream => _positions.stream;
  @override
  Stream<void> get seekCompletedStream => _seeks.stream;

  @override
  Future<void> pause() async {
    _place(position.inMilliseconds);
    wanted = false;
  }

  @override
  Future<void> play() async {
    if (wanted) return;
    wanted = true;
    _atSince = _now;
  }

  @override
  Future<void> seek(Duration position) async => _go(position.inMilliseconds);

  @override
  Future<void> playQueue(
    List<PlayableTrack> tracks, {
    int index = 0,
    bool play = true,
    Duration? at,
    List<String>? startOrder,
  }) async {
    queue.add(tracks);
    snapshot.add(snapshot.value.copyWith(queueIndex: index));
    current.add(tracks[index]);
    wanted = play;
    _from = -1;
    _go(at?.inMilliseconds ?? 0);
  }

  @override
  Future<void> skipToIndex(int index) async {
    snapshot.add(snapshot.value.copyWith(queueIndex: index));
    current.add(queue.value[index]);
    _loading = true;
    _go(0);
  }

  @override
  Future<void> clear() async {
    queue.add(const []);
    current.add(null);
  }

  @override
  Future<void> setRate(double rate) async {}
  @override
  Future<void> setPitchCorrection(bool on) async {}
  @override
  Future<void> setRoomMode(bool on) async {}
  @override
  Future<void> holdNormalSpeed(bool on) async {}
  @override
  Future<void> setRepeat(TrackRepeatMode mode) async {}

  void end() {
    _beat.cancel();
    _coming?.cancel();
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Door implements RoomHostDelegate {
  RoomAudio? audio;
  int opened = 0;

  @override
  Future<RoomAdmission> admit(RoomJoinRequest request) async =>
      const RoomAdmit(RoomPermissions.listenOnly);
  @override
  void onIntent(String memberId, RoomIntent intent) {}
  @override
  Future<Object?> onRequest(
    String memberId,
    String op,
    Map<String, dynamic> args,
  ) async => throw const RoomRequestRefused(RoomRequestError.denied);
  @override
  Future<RoomAudio?> openAudio(String itemId) async {
    opened++;
    return audio;
  }

  @override
  Future<Uint8List?> artwork(String itemId, String? albumId) async => null;
  @override
  void onMembersChanged() {}
}

class _Me extends RoomSettingsController {
  @override
  RoomSettings build() => const RoomSettings(displayName: 'Marco');
}

void main() {
  late RoomServer server;
  late _Door door;
  late _Slow playback;
  late ProviderContainer container;
  late RoomGuest guest;
  var base = 60000;
  var track = 'k1';
  var on = true;

  int room() => base + (on ? server.nowMs : 0);
  void publish() => server.publishClock(
    RoomClock(
      current: track,
      positionMs: room(),
      hostMs: server.nowMs,
      playing: on,
    ),
  );

  setUp(() async {
    ErrorReporter.resetForTest();
    base = 60000;
    track = 'k1';
    on = true;
    final hostId = await RoomIdentity.ephemeral();
    final guestId = await RoomIdentity.ephemeral();
    door = _Door();
    server = RoomServer(
      identity: hostId,
      delegate: door,
      host: RoomMember(
        id: hostId.id,
        name: 'Filip',
        color: 0,
        device: 'iPhone',
        isHost: true,
      ),
      name: 'Serata',
      code: 'K7Q2M9',
    );
    await server.start(port: 0);
    server.setRoom(
      queue: const [
        RoomTrack(
          key: 'k1',
          itemId: 's1',
          title: 'Secret title',
          durationMs: 300000,
        ),
        RoomTrack(key: 'k2', itemId: 's2', title: 'Two', durationMs: 300000),
      ],
    );
    playback = _Slow();
    container = ProviderContainer(
      overrides: [
        playbackServiceProvider.overrideWithValue(playback),
        roomIdentityProvider.overrideWith((ref) async => guestId),
        roomSettingsControllerProvider.overrideWith(_Me.new),
        roomPicturesProvider.overrideWithValue(FakeRoomPictures()),
        ownServerIdProvider.overrideWith((ref) => null),
      ],
    );
    guest = container.read(roomGuestProvider.notifier);
  });

  tearDown(() async {
    RoomGuest.silenceAfter = const Duration(seconds: 10);
    RoomGuest.askAgainAfter = const Duration(seconds: 10);
    playback.dead = false;
    await guest.leave();
    container.dispose();
    playback.end();
    await server.close();
  });

  Future<void> enter() async {
    publish();
    unawaited(guest.join([RoomAddress('127.0.0.1', server.port)]));
    await _until(() => playback.asked.isNotEmpty);
  }

  bool inStep() =>
      playback.wanted &&
      !playback.waits &&
      (playback.position.inMilliseconds - room()).abs() < 150;

  test('a track opens where the room is, asked of the host once', () async {
    await enter();
    await _until(inStep);
    expect(playback.asked, hasLength(1));
    expect(playback.asked.single, greaterThan(60000));
  });

  test('a host slower than the lead is caught up with what was read, not '
      'asked again', () async {
    playback.far = const Duration(milliseconds: 1500);
    await enter();
    await _until(inStep);
    expect(playback.asked, hasLength(1));
  });

  test('a place that takes long to come is waited for', () async {
    // Longer than a guest once waited, asking again each time.
    playback.far = const Duration(seconds: 10);
    await enter();
    await _until(inStep, within: const Duration(seconds: 18));
    expect(playback.asked, hasLength(1));
  });

  test('the next track opens at its start, where it was read ahead', () async {
    await enter();
    await _until(inStep);
    playback.asked.clear();
    track = 'k2';
    base = -server.nowMs;
    publish();
    await _until(() => playback.current.value?.itemId == 's2' && inStep());
    expect(playback.asked, [0]);
  });

  test('a host that goes elsewhere is followed at once', () async {
    playback.dead = true;
    await enter();
    playback.dead = false;
    base += 100000;
    publish();
    await _until(inStep, within: const Duration(seconds: 3));
    expect(playback.asked, hasLength(2));
  });

  test('bytes on their way are not thrown away for a jump', () async {
    await enter();
    await _until(inStep);
    playback.asked.clear();
    playback
      ..starved = true
      .._place(playback.position.inMilliseconds - 90000);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(playback.asked, isEmpty);
    playback.starved = false;
    await _until(inStep);
  });

  test('a refused track is said at once, asked for slowly, and opened once '
      'the host has it', () async {
    RoomGuest.askAgainAfter = const Duration(milliseconds: 700);
    playback.refuses = true;
    await enter();
    RoomNotice? notice;
    await _until(() {
      notice = container.read(roomNoticesProvider);
      return notice != null;
    });
    expect(notice!.kind, RoomNoticeKind.trackRefused);
    await Future<void>.delayed(const Duration(seconds: 3));
    // The player is left alone, and the host asked now and then.
    expect(playback.asked, hasLength(1));
    expect(door.opened, inInclusiveRange(2, 4));

    door.audio = FileRoomAudio('test/fixtures/audio/tags.flac');
    playback.refuses = false;
    await _until(inStep);
    expect(playback.asked, hasLength(2));
  });

  test('a refused track does not hold back the next one', () async {
    playback.refuses = true;
    await enter();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    playback.refuses = false;
    track = 'k2';
    base = -server.nowMs;
    publish();
    await _until(() => playback.current.value?.itemId == 's2' && inStep());
  });

  group('nothing heard while the room plays', () {
    Future<RoomNotice> told() async {
      RoomGuest.silenceAfter = const Duration(milliseconds: 500);
      playback.dead = true;
      await enter();
      RoomNotice? notice;
      await _until(() {
        notice = container.read(roomNoticesProvider);
        return notice != null;
      });
      final record = ErrorReporter.recent.singleWhere(
        (r) => r.message.contains('RoomSilence'),
      );
      expect(record.message, contains('over IPv4'));
      expect(record.message, isNot(contains('Secret')));
      expect(record.message, isNot(contains('127.0.0.1')));
      return notice!;
    }

    test('is said to be the host\'s when it cannot open the track', () async {
      door.audio = FileRoomAudio('/nowhere/Secret title.flac');
      expect((await told()).kind, RoomNoticeKind.trackRefused);
    });

    test('is said to be late when the host has the track', () async {
      door.audio = FileRoomAudio('test/fixtures/audio/tags.flac');
      expect((await told()).kind, RoomNoticeKind.trackLate);
    });

    test('is not said of a room that is paused', () async {
      RoomGuest.silenceAfter = const Duration(milliseconds: 300);
      on = false;
      playback.dead = true;
      await enter();
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(container.read(roomNoticesProvider), isNull);
    });
  });
}

Future<void> _until(
  bool Function() ok, {
  Duration within = const Duration(seconds: 6),
}) async {
  final watch = Stopwatch()..start();
  while (!ok() && watch.elapsed < within) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(ok(), isTrue, reason: 'not within $within');
}
