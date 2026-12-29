import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flumael/shared/services/discord/discord_activity.dart';
import 'package:flumael/shared/services/discord/discord_client.dart';
import 'package:flumael/shared/services/discord/discord_sdk_bindings.dart';
import 'package:flutter/services.dart';

/// The Discord Social SDK behind [DiscordClient].
///
/// The SDK works on threads of its own and hands its answers over only when
/// asked to ([sdkRunCallbacks]). They are asked for while something is waited
/// for, and slowly while an account is signed in: with neither, no timer runs.
class DiscordSdkClient implements DiscordClient {
  DiscordSdkClient._(this.applicationId) {
    clientInit(_self);
    clientSetApplicationId(_self, applicationId);
    clientSetStatusChangedCallback(
      _self,
      _onStatus.nativeFunction,
      nullptr,
      nullptr,
    );
  }

  final int applicationId;

  static const _channel = MethodChannel('flumael/discord');

  static Future<DiscordSdkClient> open(int applicationId) async {
    // On Android it reaches Discord through the activity (DiscordSdk.kt).
    if (Platform.isAndroid) await _channel.invokeMethod<void>('prepare');
    return DiscordSdkClient._(applicationId);
  }

  /// Whether this build carries the SDK.
  static final bool available = () {
    try {
      return Native.addressOf<NativeFunction<Void Function(Pointer<Void>)>>(
            sdkFree,
          ) !=
          nullptr;
    } on ArgumentError {
      return false;
    }
  }();

  static const Duration _busyPump = Duration(milliseconds: 50);
  static const Duration _idlePump = Duration(milliseconds: 500);

  /// A Discord that is not there may never answer at all.
  static const Duration answerTimeout = Duration(seconds: 10);

  // `Discord_ErrorType`, `Discord_Client_Status`, and the rest by their names
  // in the SDK.
  static const int _networkError = 1;
  static const int _clientNotReady = 3;
  static const int _aborted = 7;
  static const int _rpcError = 9;
  static const int _statusDisconnected = 0;
  static const int _statusReady = 3;
  static const int _listening = 2;
  static const int _statusShowsState = 1;
  static const int _bearer = 1;

  final Pointer<SdkObject> _self = calloc<SdkObject>();
  late final NativeCallable<SdkStatusCallback> _onStatus =
      NativeCallable<SdkStatusCallback>.isolateLocal(_statusChanged);

  Timer? _pump;
  int _waiting = 0;
  bool _signedIn = false;
  bool _closed = false;
  Completer<void>? _ready;

  void _keepPumping() {
    final every = _waiting > 0
        ? _busyPump
        : _signedIn
        ? _idlePump
        : null;
    _pump?.cancel();
    _pump = every == null || _closed
        ? null
        : Timer.periodic(every, (_) => sdkRunCallbacks());
  }

  /// Runs [start] with a callback of its own and waits for its answer.
  Future<T> _ask<T, C extends Function>(
    NativeCallable<C> Function(Completer<T>) callback,
    void Function(Pointer<NativeFunction<C>>) start, {
    Duration? timeout = answerTimeout,
  }) async {
    if (_closed) throw const DiscordUnreachableException('closed');
    final answer = Completer<T>();
    final native = callback(answer);
    _waiting++;
    _keepPumping();
    var answered = false;
    try {
      start(native.nativeFunction);
      final value = timeout == null
          ? await answer.future
          : await answer.future.timeout(
              timeout,
              onTimeout: () =>
                  throw const DiscordUnreachableException('no answer'),
            );
      answered = true;
      return value;
    } on DiscordException {
      answered = answer.isCompleted;
      rethrow;
    } finally {
      _waiting--;
      _keepPumping();
      // An answer may still come after the wait was given up, and it must find
      // its callback: that one is left for good.
      if (answered) native.close();
    }
  }

  Future<void> _askResult(
    void Function(Pointer<NativeFunction<SdkResultCallback>>) start,
  ) => _ask<void, SdkResultCallback>(
    (answer) => NativeCallable.isolateLocal((
      Pointer<SdkObject> result,
      Pointer<Void> _,
    ) {
      final error = _errorOf(result);
      if (answer.isCompleted) return;
      error == null ? answer.complete() : answer.completeError(error);
    }),
    start,
  );

