import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/plex/plex_transcode_session_manager.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/offline_art_service.dart';
import 'package:flumael/player/audio/services/queue_streams.dart';
import 'package:flumael/player/audio/services/queued_servers.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// What each queued track opens with: the quality of the network of that
/// moment, from the server it was queued on.

class _Playback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());

  void load(List<PlayableTrack> tracks) {
    queue.add(tracks);
    current.add(tracks.firstOrNull);
  }

  @override
  void patchTrack(PlayableTrack track) =>
      queue.add([for (final t in queue.value) t.id == track.id ? track : t]);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A server that streams the original or a transcode, by a plain URL.
class _Server extends NullMusicService {
  _Server(this.at);
  final String at;
  final asked = <(String, int?)>[];

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) async {
    asked.add((itemId, maxStreamingBitrate));
    return 'http://$at/$itemId${maxStreamingBitrate == null ? '' : '?low'}';
  }
}

/// One that moved to another address since.
class _Moving extends _Server implements StreamingServer {
  _Moving() : super('home');
  final again = <bool>[];

  @override
  Future<String> openable(String url, {bool again = false}) async {
    this.again.add(again);
    return url.replaceFirst('//home/', '//away/');
  }
}

/// One whose transcodes are markers.
class _Plex extends _Server implements TranscodeSessionOwner {
  _Plex(super.at) : transcodes = _Transcodes(at);
  @override
  final _Transcodes transcodes;

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) async {
    final url = await super.getStreamUrl(
      itemId,
      maxStreamingBitrate: maxStreamingBitrate,
    );
    if (maxStreamingBitrate == null) return url;
    transcodes.known.add(playSessionId!);
    return 'plex-transcode://$playSessionId';
  }
}

class _Transcodes implements PlexTranscodeSessionManager {
  _Transcodes(this.at);
  final String at;
  final known = <String>{};
  final pinged = <String>[];
  Set<String>? inUse;

  @override
  Future<String?> resolve(String url, {bool isRetry = false}) async {
    final session = PlexTranscodeSessionManager.extractMarker(url);
    return known.contains(session) ? 'http://$at/start/$session' : null;
  }

