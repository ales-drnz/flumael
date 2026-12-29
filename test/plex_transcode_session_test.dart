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
