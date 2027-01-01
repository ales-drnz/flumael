import 'dart:async';
import 'dart:convert';

import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/plex/plex_music_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/audio/services/playback_reporter.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// What the server is told about a play, and when.
///
/// Progress leaves while a track simply plays, though the control snapshot does
/// not change; a pause is reported; the stop after a gapless step carries the
/// old track's position, not mpv's playhead, already the next file's; and Plex
/// gets a real duration and no made-up `playQueueItemID`.

class _Server extends NullMusicService {
  final calls = <String>[];

  @override
  Future<void> reportPlaybackStart(
    String itemId, {
    String? playSessionId,
    Duration? duration,
  }) async => calls.add('start $itemId ${duration?.inSeconds}');

  @override
  Future<void> reportPlaybackProgress(
    String itemId, {
    required Duration position,
    required bool isPaused,
    required int volume,
    String? playSessionId,
    Duration? duration,
  }) async => calls.add(
    '${isPaused ? 'paused' : 'progress'} $itemId ${position.inSeconds}',
  );

  @override
  Future<void> reportPlaybackStopped(
    String itemId, {
    required Duration position,
    String? playSessionId,
    Duration? duration,
  }) async => calls.add('stop $itemId ${position.inSeconds}');
}

PlayableTrack _track(String id, {String? serverId = 'own'}) => PlayableTrack(
  track: MediaEntity(
    id: id,
    name: 'Song $id',
    type: MediaItemType.song,
    durationTicks: const Duration(minutes: 4).inMicroseconds * 10,
  ),
  mediaId: 'http://host/$id',
  playSessionId: 's-$id',
  playbackSource: 'Streaming',
  serverId: serverId,
);

class _Harness {
  _Harness({MusicService? Function(PlayableTrack)? serviceFor}) {
    reporter = PlaybackReporter(
      current: current.stream,
      position: position.stream,
      audible: audible.stream,
      intent: intent.stream,
      ended: ended.stream,
      isAudible: () => audibleNow,
      isIntendedPlaying: () => intentNow,
      serviceFor: serviceFor ?? (_) => server,
      volume: () => 80,
      onListen: (t, p, heard, _) {
        listens.add('${t.itemId} ${p.inSeconds}');
        this.heard.add(heard.inSeconds);
        return writes;
      },
      onPause: (t, heard, _) => pauses.add('${t.itemId} ${heard.inSeconds}'),
      now: () => now,
      progressInterval: const Duration(milliseconds: 40),
    );
  }

  final server = _Server();
  final current = StreamController<PlayableTrack?>.broadcast(sync: true);
  final position = StreamController<Duration>.broadcast(sync: true);
  final audible = StreamController<bool>.broadcast(sync: true);
  final intent = StreamController<bool>.broadcast(sync: true);
  final ended = StreamController<bool>.broadcast(sync: true);
  final listens = <String>[];
  final pauses = <String>[];

  /// What writing a listen takes, null for no time.
  Future<void>? writes;
  final heard = <int>[];
  DateTime now = DateTime(2026);
  late final PlaybackReporter reporter;
  bool audibleNow = false;
  bool intentNow = false;

  void play() {
    intentNow = true;
    intent.add(true);
    audibleNow = true;
    audible.add(true);
  }

  void pause() {
    intentNow = false;
    intent.add(false);
    audibleNow = false;
    audible.add(false);
  }

  /// The last track of the queue is over: mpv stays at its end, paused.
  void end() {
    pause();
    ended.add(true);
  }

  void at(int seconds) => position.add(Duration(seconds: seconds));