  Future<DiscordTokens> _askTokens(
    void Function(Pointer<NativeFunction<SdkTokenCallback>>) start,
  ) => _ask<DiscordTokens, SdkTokenCallback>(
    (answer) => NativeCallable.isolateLocal((
      Pointer<SdkObject> result,
      SdkString access,
      SdkString refresh,
      int type,
      int expiresIn,
      SdkString scopes,
      Pointer<Void> _,
    ) {
      final error = _errorOf(result);
      final tokens = DiscordTokens(
        access: access.take(),
        refresh: refresh.take(),
        expires: DateTime.now().add(Duration(seconds: expiresIn)),
      );
      scopes.take();
      if (answer.isCompleted) return;
      error == null ? answer.complete(tokens) : answer.completeError(error);
    }),
    start,
    // Never given up: the old tokens may be spent already, and the new ones
    // are in the answer.
    timeout: null,
  );

  /// The failure in [result], which is the callback's to drop.
  static DiscordException? _errorOf(Pointer<SdkObject> result) {
    try {
      if (resultSuccessful(result)) return null;
      final type = resultType(result);
      final status = resultStatus(result);
      final message = using((arena) {
        final out = arena<SdkString>();
        resultError(result, out);
        return out.ref.take();
      });
      final text = '$message (type $type, status $status)';
      return switch (type) {
        _networkError ||
        _clientNotReady ||
        _rpcError => DiscordUnreachableException(text),
        // 429 only asks to wait.
        _ => DiscordException(
          text,
          refused: status >= 400 && status < 500 && status != 429,
          cancelled: type == _aborted,
        ),
      };
    } finally {
      resultDrop(result);
    }
  }

  @override
  Future<void> show(DiscordActivity activity) => _askResult(
    (callback) => using((arena) {
      Pointer<SdkObject> object(
        void Function(Pointer<SdkObject>) init,
        void Function(Pointer<SdkObject>) drop,
      ) {
        final self = arena<SdkObject>();
        init(self);
        arena.onReleaseAll(() => drop(self));
        return self;
      }

      final a = object(activityInit, activityDrop);
      activitySetType(a, _listening);
      activitySetStatusDisplayType(
        a,
        arena<Int32>()..value = _statusShowsState,
      );
      activitySetDetails(a, sdkString(arena, activity.details));
      activitySetState(a, sdkString(arena, activity.state));

      final times = object(timestampsInit, timestampsDrop);
      timestampsSetStart(times, activity.start.millisecondsSinceEpoch);
      if (activity.end case final end?) {
        timestampsSetEnd(times, end.millisecondsSinceEpoch);
      }
      activitySetTimestamps(a, times);

      final assets = object(assetsInit, assetsDrop);
      void set(
        void Function(Pointer<SdkObject>, Pointer<SdkString>) setter,
        String? value,
      ) {
        if (value != null) setter(assets, sdkString(arena, value));
      }

      set(assetsSetLargeImage, activity.largeImage);
      set(assetsSetLargeText, activity.largeText);
      set(assetsSetSmallImage, activity.smallImage);
      set(assetsSetSmallText, activity.smallText);
      activitySetAssets(a, assets);

      for (final b in activity.buttons) {
        final button = object(buttonInit, buttonDrop);
        buttonSetLabel(button, sdkString(arena, b.label).ref);
        buttonSetUrl(button, sdkString(arena, b.url).ref);
        activityAddButton(a, button);
      }
      clientUpdateRichPresence(_self, a, callback, nullptr, nullptr);
    }),
  );

  @override
  void clear() {
    if (_closed) return;
    clientClearRichPresence(_self);
  }

