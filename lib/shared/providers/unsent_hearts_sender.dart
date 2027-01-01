import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/favourites/unsent_hearts.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Read at the launch, with a window or without.
final unsentHeartsSenderProvider = Provider<UnsentHeartsSender>((ref) {
  final sender = UnsentHeartsSender(ref);
  ref.onDispose(sender._rest);
  return sender;
});

/// Tells the server in use of the favourites it missed ([UnsentHeartStore]): as it
/// comes into use, with a new connection, when it answers to another change,
/// and now and then. What it refuses for good is taken back.
class UnsentHeartsSender {
  UnsentHeartsSender(this._ref) {
    _ref.listen(ownMusicServiceProvider, (_, _) => unawaited(send()));
    final answers = _hearts.answers.listen((took) {
      if (!took) {
        _tryLater();
      } else if (_timer != null) {
        unawaited(send());
      }
    });
    _ref.onDispose(answers.cancel);
    unawaited(send());
  }

  final Ref _ref;

  UnsentHeartStore get _hearts => _ref.read(unsentHeartsProvider);

  /// Between two tries, while there is something to send.
  @visibleForTesting
  static Duration again = const Duration(minutes: 10);

  /// The items in a row the server fails on before it is left alone.
  static const int _failures = 3;

  Timer? _timer;
  StreamSubscription<void>? _connections;
  Future<void>? _sending;

  Future<void> send() => _sending ??= RequestScope.detached(
    _sendToAll,
  ).whenComplete(() => _sending = null);

  /// Once more when the server is another at the end: who asked for that one
  /// was given this run.
  Future<void> _sendToAll() async {
    while (_ref.mounted) {
      final serverId = _ref.read(ownServerIdProvider);
      final service = _ref.read(ownMusicServiceProvider);
      await _send(serverId, service);
      if (!_ref.mounted || _isInUse(serverId, service)) return;
    }
  }

  bool _isInUse(String? serverId, MusicService service) =>
      _ref.read(ownServerIdProvider) == serverId &&
      identical(_ref.read(ownMusicServiceProvider), service);

  Future<void> _send(String? serverId, MusicService service) async {
    try {
      // Another service of the same server comes with its own turn.
      if (serverId == null || !service.capabilities.favourites) {
        return _rest();
      }
      var left = false;
      var inRow = 0;
      for (final heart in await _hearts.of(serverId)) {
        final id = heart.item.id;
        final sent = await _hearts.inTurn(serverId, id, () async {
          if (!_ref.mounted || !_isInUse(serverId, service)) return null;
          // As it is by now.
          final now = await _hearts.one(serverId, id);
          if (now == null) return true;
          try {
            await service.toggleFavorite(id, now.favourite);
          } catch (e, s) {
            if (isNetworkFailure(e) || isRequestCancelled(e)) rethrow;
            if (isServerError(e) || isSignInRefused(e)) return false;
            _report(e, s, 'telling of a favourite');
            await _hearts.told(serverId, id);
            _takeBack(serverId, id, now.favourite);
            return true;
          }
          await _hearts.told(serverId, id);
          return true;
        });
        if (sent == null) return;
        if (sent) {
          inRow = 0;
          continue;
        }
        left = true;
        if (++inRow == _failures) break;
      }
      left ? _tryLater() : _rest();
    } catch (e, s) {
      if (!isNetworkFailure(e) && !isRequestCancelled(e)) {
        _report(e, s, 'telling of the favourites');
      }
      _tryLater();
    }
  }

  void _takeBack(String serverId, String id, bool favourite) {
    if (!_ref.mounted || _ref.read(ownServerIdProvider) != serverId) return;
    _ref
        .read(favoritesRepositoryProvider.notifier)
        .applyServerFavorite(id, !favourite);
  }

  void _tryLater() {
    if (!_ref.mounted) return;
    _timer?.cancel();
    _timer = Timer(again, () => unawaited(send()));
    _connections ??= _ref
        .read(deviceNetworkProvider)
        .connections
        .listen(
          (_) => unawaited(send()),
          onError: (Object e, StackTrace s) => ErrorReporter.reportOnce(
            e,
            s,
            source: 'network',
            key: 'connections',
            context: 'waiting for a connection',
          ),
        );
  }

  /// Nothing left to send.
  void _rest() {
    _timer?.cancel();
    _timer = null;
    unawaited(_connections?.cancel());
    _connections = null;
  }

  static void _report(Object e, StackTrace s, String what) =>
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'favourites',
        key: 'unsent-send',
        context: what,
      );
}
