import 'dart:async';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:http/http.dart' as http;

/// The app's automatic-retry policy for failing providers (riverpod 3
/// retries every provider that throws an `Exception`, by default).
///
/// Riverpod's default is 10 retries backing off from 200 ms to 6.4 s: about 38
/// s of a provider showing "loading" for a server that is down, and 11 requests
/// per provider. With the Home screen's per-genre providers kept alive and
/// prefetched, that is hundreds of requests and no error on screen for over
/// half a minute.
///
/// A transient failure — the network ([isNetworkFailure]) or a 5xx
/// ([isServerError]) — is retried twice (after 1 s and 2 s): enough to ride
/// out a blip, a Wi-Fi still coming up at launch or a server restarting,
/// and then the error is shown and the user's Retry takes over.
///
/// **Nothing else is retried.** A 401 or 403, a 404, a response that does not
/// parse, a listening room's host refusing a request: asking again gets the
/// same answer, with the page on "loading" the whole while.
///
/// **A cancelled request is never retried** ([isRequestCancelled]): the
/// page, search or provider that wanted it is gone.
///
/// A server that said when to come back (`Retry-After` on a 429 or 503,
/// `PlexException.retryAfter` / `JellyfinException.retryAfter`) is asked
/// then, up to [maxRetryAfter].
Duration? appRetryPolicy(int retryCount, Object error) {
  if (isRequestCancelled(error)) return null;
  if (!isNetworkFailure(error) && !isServerError(error)) return null;
  if (retryCount >= maxNetworkRetries) return null;
  final backoff = const Duration(seconds: 1) * (retryCount + 1);
  final asked = switch (error) {
    PlexException(:final retryAfter) => retryAfter,
    JellyfinException(:final retryAfter) => retryAfter,
    _ => null,
  };
  if (asked == null || asked <= backoff) return backoff;
  return asked > maxRetryAfter ? maxRetryAfter : asked;
}

/// The longest wait a server's `Retry-After` gets from [appRetryPolicy].
const maxRetryAfter = Duration(seconds: 10);

/// Retries granted to a transient failure by [appRetryPolicy].
const maxNetworkRetries = 2;

/// Whether [error] is the server answering it cannot right now — a 5xx,
/// or `429 Too Many Requests`: it is up, and failing for now, so worth
/// asking again, unlike another 4xx. The clients classify it
/// (`isTransient` is this or a network failure).
bool isServerError(Object error) => switch (error) {
  PlexException(:final isTransient, :final isNetworkFailure) =>
    isTransient && !isNetworkFailure,
  JellyfinException(:final isTransient, :final isNetworkFailure) =>
    isTransient && !isNetworkFailure,
  // A file another client holds open or locked: the share is up.
  Smb2Exception(:final isTransient, :final isNetworkFailure) =>
    isTransient && !isNetworkFailure,
  _ => false,
};

/// Whether [error] means "could not talk to the server", as opposed to the
/// server answering with something we can't use. The Plex, Jellyfin and
/// SMB clients say so themselves (`isNetworkFailure`: a connection that failed
/// or timed out); `http.ClientException` is what `package:http` throws for
/// the same outside them.
bool isNetworkFailure(Object error) => switch (error) {
  SocketException() ||
  TimeoutException() ||
  HttpException() ||
  http.ClientException() ||
  LocalNetworkRefused() => true,
  PlexException(:final isNetworkFailure) => isNetworkFailure,
  JellyfinException(:final isNetworkFailure) => isNetworkFailure,
  Smb2Exception(:final isNetworkFailure) => isNetworkFailure,
  _ => false,
};

/// Whether [error] is the server refusing the session, which could not be
/// opened again by itself (`SessionRenewal`): the user has to sign in. A `403`
/// is not: it refuses one thing, to somebody it knows.
bool isSignInRefused(Object error) => switch (error) {
  PlexException(:final statusCode) => statusCode == 401 || statusCode == 498,
  JellyfinException(:final statusCode) => statusCode == 401,
  _ => false,
};

/// Whether [error] is a request cancelled through a `RequestScope` (or a
/// backend cancel token): not a failure — nothing to report, show or
/// retry.
bool isRequestCancelled(Object error) => switch (error) {
  PlexException(:final isCancelled) => isCancelled,
  JellyfinException(:final isCancelled) => isCancelled,
  Smb2Exception(:final isCancelled) => isCancelled,
  _ => false,
};
