import 'dart:convert';

import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/plex/plex_mapper.dart';
import 'package:flumael/infrastructure/servers/plex/plex_music_service.dart';
import 'package:flumael/infrastructure/servers/plex/plex_transcode_session_manager.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Request budget of building a play queue.
///
/// A lookup per track, for its details or its lyrics, is hundreds of requests
/// and seconds of silence before the first note of a 500-track album. These
/// tests pin the budget at the wire and at the service boundary.

// ── Plex fake ─────────────────────────────────────────────────────────────

class _PlexAdapter extends http.BaseClient {
  final List<Uri> requests = [];

  int requestsTo(String path) => requests.where((u) => u.path == path).length;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request.url);
    // Let concurrent callers overlap, as they would on a real network.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final path = request.url.path;
    if (path.startsWith('/library/streams/')) {
      return _plain('[00:01.00] hello', 200);
    }
    if (path.endsWith('/decision')) {
      return _answer(
        '{"MediaContainer":{"generalDecisionCode":1000,'
        '"generalDecisionText":"ok"}}',
        200,
      );
    }
    final id = path.split('/').last;
    return _answer(
      '{"MediaContainer":{"size":1,"Metadata":[${_track(id, withStreams: true)}]}}',
      200,
    );
  }
}

/// A track row. List endpoints carry Media/Part (with the part key) but no
/// Stream sub-objects; `library.item` adds the streams.
String _track(String id, {bool withStreams = false}) {
  final streams = withStreams
      ? ',"Stream":['
            '{"id":1,"streamType":2,"codec":"flac","samplingRate":96000,"bitDepth":24},'
            '{"id":2,"streamType":4,"key":"/library/streams/$id","codec":"lrc"}]'
      : '';
  return '{"ratingKey":"$id","key":"/library/metadata/$id","type":"track",'
      '"title":"T$id","parentRatingKey":"album","grandparentRatingKey":"artist",'
      '"Media":[{"id":1,"bitrate":900,"audioCodec":"flac","container":"flac",'
      '"Part":[{"id":1,"key":"/library/parts/$id/file.flac","file":"/m/$id.flac"'
      '$streams}]}]}';
}

(PlexMusicService, _PlexAdapter) _plex() {
  final adapter = _PlexAdapter();
  final client = PlexClient(
    credentials: const PlexCredentials(
      clientIdentifier: 'test-client',
      product: 'Flumael',
      version: '0.0.0-test',
      device: 'test',
      deviceName: 'test',
      platform: 'test',
    ),
    httpClient: adapter,
  );
  client.setToken('token');
  client.connect('http://plex.test:32400');
  return (PlexMusicService(client), adapter);
}

/// Maps a row exactly as a list endpoint (`/children`, `/all`) returns it.
MediaEntity _listEntity(String id) => PlexMapper.fromMetadata(
  PlexMetadata.fromJson(jsonDecode(_track(id)) as Map<String, dynamic>),
);

// ── Counting service for the factory ─────────────────────────────────────

class _CountingService implements MusicService {
  _CountingService({this.gone = const {}});

  final Set<String> gone;
  int streamUrls = 0, lyrics = 0, items = 0;
  int inFlight = 0, maxInFlight = 0;

  @override
  Future<String> getStreamUrl(
    String itemId, {
    int? maxStreamingBitrate,
    String? audioCodec,
    String? playSessionId,
    String? streamKey,
  }) async {
    if (gone.contains(itemId)) throw TrackGone(itemId);
    streamUrls++;
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    await Future<void>.delayed(const Duration(milliseconds: 2));
    inFlight--;
    return 'http://stream/$itemId';
  }

  @override
  Future<String?> getLyrics(String itemId) async {
    lyrics++;
    return null;
  }

