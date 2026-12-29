import 'dart:async';

import 'package:flumael/infrastructure/domain/request_scope.dart';

/// Signing in again by itself, once, when a server refuses the session it gave.
///
/// - **One at a time**: a page asks for ten things and is refused ten times;
///   they wait for the same sign-in, which none of them cancels by leaving.
/// - **Never in a loop**: a new session refused too, within [again], is left
///   alone, and so is a wrong password, for good. A sign-in that reached
///   nobody is tried again after [pause].
class SessionRenewal {
  SessionRenewal(
    this._signIn, {
    required bool Function(Object error) isRefusal,
    DateTime Function()? now,
  }) : _isRefusal = isRefusal,
       _now = now ?? DateTime.now;

  /// Signs in and returns the new token; null when there is nothing to sign in
  /// with, or nothing wrong with the session.
  final Future<String?> Function() _signIn;

  /// Whether what [_signIn] threw is the password being refused.
  final bool Function(Object error) _isRefusal;
  final DateTime Function() _now;

  static const again = Duration(hours: 1);
  static const pause = Duration(minutes: 1);

  static final Object _inside = Object();

  /// Whether this code runs inside a sign-in started here: a refusal there is
  /// its answer, not a reason for another.
  static bool get isRunning => Zone.current[_inside] == true;

  Future<String?>? _running;
  String? _given;
  DateTime? _notBefore;
  bool _over = false;

  /// The token to use in place of [refused], or null when there is none: the
  /// refusal stands.
  Future<String?> renew(String? refused) {
    if (isRunning) return Future.value();
    if (_running case final running?) return running;
    // A request that was on its way when the session changed.
    if (_given != null && refused != _given) return Future.value(_given);
    if (_over || (_notBefore?.isAfter(_now()) ?? false)) return Future.value();
    return _running = runZoned(
      () => RequestScope.detached(_renew),
      zoneValues: {_inside: true},
    ).whenComplete(() => _running = null);
  }

  Future<String?> _renew() async {
    try {
      final token = await _signIn();
      _notBefore = _now().add(again);
      if (token != null) _given = token;
      return token;
    } catch (e) {
      if (_isRefusal(e)) _over = true;
      _notBefore = _now().add(pause);
      // The refusal that was asked about is the answer.
      return null;
    }
  }
}