  @override
  Future<DiscordTokens> link() async {
    final verifier = calloc<SdkObject>();
    try {
      clientCreateCodeVerifier(_self, verifier);
      final (code, redirect) = await _ask<(String, String), SdkCodeCallback>(
        (answer) => NativeCallable.isolateLocal((
          Pointer<SdkObject> result,
          SdkString code,
          SdkString redirect,
          Pointer<Void> _,
        ) {
          final error = _errorOf(result);
          final value = (code.take(), redirect.take());
          if (answer.isCompleted) return;
          error == null ? answer.complete(value) : answer.completeError(error);
        }),
        (callback) => using((arena) {
          final challenge = arena<SdkObject>();
          verifierChallenge(verifier, challenge);
          final scopes = arena<SdkString>();
          clientGetDefaultPresenceScopes(scopes);
          final args = arena<SdkObject>();
          argsInit(args);
          argsSetClientId(args, applicationId);
          argsSetScopes(args, scopes.ref);
          argsSetCodeChallenge(args, challenge);
          clientAuthorize(_self, args, callback, nullptr, nullptr);
          argsDrop(args);
          challengeDrop(challenge);
          scopes.ref.take();
        }),
        // The user is reading Discord's page: [cancelLink] ends the wait.
        timeout: null,
      );
      return await _askTokens(
        (callback) => using((arena) {
          final secret = arena<SdkString>();
          verifierVerifier(verifier, secret);
          clientGetToken(
            _self,
            applicationId,
            sdkString(arena, code).ref,
            secret.ref,
            sdkString(arena, redirect).ref,
            callback,
            nullptr,
            nullptr,
          );
          secret.ref.take();
        }),
      );
    } finally {
      verifierDrop(verifier);
      calloc.free(verifier);
    }
  }

  @override
  void cancelLink() {
    if (!_closed) clientAbortAuthorize(_self);
  }

  @override
  Future<DiscordTokens> refresh(String refreshToken) => _askTokens(
    (callback) => using(
      (arena) => clientRefreshToken(
        _self,
        applicationId,
        sdkString(arena, refreshToken).ref,
        callback,
        nullptr,
        nullptr,
      ),
    ),
  );

  @override
  Future<void> revoke(String token) => _askResult(
    (callback) => using(
      (arena) => clientRevokeToken(
        _self,
        applicationId,
        sdkString(arena, token).ref,
        callback,
        nullptr,
        nullptr,
      ),
    ),
  );

  @override
  Future<void> signIn(String accessToken) async {
    await _askResult(
      (callback) => using(
        (arena) => clientUpdateToken(
          _self,
          _bearer,
          sdkString(arena, accessToken).ref,
          callback,
          nullptr,
          nullptr,
        ),
      ),
    );
    if (_closed) throw const DiscordUnreachableException('closed');
    if (_signedIn) return;
    final ready = _ready = Completer<void>();
    _signedIn = true;
    _waiting++;
    _keepPumping();
    try {
      clientConnect(_self);
      await ready.future.timeout(
        answerTimeout * 3,
        onTimeout: () => throw const DiscordUnreachableException('no answer'),
      );
    } catch (_) {
      signOut();
      rethrow;
    } finally {
      _ready = null;
      _waiting--;
      _keepPumping();
    }
  }

  void _statusChanged(int status, int error, int detail, Pointer<Void> _) {
    final ready = _ready;
    if (ready == null || ready.isCompleted) {
      // The SDK connects again by itself for as long as it can.
      if (status == _statusDisconnected && _signedIn) {
        _signedIn = false;
        _keepPumping();
      }
      return;
    }
    if (status == _statusReady) {
      ready.complete();
    } else if (status == _statusDisconnected) {
      ready.completeError(
        DiscordUnreachableException('disconnected (error $error, $detail)'),
      );
    }
  }

  @override
  bool get signedIn => _signedIn && _ready == null;

  @override
  void signOut() {
    if (_closed || !_signedIn) return;
    _signedIn = false;
    clientDisconnect(_self);
    _keepPumping();
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _pump?.cancel();
    // Dropping it takes the activity away, and answers what was waited for
    // with a failure at the next run.
    clientDrop(_self);
    sdkRunCallbacks();
    calloc.free(_self);
    // [_onStatus] stays: a last change of status may still be on its way.
  }
}