  @override
  void retainOnly(Set<String> sessions, {DateTime? now}) =>
      known.retainAll(sessions);
  @override
  Future<void> ping(String session, {DateTime? now}) async =>
      pinged.add(session);
  @override
  void stopLeft(Set<String> sessions, {DateTime? now}) => inUse = sessions;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

PlayableTrack _track(
  String id, {
  String server = 'srv',
  String? url,
  int? bitrate,
  String source = 'Streaming',
  RoomTrackRef? room,
}) => PlayableTrack(
  track: MediaEntity(id: id, name: id, type: MediaItemType.song),
  mediaId: url ?? 'http://$server/$id',
  playSessionId: 's-$id',
  playbackSource: source,
  requestedBitrate: bitrate,
  requestedCodec: 'aac',
  serverId: server,
  room: room,
);

void main() {
  late _Playback playback;
  setUp(() => playback = _Playback());

  group('the quality', () {
    late _Server server;
    late QueueStreams streams;
    int? wanted;
    Completer<void>? hold;

    QueueStreams over(MusicService service) => QueueStreams(
      service: playback,
      serviceFor: (_) => service,
      services: () => [service],
      quality: (_) async {
        await hold?.future;
        return (bitrate: wanted, codec: 'aac');
      },
    );

    setUp(() {
      hold = null;
      wanted = null;
      server = _Server('srv');
      streams = over(server);
    });

    Future<String?> open(String url) => streams.resolve(url, isRetry: false);

    test('is the one of the network as the track opens', () async {
      playback.load([_track('a'), _track('b')]);
      expect(await open('http://srv/a'), isNull);
      expect(server.asked, isEmpty, reason: 'nothing has changed');

      // On mobile data since: the next one is lighter.
      wanted = 128000;
      expect(await open('http://srv/b'), 'http://srv/b?low');
      expect(playback.queue.value.last.requestedBitrate, 128000);
      expect(playback.queue.value.last.id, 'http://srv/b');
      expect(await open('http://srv/b'), 'http://srv/b?low');
      expect(server.asked, hasLength(1), reason: 'known already');

      // Back on Wi-Fi: the original, said in full.
      wanted = null;
      expect(await open('http://srv/b'), 'http://srv/b');
      expect(playback.queue.value.last.requestedBitrate, isNull);
    });

    testWidgets('stays what it was when the network cannot be told', (
      tester,
    ) async {
      playback.load([_track('a')]);
      wanted = 128000;
      hold = Completer();
      Object? url = 'none yet';
      unawaited(open('http://srv/a').then((u) => url = u));
      await tester.pump(const Duration(seconds: 3));
      expect(url, isNull);
      expect(server.asked, isEmpty);
    });

    test('opens where the server is now, and stays the same entry', () async {
      final moving = _Moving();
      streams = over(moving);
      playback.load([
        _track('a', server: 'home'),
        _track('b', url: 'pubspec.yaml', source: 'Offline (Cache)'),
      ]);
      expect(await open('http://home/a'), 'http://away/a');
      expect(playback.queue.value.first.id, 'http://home/a');
      await streams.resolve('http://home/a', isRetry: true);
      expect(moving.again, [false, true]);
      expect(await open('pubspec.yaml'), isNull, reason: 'a file of the disk');
    });

    test("leaves a file of the disk and a room's track alone", () async {
      final here = File('pubspec.yaml');
      wanted = 128000;
      playback.load([
        _track('a', url: here.path, source: offlineSource),
        _track('b', url: 'http://host/b'),
      ]);
      expect(await open(here.path), isNull);
      expect(await open('http://elsewhere/x'), isNull);
      expect(server.asked, isEmpty);
    });

    test('of a download whose file is gone is its server\'s', () async {
      final dir = Directory.systemTemp.createTempSync('flumael_streams_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/a')..writeAsBytesSync([1]);
      playback.load([_track('a', url: file.path, source: offlineSource)]);
      expect(await open(file.path), isNull, reason: 'it is there');
      file.deleteSync();

      wanted = 128000;
      expect(await open(file.path), 'http://srv/a?low');
      expect(playback.queue.value.single.id, file.path, reason: 'its place');
      expect(playback.queue.value.single.playbackSource, 'Streaming');
      // From here on it is a stream like any other.
      wanted = null;
      expect(await open(file.path), 'http://srv/a');

      final moving = _Moving();
      streams = over(moving);
      playback.load([_track('a', url: file.path, source: offlineSource)]);
      expect(await open(file.path), 'http://away/a');

      final plex = _Plex('srv');
      streams = over(plex);
      wanted = 128000;
      playback.load([_track('a', url: file.path, source: offlineSource)]);
      expect(await open(file.path), 'http://srv/start/s-a');
    });

    test('of a Plex track can become a session, kept while queued', () async {
      final plex = _Plex('srv');
      streams = over(plex);
      playback.load([_track('a')]);
      wanted = 128000;
      expect(await open('http://srv/a'), 'http://srv/start/s-a');
      streams
        ..retainQueued()
        ..ping();
      expect(plex.transcodes.known, {'s-a'});
      expect(plex.transcodes.pinged, ['s-a']);
      playback.load(const []);
      streams.retainQueued();
      expect(plex.transcodes.known, isEmpty);
    });

    test('sessions in use are the track playing and the next, round', () async {
      final plex = _Plex('srv');
      streams = over(plex);
      final queue = [
        for (final id in ['a', 'b', 'c'])
          _track(id, url: 'plex-transcode://s-$id', bitrate: 128000),
      ];
      playback.load(queue);
      streams.stopLeft();
      expect(plex.transcodes.inUse, {'s-a', 's-b'});
      playback.current.add(queue.last);
      streams.stopLeft();
      expect(plex.transcodes.inUse, {'s-c', 's-a'});
    });

    test('a session nobody knows any more is asked for again', () async {
      final plex = _Plex('srv');
      streams = over(plex);
      wanted = 128000;
      playback.load([
        _track('a', url: 'plex-transcode://s-a', bitrate: 128000),
      ]);
      expect(await open('plex-transcode://s-a'), 'http://srv/start/s-a');
      expect(plex.asked, [('a', 128000)]);
    });

    test('the bitrate asked is the quality chosen', () {
      const auto = TranscodingBitrate.auto;
      expect(AudioQuality.offered.map((q) => q.bitrateFor(9000000, auto)), [
        128000,
        192000,
        256000,
        320000,
        null,
      ]);
      const chosen = AudioQuality.kb192;
      expect(chosen.bitrateFor(192000, auto), isNull);
      expect(chosen.bitrateFor(192800, auto), isNull, reason: 'a 192 one');
      expect(chosen.bitrateFor(256000, auto), 192000);
      expect(chosen.bitrateFor(null, auto), isNull);
      // A step of before, more than a lossy codec takes.
      expect(AudioQuality.mb1.bitrateFor(9000000, auto), 320000);
    });

    test('a ceiling lowers it, and never raises it', () {
      const most = TranscodingBitrate.kb128;
      expect(AudioQuality.kb256.bitrateFor(9000000, most), 128000);
      expect(
        AudioQuality.kb128.bitrateFor(9000000, TranscodingBitrate.kb256),
        128000,
      );
      expect(AudioQuality.kb256.bitrateFor(200000, most), isNull);
      expect(AudioQuality.max.bitrateFor(9000000, most), isNull);
    });
  });

  group('after a switch of server', () {
    late ProviderContainer container;
    late QueuedServers servers;
    final plex = _Server('plex');
    final jellyfin = _Server('jellyfin');
    String? own;
    late MusicService service;

    setUp(() {
      own = 'plex';
      service = plex;
      container = ProviderContainer(
        overrides: [
          playbackServiceProvider.overrideWithValue(playback),
          ownServerIdProvider.overrideWith((_) => own),
          ownMusicServiceProvider.overrideWith((_) => service),
        ],
      );
      addTearDown(container.dispose);
      playback.load([_track('a', server: 'plex')]);
      servers = container.read(queuedServersProvider);
    });

    Future<void> use(String? id, MusicService s) async {
      own = id;
      service = s;
      container
        ..invalidate(ownServerIdProvider)
        ..invalidate(ownMusicServiceProvider)
        // As the app's screens do.
        ..read(ownServerIdProvider);
      await container.pump();
    }

    test('a queued track goes on asking its own', () async {
      final track = playback.queue.value.first;
      await use('jellyfin', jellyfin);
      expect(servers.serviceFor(track), plex);
      expect(servers.serviceFor(_track('b', server: 'jellyfin')), jellyfin);
      expect(servers.serviceFor(_track('c', server: 'never')), isNull);
      // Gone with the last of its tracks.
      playback.load([_track('b', server: 'jellyfin')]);
      await container.pump();
      expect(servers.serviceFor(track), isNull);
      expect(servers.all, [jellyfin]);
    });

    test('one that was removed is asked nothing more', () async {
      final track = playback.queue.value.first;
      await use('jellyfin', jellyfin);
      await container.read(serverPurgeHooksProvider).run('plex');
      expect(servers.serviceFor(track), isNull);
    });

    test('nor is one signed out of', () async {
      final track = playback.queue.value.first;
      await use(null, NullMusicService());
      expect(servers.serviceFor(track), isNull);
      await use('jellyfin', jellyfin);
      expect(servers.serviceFor(track), isNull);
    });

    test("a room's track has no server here", () {
      expect(
        servers.serviceFor(
          _track(
            'a',
            server: 'plex',
            room: const RoomTrackRef(serverId: 'ns', key: 'k'),
          ),
        ),
        isNull,
      );
    });
  });
}
