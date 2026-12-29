import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The servers whose tracks are queued: the queue outlives a switch, and each
/// of its tracks goes on asking the server it was built on.
class QueuedServers {
  QueuedServers(this._ref) {
    _ref
      ..listen(ownServerIdProvider, (_, _) => _follow())
      // The same server again, over a new connection.
      ..listen(ownMusicServiceProvider, (_, _) => _follow())
      ..onDispose(
        _ref
            .read(playbackServiceProvider)
            .queue
            .stream
            .listen((_) => _forget())
            .cancel,
      );
    // Removed while its tracks are queued: its session goes with it.
    _ref.onDispose(
      _ref
          .read(serverPurgeHooksProvider)
          .register((id) async => _services.remove(id)),
    );
    _follow();
  }

  final Ref _ref;

  /// The service last in use for each server.
  final _services = <String, MusicService>{};
  String? _own;

  void _follow() {
    final before = _own;
    final own = _own = _ref.read(ownServerIdProvider);
    if (own != null) {
      _services[own] = _ref.read(ownMusicServiceProvider);
    } else if (before != null) {
      // Signed out of, or removed: nothing more is asked of it.
      _services.remove(before);
    }
    _forget();
  }

  void _forget() {
    if (_services.length < 2) return;
    final queued = {
      for (final t in _ref.read(playbackServiceProvider).queue.value)
        t.serverId,
    };
    _services.removeWhere((id, _) => id != _own && !queued.contains(id));
  }

  /// The service [track] came from, or null when it can no longer be asked:
  /// a room's track, or one of a server that was removed.
  MusicService? serviceFor(PlayableTrack track) {
    if (track.room != null) return null;
    final id = track.serverId;
    return id == null || id == _ref.read(ownServerIdProvider)
        ? _ref.read(ownMusicServiceProvider)
        : _services[id];
  }

  /// Every service a queued track may ask.
  Iterable<MusicService> get all => _services.values;
}

final queuedServersProvider = Provider<QueuedServers>(QueuedServers.new);
