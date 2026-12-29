import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Riverpod 3 retries every failing provider 10 times over ~38 s by default.
/// With the server down that is over half a minute of "loading" and 11 requests
/// from each kept-alive provider, and a 404 or a refused token, which no retry
/// can change, would be asked about eleven times too.
void main() {
  const connectionError = PlexException(
    'refused',
    type: PlexErrorType.connection,
  );

  /// The server answered [status], classified the way `dart_plex` does.
  PlexException badResponse(int status, {Duration? retryAfter}) =>
      PlexException(
        'HTTP $status',
        statusCode: status,
        retryAfter: retryAfter,
        type: switch (status) {
          401 || 403 => PlexErrorType.auth,
          404 => PlexErrorType.notFound,
          >= 500 => PlexErrorType.serverError,
          _ => PlexErrorType.badRequest,
        },
      );

  test('a network failure is retried twice, then shown', () {
    expect(appRetryPolicy(0, connectionError), const Duration(seconds: 1));
    expect(appRetryPolicy(1, connectionError), const Duration(seconds: 2));
    expect(appRetryPolicy(2, connectionError), isNull);
    expect(appRetryPolicy(0, const SocketException('down')), isNotNull);
    expect(appRetryPolicy(2, const SocketException('down')), isNull);
    // What package:http throws outside the two clients.
    expect(appRetryPolicy(0, http.ClientException('refused')), isNotNull);
    const jellyfin = JellyfinException('slow', type: JellyfinErrorType.timeout);
    expect(appRetryPolicy(0, jellyfin), const Duration(seconds: 1));
  });

  test('SMB errors follow the same rules as Plex and Jellyfin', () {
    const lost = Smb2Exception('lost', type: Smb2ErrorType.connection);
    const timeout = Smb2Exception('slow', type: Smb2ErrorType.timeout);
    const inUse = Smb2Exception('locked', type: Smb2ErrorType.inUse);
    const auth = Smb2Exception('refused', type: Smb2ErrorType.auth);
    const missing = Smb2Exception('gone', type: Smb2ErrorType.notFound);
    const stopped = Smb2Exception('stop', type: Smb2ErrorType.cancelled);

    expect(isNetworkFailure(lost), isTrue);
    expect(appRetryPolicy(0, lost), const Duration(seconds: 1));
    expect(appRetryPolicy(0, timeout), const Duration(seconds: 1));
    // A file another client holds is the share answering "not now".
    expect(isServerError(inUse), isTrue);
    expect(appRetryPolicy(0, inUse), const Duration(seconds: 1));
    expect(appRetryPolicy(0, auth), isNull);
    expect(appRetryPolicy(0, missing), isNull);
    expect(isRequestCancelled(stopped), isTrue);
    expect(appRetryPolicy(0, stopped), isNull);
  });

  test('a 429 is retried, after the Retry-After the server asked for', () {
    expect(appRetryPolicy(0, badResponse(429)), const Duration(seconds: 1));
    expect(
      appRetryPolicy(
        0,
        badResponse(429, retryAfter: const Duration(seconds: 5)),
      ),
      const Duration(seconds: 5),
    );
    // Never longer than maxRetryAfter.
    expect(
      appRetryPolicy(
        0,
        badResponse(503, retryAfter: const Duration(minutes: 5)),
      ),
      maxRetryAfter,
    );
  });

  test('a cancelled request is never retried', () {
    const plex = PlexException('stop', type: PlexErrorType.cancelled);
    const jellyfin = JellyfinException(
      'stop',
      type: JellyfinErrorType.cancelled,
    );
    for (final error in [plex, jellyfin]) {
      expect(isRequestCancelled(error), isTrue);
      expect(isNetworkFailure(error), isFalse);
      expect(appRetryPolicy(0, error), isNull);
    }
  });

  test('a 5xx is retried twice, like the network', () {
    const plex = PlexException('boom', type: PlexErrorType.serverError);
    const jellyfin = JellyfinException(
      'boom',
      type: JellyfinErrorType.serverError,
    );
    for (final error in [plex, jellyfin, badResponse(503)]) {
      expect(
        appRetryPolicy(0, error),
        const Duration(seconds: 1),
        reason: '$error',
      );
      expect(
        appRetryPolicy(1, error),
        const Duration(seconds: 2),
        reason: '$error',
      );
      expect(appRetryPolicy(2, error), isNull, reason: '$error');
    }
  });

  test('client exceptions are classified by their type', () {
    const timeout = PlexException('slow', type: PlexErrorType.timeout);
    const notFound = PlexException('gone', type: PlexErrorType.notFound);
    expect(isNetworkFailure(timeout), isTrue);
    expect(isNetworkFailure(notFound), isFalse);
    expect(isServerError(notFound), isFalse);
    expect(isServerError(badResponse(404)), isFalse);
    expect(isServerError(badResponse(500)), isTrue);
  });

  test('nothing else is retried at all', () {
    final never = <Object>[
      Exception('parse'),
      const FormatException('not json'),
      const PlexException('no', type: PlexErrorType.auth),
      const PlexException('gone', type: PlexErrorType.notFound),
      const PlexException('bad', type: PlexErrorType.parse),
      const JellyfinException('no', type: JellyfinErrorType.auth),
      const JellyfinException('gone', type: JellyfinErrorType.notFound),
      badResponse(401),
      badResponse(404),
      const RoomRequestFailed(RoomRequestError.denied),
    ];
    for (final error in never) {
      expect(appRetryPolicy(0, error), isNull, reason: '$error');
    }
  });

  testWidgets('a provider against a dead server builds three times in total', (
    tester,
  ) async {
    // testWidgets runs in fake time: the retry timers fire on pump.
    var builds = 0;
    final provider = FutureProvider<int>((ref) async {
      builds++;
      throw connectionError;
    });
    final c = ProviderContainer(retry: appRetryPolicy);
    addTearDown(c.dispose);
    c.listen(provider, (_, _) {});

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    // Riverpod's default is at 6 builds after 10 s, and still going.
    expect(builds, 1 + maxNetworkRetries);
    expect(c.read(provider).hasError, isTrue);
  });

  testWidgets('a provider that gets a 404 builds once', (tester) async {
    var builds = 0;
    final provider = FutureProvider<int>((ref) async {
      builds++;
      throw const PlexException('gone', type: PlexErrorType.notFound);
    });
    final c = ProviderContainer(retry: appRetryPolicy);
    addTearDown(c.dispose);
    c.listen(provider, (_, _) {});

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(builds, 1);
    expect(c.read(provider).hasError, isTrue);
  });
}