  /// Goes on playing from [from] to [to], at [speed].
  void hear(int from, int to, {double speed = 1}) {
    for (var s = from + 1; s <= to; s++) {
      now = now.add(Duration(microseconds: (1e6 / speed).round()));
      at(s);
    }
  }
}

Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  test('a listen that ends with its queue is told once, at its end', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    h.hear(0, 240);
    h.end();
    expect(h.listens, ['a 240']);
    expect(h.heard, [240]);
    expect(h.server.calls.where((c) => c.startsWith('stop')), ['stop a 240']);
    await h.reporter.close();
    expect(h.listens, hasLength(1));
  });

  test('played again from there it is another listen', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    h.hear(0, 240);
    h.end();
    h.ended.add(false);
    h.play();
    h.at(0);
    h.hear(0, 30);
    h.current.add(_track('b'));
    expect(h.listens, ['a 240', 'a 30']);
    expect(h.heard, [240, 30]);
    expect(h.server.calls.where((c) => c.startsWith('start')), [
      'start a 240',
      'start a 240',
      'start b 240',
    ]);
    await h.reporter.close();
  });

  test('closing waits until the listen is written, and closes once', () async {
    final h = _Harness();
    final written = Completer<void>();
    h.writes = written.future;
    h.current.add(_track('a'));
    h.play();
    h.hear(0, 60);
    var closed = false;
    final closing = h.reporter.close().then((_) => closed = true);
    expect(h.listens, ['a 60']);
    await _wait(10);
    expect(closed, isFalse);
    written.complete();
    await closing;
    await h.reporter.close();
    expect(h.listens, hasLength(1));
  });

  test(
    'progress goes out on a timer while playing, never while paused',
    () async {
      final h = _Harness();
      h.current.add(_track('a'));
      h.play();
      expect(h.server.calls, ['start a 240']);
      h.at(30);
      await _wait(100);
      final whilePlaying = h.server.calls.where((c) => c == 'progress a 30');
      expect(whilePlaying.length, greaterThanOrEqualTo(2));

      h.pause();
      // The pause is reported at once, then nothing more.
      expect(h.server.calls.last, 'paused a 30');
      final count = h.server.calls.length;
      await _wait(120);
      expect(h.server.calls.length, count);

      h.play();
      expect(h.server.calls.last, 'progress a 30', reason: 'resume reported');
      await h.reporter.close();
      expect(h.server.calls.last, 'stop a 30');
    },
  );

  test('a seek or a buffering stall is not a pause', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    // mpv's core-idle flips while it seeks; the play intent does not.
    h.audibleNow = false;
    h.audible.add(false);
    h.audibleNow = true;
    h.audible.add(true);
    expect(h.server.calls.where((c) => c.startsWith('paused')), isEmpty);
    await h.reporter.close();
  });

  test('after a gapless step the old track stops where it was', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    h.at(238);
    h.at(239);
    // The step: `b` is current while mpv's playhead is still settling;
    // whatever it reads now belongs to `b`.
    h.current.add(_track('b'));
    h.at(0);
    h.at(1);
    expect(h.server.calls, containsAllInOrder(['stop a 239', 'start b 240']));
    expect(h.listens, ['a 239']);
    await h.reporter.close();
    expect(h.server.calls.last, 'stop b 1');
  });

  test('the next file at its start, said first, is not a lap', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    h.at(238);
    h.at(239);
    // mpv's playhead can be the next file's before its playlist says so.
    h.at(0);
    h.position.add(const Duration(milliseconds: 40));
    h.current.add(_track('b'));
    h.at(1);
    await h.reporter.close();
    expect(h.server.calls, [
      'start a 240',
      'stop a 239',
      'start b 240',
      'stop b 1',
    ]);
    expect(h.listens, ['a 239', 'b 1']);
  });

  test('each lap of a repeated track is a play of its own', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    for (final s in [1, 120, 238, 239, 0, 1, 200, 239, 0, 12]) {
      h.at(s);
    }
    await h.reporter.close();
    expect(h.listens, ['a 239', 'a 239', 'a 12']);
    expect(h.server.calls, [
      'start a 240',
      'stop a 239',
      'start a 240',
      'stop a 239',
      'start a 240',
      'stop a 12',
    ]);
  });

  test('a seek back is not a lap', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    for (final s in [100, 0, 200, 0, 239, 120, 3]) {
      h.at(s);
    }
    await h.reporter.close();
    expect(h.listens, ['a 3']);
  });

  test('what a seek jumps over is not heard', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    h
      ..hear(0, 10)
      ..at(200)
      ..hear(200, 210)
      // Moved while paused, long after.
      ..pause();
    h.now = h.now.add(const Duration(hours: 1));
    h
      ..at(230)
      ..play()
      ..hear(230, 235);
    h.current.add(_track('b'));
    h.hear(0, 20, speed: 2);
    h.at(5);
    h.hear(5, 20);
    await h.reporter.close();
    expect(h.listens, ['a 235', 'b 20'], reason: 'the server hears the place');
    expect(h.heard, [25, 35], reason: 'gone back over, it is heard again');
  });

  test(
    'each lap is heard by itself, and a queue left half way from there',
    () async {
      final h = _Harness();
      h.current.add(_track('a'));
      h.play();
      h
        ..at(120)
        ..hear(120, 239)
        ..at(0)
        ..hear(0, 30);
      await h.reporter.close();
      expect(h.listens, ['a 239', 'a 30']);
      expect(h.heard.first, 119);
      expect(h.heard.last, closeTo(30, 1));
    },
  );

  test('what the track before still says is not the next one\'s', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    h.hear(0, 238);
    // Another is chosen, and the player goes on with `a` until it opens.
    h.current.add(_track('b'));
    h.hear(238, 240);
    h.at(0);
    h.hear(0, 30);
    await h.reporter.close();
    expect(h.server.calls, [
      'start a 240',
      'stop a 238',
      'start b 240',
      'stop b 30',
    ]);
    expect(h.heard, [238, 30]);
  });

  test('a track that never opens was not heard', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    h.hear(0, 200);
    h.current.add(_track('b'));
    h.at(201);
    await h.reporter.close();
    expect(h.listens, ['a 200', 'b 0']);
  });

  test('one that starts further on is heard at once, from there', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    h.hear(0, 60);
    // The player goes to 0 as it opens, then to where it was asked for.
    h.current.add(_track('b'));
    h
      ..at(0)
      ..at(120)
      ..hear(120, 130);
    await h.reporter.close();
    expect(h.listens, ['a 60', 'b 130']);
    expect(h.heard.last, 10);
  });

  test('a pause is told with what was heard until then', () async {
    final h = _Harness();
    h.current.add(_track('a'));
    h.play();
    h.hear(0, 60);
    h.pause();
    h.play();
    h.hear(60, 90);
    await h.reporter.close();
    expect(h.pauses, ['a 60']);
    expect(h.heard, [90]);
  });

  test('a lap needs a length, and a short one has short edges', () {
    const s = Duration(seconds: 1);
    expect(isNewLap(s * 239, Duration.zero, null), isFalse);
    expect(isNewLap(s * 2, Duration.zero, s * 4), isFalse);
    expect(isNewLap(s * 3, Duration.zero, s * 4), isTrue);
  });

  test('a patch of the playing entry is not a new play', () async {
    final h = _Harness();
    final a = _track('a');
    h.current.add(a);
    h.play();
    h.current.add(a.copyWith(lyrics: 'la la', detailsLoaded: true));
    expect(h.server.calls, ['start a 240']);
    await h.reporter.close();
  });

  test('a track nobody may hear of is still a listen, but no report', () async {
    final h = _Harness(serviceFor: (_) => null);
    h.current.add(_track('a', serverId: 'old'));
    h.play();
    h.at(60);
    await _wait(60);
    await h.reporter.close();
    expect(h.server.calls, isEmpty);
    expect(h.listens, ['a 60']);
  });

  test('a stop goes only to the service that heard the start', () async {
    final other = _Server();
    MusicService? now;
    final h = _Harness(serviceFor: (_) => now);
    now = h.server;
    final a = _track('a');
    h.current.add(a);
    h.play();
    h.at(30);
    // The connection to the server was replaced mid-track.
    now = other;
    h.current.add(_track('b'));
    expect(h.server.calls, ['start a 240']);
    expect(other.calls, ['start b 240']);
    await h.reporter.close();
    expect(other.calls.last, startsWith('stop b'));
  });

  group('the server a track belongs to', () {
    test('the factory stamps it, and only its own server owns it', () async {
      final factory = PlayableTrackFactory(
        service: NullMusicService(),
        serverId: 'plex-1',
        wifiQuality: AudioQuality.max,
        mobileQuality: AudioQuality.max,
        transcodingBitrate: TranscodingBitrate.kb256,
        transcodingCodec: AudioCodec.aac,
        isMobile: false,
        isDownloaded: (_) async => true,
        localPath: (id) async => '/music/$id.flac',
      );
      final t = await factory.build(
        const MediaEntity(id: '7', name: 'x', type: MediaItemType.song),
      );
      expect(t.serverId, 'plex-1');
      expect(t.isFromOwnServer('plex-1'), isTrue);
      // After a switch: the same id names something else, or nothing.
      expect(t.isFromOwnServer('jellyfin-2'), isFalse);
      // Its covers are still looked up where they live.
      expect(t.sourceServerId('jellyfin-2'), 'plex-1');
      // Two servers can mint the same id: the entries are not equal.
      expect(t == t.copyWith(serverId: 'jellyfin-2'), isFalse);
    });

    test('a room track is never the own server\'s', () {
      final t = _track('a', serverId: null).copyWith(
        room: const RoomTrackRef(serverId: 'ns', key: 'k'),
      );
      expect(t.isFromOwnServer('own'), isFalse);
      expect(t.sourceServerId('own'), 'ns');
    });
  });

  test('a private session and another server are never told later', () {
    bool may(PlayableTrack t, {String? own = 'own', bool private = false}) =>
        mayTellLater(t, ownServerId: own, privateSession: private);
    expect(may(_track('a')), isTrue);
    expect(may(_track('a'), private: true), isFalse);
    expect(may(_track('a', serverId: 'before')), isFalse);
    expect(may(_track('a'), own: null), isFalse);
  });

  test('Plex hears the duration, and no made-up play-queue item', () async {
    final requests = <Uri>[];
    final client = PlexClient(
      credentials: const PlexCredentials(
        clientIdentifier: 'test-client',
        product: 'Flumael',
        version: '0.0.0-test',
        device: 'test',
        deviceName: 'test',
        platform: 'test',
      ),
      httpClient: _Recorder(requests),
    );
    client.setToken('token');
    client.connect('http://plex.test:32400');
    final plex = PlexMusicService(client);
    await plex.reportPlaybackStart(
      '42',
      playSessionId: '1712_42',
      duration: const Duration(minutes: 4),
    );
    await plex.reportPlaybackProgress(
      '42',
      position: const Duration(seconds: 30),
      isPaused: true,
      volume: 80,
      playSessionId: '1712_42',
      duration: const Duration(minutes: 4),
    );
    final timelines = requests.where((u) => u.path.endsWith('/timeline'));
    expect(timelines, hasLength(2));
    for (final u in timelines) {
      expect(u.queryParameters['duration'], '240000');
      expect(u.queryParameters.containsKey('playQueueItemID'), isFalse);
    }
    expect(timelines.last.queryParameters['state'], 'paused');
    expect(timelines.last.queryParameters['time'], '30000');
  });
}

class _Recorder extends http.BaseClient {
  _Recorder(this.requests);
  final List<Uri> requests;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request.url);
    return _plain('', 200);
  }
}

/// A canned answer with no content type.
http.StreamedResponse _plain(String body, int status) =>
    http.StreamedResponse(Stream.value(utf8.encode(body)), status);
