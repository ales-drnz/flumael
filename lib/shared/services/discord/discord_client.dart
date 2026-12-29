import 'package:flumael/shared/services/discord/discord_activity.dart';

/// Discord did not do what it was asked.
class DiscordException implements Exception {
  const DiscordException(
    this.message, {
    this.refused = false,
    this.cancelled = false,
  });

  final String message;

  /// Discord answered, and the answer was no: asking again changes nothing.
  final bool refused;

  /// The user, or [DiscordClient.cancelLink], gave it up.
  final bool cancelled;

  @override
  String toString() => 'DiscordException: $message';
}

/// Nobody answers: Discord is not open, or not installed, or the network is
/// away. Not an error, since it may come at any time.
class DiscordUnreachableException extends DiscordException {
  const DiscordUnreachableException(super.message);
}

/// The sign-in of a linked account. Its [toString] keeps them to itself.
class DiscordTokens {
  const DiscordTokens({
    required this.access,
    required this.refresh,
    required this.expires,
  });

  final String access;
  final String refresh;
  final DateTime expires;

  @override
  String toString() => 'DiscordTokens(<redacted>)';
}

/// What Flumael asks of Discord. [DiscordSdkClient] in the app, a fake in the
/// tests.
abstract interface class DiscordClient {
  /// Shows [activity], and completes once Discord took it.
  ///
  /// Throws a [DiscordUnreachableException] when there is no Discord to show
  /// it, a [DiscordException] when it was refused.
  Future<void> show(DiscordActivity activity);

  /// Shows nothing any more.
  void clear();

  /// Asks the user to link their account, in Discord or in the browser.
  Future<DiscordTokens> link();

  /// Gives up a [link] that is waiting for the user.
  void cancelLink();

  /// New tokens for old. The old ones are spent the moment Discord answers.
  Future<DiscordTokens> refresh(String refreshToken);

  /// Withdraws what the user agreed to in [link].
  Future<void> revoke(String token);

  /// Signs the client in with an account's access token: from here on the
  /// activity shows with no Discord open on this device.
  Future<void> signIn(String accessToken);

  /// Whether an account is signed in. Discord may end it by itself.
  bool get signedIn;

  /// Goes back to the Discord on this device.
  void signOut();

  void close();
}
