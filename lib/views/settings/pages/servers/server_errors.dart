import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/music_service_controller/sign_in_required.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';

/// What to tell the user when a server of [type] could not be used: what to
/// check, never the exception. Reports [error] unless it is the server
/// being away or refusing the sign-in, which are not the app's failures.
String serverErrorText(
  AppLocalizations l10n,
  Object error,
  StackTrace stack, {
  required String type,
  required String context,
}) {
  final auth = switch (error) {
    PlexException(:final isAuthError) => isAuthError,
    JellyfinException(:final isAuthError) => isAuthError,
    Smb2Exception(:final isAuthError) => isAuthError,
    _ => false,
  };
  if (error is SignInRequired) return l10n.settingsServersSignInRequired;
  if (auth) return l10n.settingsServersSmbAuthFailed;
  if (isNetworkFailure(error)) return l10n.settingsServersSmbUnreachable;
  ErrorReporter.report(error, stack, source: 'server', context: context);
  return type == 'local'
      ? l10n.settingsServersFolderFailed
      : l10n.settingsServersConnectFailed;
}

/// What a refused Plex / Jellyfin connection is about.
enum SignInErrorPlace { address, user, password, form }

/// Which field [error] is about, and what to write under it.
///
/// A Jellyfin server is signed in to at its address; a Plex account at
/// plex.tv, so a network failure there says nothing about the address.
(SignInErrorPlace, String) signInError(
  AppLocalizations l10n,
  Object error,
  StackTrace stack, {
  required String type,
}) {
  switch (error) {
    case PlexException(isAuthError: true) ||
        JellyfinException(isAuthError: true):
      return (SignInErrorPlace.password, l10n.settingsServersSmbAuthFailed);
    case JellyfinException(
      type: JellyfinErrorType.notFound ||
          JellyfinErrorType.badRequest ||
          JellyfinErrorType.parse,
    ):
      return (SignInErrorPlace.address, l10n.settingsServersNotJellyfin);
  }
  if (isNetworkFailure(error)) {
    return type == 'plex'
        ? (SignInErrorPlace.form, l10n.settingsServersPlexTvUnreachable)
        : (SignInErrorPlace.address, l10n.settingsServersSmbUnreachable);
  }
  return (
    SignInErrorPlace.form,
    serverErrorText(l10n, error, stack, type: type, context: 'login'),
  );
}