  @override
  Future<MediaEntity?> getItem(String itemId) async {
    items++;
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MediaEntity _song(int i) =>
    MediaEntity(id: 's$i', name: 'Song $i', type: MediaItemType.song);

void main() {
  group('queue build', () {
    test('asks for a stream URL and nothing else', () async {
      final service = _CountingService();
      final factory = PlayableTrackFactory(
        service: service,
        wifiQuality: AudioQuality.max,
        mobileQuality: AudioQuality.max,
        transcodingBitrate: TranscodingBitrate.kb192,
        transcodingCodec: AudioCodec.aac,
        isMobile: false,
        isDownloaded: (_) async => false,
        localPath: (id) async => '/offline/$id',
      );
      final (tracks: queue, index: _, hasCurrent: _, ranks: _) = await factory
          .buildAll([for (var i = 0; i < 500; i++) _song(i)]);

      expect(service.streamUrls, 500);
      expect(service.lyrics, 0, reason: 'lyrics load when a track plays');
      expect(service.items, 0, reason: 'details load when a track plays');
      expect(queue.map((t) => t.itemId), [for (var i = 0; i < 500; i++) 's$i']);
      expect(queue.every((t) => !t.detailsLoaded), isTrue);
      expect(
        service.maxInFlight,
        lessThanOrEqualTo(PlayableTrackFactory.concurrency),
      );
    });

    test('a downloaded track never touches the server', () async {
      final service = _CountingService();
      final factory = PlayableTrackFactory(
        service: service,
        wifiQuality: AudioQuality.max,
        mobileQuality: AudioQuality.max,
        transcodingBitrate: TranscodingBitrate.kb192,
        transcodingCodec: AudioCodec.aac,
        isMobile: false,
        isDownloaded: (_) async => true,
        localPath: (id) async => '/offline/$id',
      );
      final queue = (await factory.buildAll([_song(1), _song(2)])).tracks;

      expect(service.streamUrls, 0);
      expect(queue.map((t) => t.mediaId), ['/offline/s1', '/offline/s2']);
      expect(queue.first.playbackSource, 'Offline (Cache)');
    });

    group('with tracks the library no longer has', () {
      PlayableTrackFactory without(Set<String> gone) => PlayableTrackFactory(
        service: _CountingService(gone: gone),
        wifiQuality: AudioQuality.max,
        mobileQuality: AudioQuality.max,
        transcodingBitrate: TranscodingBitrate.kb192,
        transcodingCodec: AudioCodec.aac,
        isMobile: false,
        isDownloaded: (_) async => false,
        localPath: (id) async => '/offline/$id',
      );
      final songs = [for (var i = 0; i < 4; i++) _song(i)];
      List<String> ids(BuiltQueue q) => [for (final t in q.tracks) t.itemId];

      test('the others stay, and index and order follow them', () async {
        final q = await without({
          's0',
        }).buildAll(songs, index: 2, ranks: [3, 1, 0, 2]);
        expect(ids(q), ['s1', 's2', 's3']);
        expect(q.index, 1);
        expect(q.hasCurrent, isTrue);
        expect(q.ranks, [1, 0, 2]);
      });

      test('the next one takes the place of the one asked for', () async {
        final q = await without({'s1', 's2'}).buildAll(songs, index: 1);
        expect(q.tracks[q.index].itemId, 's3');
        expect(q.hasCurrent, isFalse);
        final last = await without({'s3'}).buildAll(songs, index: 3);
        expect(last.tracks[last.index].itemId, 's2');
        expect(last.hasCurrent, isFalse);
      });

      test('it throws where none is left', () async {
        await expectLater(
          without({'s0', 's1', 's2', 's3'}).buildAll(songs),
          throwsA(isA<TrackGone>()),
        );
      });
    });
  });

  group('Plex playback requests', () {
    test('a list row carries its part key as streamKey', () {
      expect(_listEntity('7').streamKey, '/library/parts/7/file.flac');
    });

    test('a stream URL from a list row costs no request', () async {
      final (plex, adapter) = _plex();
      final row = _listEntity('7');
      final url = await plex.getStreamUrl(row.id, streamKey: row.streamKey);

      expect(adapter.requests, isEmpty);
      expect(url, contains('/library/parts/7/file.flac'));
    });

    test('without a streamKey it still resolves, with one lookup', () async {
      final (plex, adapter) = _plex();
      final url = await plex.getStreamUrl('7');

      expect(adapter.requestsTo('/library/metadata/7'), 1);
      expect(url, contains('/library/parts/7/file.flac'));
    });

    test('lyrics and details for one track share one lookup', () async {
      final (plex, adapter) = _plex();
      final (lyrics, item) = await (
        plex.getLyrics('7'),
        plex.getItem('7'),
      ).wait;

      expect(lyrics, isNotNull);
      expect(item?.sampleRate, 96000);
      expect(adapter.requestsTo('/library/metadata/7'), 1);
    });

    test('the detail cache is not emptied wholesale when it fills', () async {
      final (plex, adapter) = _plex();
      for (var i = 0; i < 201; i++) {
        await plex.getItem('$i');
      }
      adapter.requests.clear();
      // The most recent entries must still be served from the cache.
      for (var i = 150; i < 201; i++) {
        await plex.getItem('$i');
      }
      expect(adapter.requests, isEmpty);
    });
  });

  group('Plex transcode sessions', () {
    test('every session of a 500-track queue stays resolvable', () async {
      final (plex, _) = _plex();
      final markers = [
        for (var i = 0; i < 500; i++)
          plex.transcodes.register(
            itemId: '$i',
            partKey: '/library/parts/$i/file.flac',
            bitrateKbps: 192,
            codec: 'aac',
            playSessionId: 'session-$i',
          ),
      ];
      // The first registered is the one a FIFO cap evicted first.
      expect(await plex.transcodes.resolve(markers.first), isNotNull);
      expect(await plex.transcodes.resolve(markers.last), isNotNull);
    });

    test('retainOnly drops sessions that left the queue', () {
      final (plex, _) = _plex();
      for (var i = 0; i < 3; i++) {
        plex.transcodes.register(
          itemId: '$i',
          partKey: '/p/$i',
          bitrateKbps: 192,
          codec: 'aac',
          playSessionId: 's$i',
        );
      }
      final later = DateTime.now().add(
        PlexTranscodeSessionManager.registrationGrace * 2,
      );
      // Within the grace window nothing goes, queued or not.
      plex.transcodes.retainOnly({'s0'});
      expect(plex.transcodes.sessionCount, 3);
      // Past it, only the queued one survives.
      plex.transcodes.retainOnly({'s0'}, now: later);
      expect(plex.transcodes.sessionCount, 1);
    });
  });

  test('a lyrics-only change is a different track to Riverpod', () {
    final t = PlayableTrack(
      track: _song(1),
      mediaId: 'm',
      playSessionId: 'p',
      playbackSource: 'Streaming',
    );
    // Riverpod 3 filters notifications with ==. If lyrics were not part
    // of it, patching them in would never reach the lyrics screen.
    expect(t.copyWith(lyrics: 'la', detailsLoaded: true), isNot(t));
  });
}

/// A canned JSON answer.
http.StreamedResponse _answer(String body, int status) => http.StreamedResponse(
  Stream.value(utf8.encode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

/// A canned answer with no content type.
http.StreamedResponse _plain(String body, int status) =>
    http.StreamedResponse(Stream.value(utf8.encode(body)), status);
