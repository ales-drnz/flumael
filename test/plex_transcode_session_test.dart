import 'dart:async';
import 'dart:io';

import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/servers/plex/plex_transcode_session_manager.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// What the player gets for a transcode marker, over a Plex that answers,
/// refuses, or is not there.
class _Plex extends http.BaseClient {
  final decisions = <Uri>[];
  Object? failure;
  int status = 200;

  /// While set, an answer waits on it.
  Completer<void>? hold;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    decisions.add(request.url);
    await hold?.future;
    if (failure case final e?) throw e;
    return http.StreamedResponse(
      Stream.value('{"MediaContainer":{"generalDecisionCode":1000}}'.codeUnits),
      status,
      headers: {'content-type': 'application/json'},
      request: request,
    );
  }
}

void main() {
  late _Plex plex;
  late PlexTranscodeSessionManager transcodes;
  late String marker;

  setUp(() {
    ErrorReporter.resetForTest();
    plex = _Plex();
    final client = PlexClient(
      credentials: const PlexCredentials(
        clientIdentifier: 'test-client',
        product: 'Flumael',
        version: '0.0.0-test',
        device: 'test',
        deviceName: 'test',
        platform: 'test',
      ),
      httpClient: plex,
    );
    client.setToken('token');
    client.connect('http://plex.test:32400');
    transcodes = PlexTranscodeSessionManager(client);
    marker = transcodes.register(
      itemId: '7',
      partKey: '/library/parts/7/file.flac',
      bitrateKbps: 192,
      codec: 'aac',
      playSessionId: 's1',
    );
  });

  // Past the time a session just given is left alone.
  final later = DateTime.now().add(const Duration(minutes: 5));

  String? sessionOf(String? url) => Uri.parse(url!).queryParameters['session'];

  test('a server out of reach is said, and asked again', () async {
    plex.failure = const SocketException('no route');
    await expectLater(
      transcodes.resolve(marker),
      throwsA(predicate<Object>(isNetworkFailure)),
    );
    plex.failure = null;
    expect(await transcodes.resolve(marker), contains('/start.mpd'));
  });

  test('a server that fails plays the original, for that open alone', () async {
    plex.status = 500;
    expect(await transcodes.resolve(marker), contains('/library/parts/7/'));
    plex.status = 200;
    expect(await transcodes.resolve(marker), contains('/start.mpd'));
  });

  test('the prefetch and the load share one decision', () async {
    plex.hold = Completer<void>();
    final early = transcodes.resolve(marker);
    final load = transcodes.resolve(marker);
    plex.hold!.complete();
    expect(await early, await load);
    await transcodes.resolve(marker);
    expect(plex.decisions, hasLength(1));
  });

  test('a retry gets a new session, which stays', () async {
    final first = await transcodes.resolve(marker);
    final second = await transcodes.resolve(marker, isRetry: true);
    expect(sessionOf(second), isNot(sessionOf(first)));
    expect(await transcodes.resolve(marker), second);
    expect(transcodes.sessionCount, 1);
  });

  test('an answer to the session before a retry is not kept', () async {
    plex.hold = Completer<void>();
    final early = transcodes.resolve(marker);
    final retry = transcodes.resolve(marker, isRetry: true);
    plex.hold!.complete();
    expect(sessionOf(await early), isNot(sessionOf(await retry)));
    expect(await transcodes.resolve(marker), await retry);
  });

  test('a session that Plex closed is not opened again', () async {
    final first = await transcodes.resolve(marker);
    plex.status = 404;
    await transcodes.ping('s1', now: later);
    plex.status = 200;
    final second = await transcodes.resolve(marker);
    expect(sessionOf(second), isNot(sessionOf(first)));
    expect(await transcodes.resolve(marker), second);
  });

  test('a ping that fails otherwise changes nothing', () async {
    final first = await transcodes.resolve(marker);
    plex.status = 503;
    await transcodes.ping('s1', now: later);
    plex
      ..status = 200
      ..failure = const SocketException('no route');
    await transcodes.ping('s1', now: later);
    plex.failure = null;
    expect(await transcodes.resolve(marker), first);
  });

  test(
    'the answer to a ping of the session before is not of this one',
    () async {
      await transcodes.resolve(marker);
      plex
        ..hold = Completer<void>()
        ..status = 404;
      final late = transcodes.ping('s1', now: later);
      final hold = plex.hold!;
      plex.hold = null;
      plex.status = 200;
      final second = await transcodes.resolve(marker, isRetry: true);
      plex.status = 404;
      hold.complete();
      await late;
      plex.status = 200;
      expect(await transcodes.resolve(marker), second);
    },
  );

  test('a session just given is not doubted, nor stopped', () async {
    final first = await transcodes.resolve(marker);
    plex.status = 404;
    await transcodes.ping('s1');
    plex.status = 200;
    transcodes.stopLeft({});
    expect(await transcodes.resolve(marker), first);
    expect(plex.decisions.where((u) => u.path.endsWith('/stop')), isEmpty);
  });

  test('one the player left is stopped once, and is another after', () async {
    final first = await transcodes.resolve(marker);
    transcodes.stopLeft({'s1'}, now: later);
    expect(await transcodes.resolve(marker), first);
    transcodes
      ..stopLeft({}, now: later)
      ..stopLeft({}, now: later);
    await pumpEventQueue();
    final stops = plex.decisions.where((u) => u.path.endsWith('/stop'));
    expect(stops.map((u) => u.queryParameters['session']), ['s1']);
    expect(
      sessionOf(await transcodes.resolve(marker)),
      isNot(sessionOf(first)),
    );
  });

  test('one that leaves the queue is stopped, if it was opened', () async {
    transcodes.retainOnly({}, now: later);
    await pumpEventQueue();
    expect(plex.decisions, isEmpty);
    marker = transcodes.register(
      itemId: '8',
      partKey: '/library/parts/8/file.flac',
      bitrateKbps: 192,
      codec: 'aac',
      playSessionId: 's2',
    );
    await transcodes.resolve(marker);
    transcodes.retainOnly({}, now: later);
    await pumpEventQueue();
    expect(plex.decisions.last.path, endsWith('/stop'));
  });

  for (final status in [429, 503]) {
    test('a download refused for now ($status) is not the original', () async {
      plex.status = status;
      await expectLater(
        transcodes.buildDownloadUrl(
          itemId: '7',
          bitrateKbps: 128,
          codec: 'aac',
          directFallbackUrl: 'http://plex.test/file.flac',
          directFallbackExt: 'flac',
        ),
        throwsA(predicate<Object>(isServerError)),
      );
    });
  }
}
