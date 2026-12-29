import 'dart:async';
import 'dart:convert';

import 'package:flumael/infrastructure/storage/app_secure_storage.dart';
import 'package:flumael/shared/services/discord/discord_client.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DiscordLink { none, linking, linked }

/// The Discord account linked to this device, if any: its tokens, in the
/// keychain, and the sign-in made with them.
///
/// Its operations run one after the other. A refresh spends the old tokens the
/// moment Discord answers, so nothing may start from them meanwhile, and it is
/// never given up half way.
class DiscordAccount {
  DiscordAccount(this._prefs, {FlutterSecureStorage? storage})
    : _storage = storage ?? appSecureStorage,
      state = ValueNotifier(
        (_prefs.getBool(linkedPrefKey) ?? false)
            ? DiscordLink.linked
            : DiscordLink.none,
      );

  /// Whether the keychain holds an account, so that it is asked only then.
  static const String linkedPrefKey = 'discord_account_linked';
  static const String storageKey = 'flumael_discord_account';

  /// New tokens are asked for this long before the old ones end.
  static const Duration _margin = Duration(days: 1);

  /// After a sign-in that got no answer.
  static const Duration _pause = Duration(minutes: 1);

  final SharedPreferences _prefs;
  final FlutterSecureStorage _storage;
  final ValueNotifier<DiscordLink> state;

  DiscordTokens? _tokens;
  DateTime? _notBefore;
  Future<void> _last = Future<void>.value();

  /// Completes once nothing is under way.
  Future<void> get idle => _last;

  Future<T> _inTurn<T>(Future<T> Function() body) {
    final turn = _last.then((_) => body());
    _last = turn.then<void>((_) {}, onError: (Object _) {});
    return turn;
  }

  /// Asks the user to link their account, and signs [client] in with it.
  Future<void> link(DiscordClient client) => _inTurn(() async {
    if (state.value != DiscordLink.none) return;
    state.value = DiscordLink.linking;
    try {
      await _save(await client.link());
      state.value = DiscordLink.linked;
    } catch (_) {
      state.value = DiscordLink.none;
      rethrow;
    }
  });

  /// Forgets the account, here and at Discord's.
  Future<void> unlink(DiscordClient client) => _inTurn(() async {
    final tokens = await _load();
    await _forget();
    client.signOut();
    if (tokens == null) return;
    try {
      await client.revoke(tokens.refresh);
    } on DiscordException catch (e, s) {
      // Nothing of it is left on this device; the user can still withdraw it in
      // Discord's own settings.
      ErrorReporter.report(e, s, source: 'discord', context: 'revoke');
    }
  });

  /// Whether [client] is signed in, signing it in when there is an account.
  Future<bool> signIn(DiscordClient client) async {
    // Not behind a [link], which waits for the user.
    if (state.value != DiscordLink.linked) return false;
    return _inTurn(() => _signIn(client));
  }

  Future<bool> _signIn(DiscordClient client) async {
    if (state.value != DiscordLink.linked) return false;
    final now = DateTime.now();
    final fresh = _tokens?.expires.isAfter(now.add(_margin)) ?? false;
    if (client.signedIn && fresh) return true;
    if (_notBefore?.isAfter(now) ?? false) return client.signedIn;
    try {
      var tokens = await _load();
      if (tokens == null) return false;
      if (tokens.expires.isBefore(now.add(_margin))) {
        tokens = await client.refresh(tokens.refresh);
        await _save(tokens);
      }
      await client.signIn(tokens.access);
      _notBefore = null;
      return true;
    } on DiscordUnreachableException {
      _notBefore = now.add(_pause);
      return client.signedIn;
    } on DiscordException catch (e, s) {
      ErrorReporter.report(e, s, source: 'discord', context: 'signIn');
      if (e.refused) {
        // Withdrawn in Discord's settings, or too old: to be linked again.
        await _forget();
        client.signOut();
      } else {
        _notBefore = now.add(_pause);
      }
      return client.signedIn;
    }
  }

  Future<DiscordTokens?> _load() async {
    if (_tokens case final tokens?) return tokens;
    try {
      final text = await _storage.read(key: storageKey);
      if (text == null) return null;
      final json = jsonDecode(text) as Map<String, Object?>;
      return _tokens = DiscordTokens(
        access: json['access']! as String,
        refresh: json['refresh']! as String,
        expires: DateTime.fromMillisecondsSinceEpoch(json['expires']! as int),
      );
    } catch (e, s) {
      // A keychain that does not open now may open later: nothing is erased.
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'discord',
        key: 'discord-account-read',
      );
      return null;
    }
  }

  Future<void> _save(DiscordTokens tokens) async {
    _tokens = tokens;
    await _prefs.setBool(linkedPrefKey, true);
    try {
      await _storage.write(
        key: storageKey,
        value: jsonEncode({
          'access': tokens.access,
          'refresh': tokens.refresh,
          'expires': tokens.expires.millisecondsSinceEpoch,
        }),
      );
    } catch (e, s) {
      // Good until the app is closed; then it asks to be linked again.
      ErrorReporter.report(e, s, source: 'discord', context: 'save');
    }
  }

  Future<void> _forget() async {
    _tokens = null;
    _notBefore = null;
    state.value = DiscordLink.none;
    await _prefs.remove(linkedPrefKey);
    try {
      await _storage.delete(key: storageKey);
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'discord', context: 'forget');
    }
  }
}
