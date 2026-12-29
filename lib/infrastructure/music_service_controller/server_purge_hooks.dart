import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A server-removal step owned by a provider that cannot be reached from
/// `MusicServiceController`.
typedef ServerPurgeHook = Future<void> Function(String serverId);

/// The way `MusicServiceController.removeServer` reaches state held by
/// providers that depend on the controller themselves.
///
/// `DownloadService` listens to `ownServerIdProvider`, which is derived
/// from the controller — so the controller reading `downloadServiceProvider`
/// is a dependency loop, and riverpod 3 rejects it even for a `ref.read`
/// (`CircularDependencyError`).
///
/// This registry depends on nothing, so both sides can reach it: the owner
/// registers its purge in `build`, and the controller runs whatever is
/// registered.
class ServerPurgeHooks {
  final _hooks = <ServerPurgeHook>[];

  /// Adds [hook]; the returned callback removes it (pass it to
  /// `ref.onDispose`).
  void Function() register(ServerPurgeHook hook) {
    _hooks.add(hook);
    return () => _hooks.remove(hook);
  }

  /// Runs every registered hook for [serverId], one after another. A hook
  /// that throws does not stop the others; the errors are rethrown together
  /// once all have run, so the caller can report them.
  Future<void> run(String serverId) async {
    final errors = <(Object, StackTrace)>[];
    for (final hook in List.of(_hooks)) {
      try {
        await hook(serverId);
      } catch (e, s) {
        errors.add((e, s));
      }
    }
    if (errors.isNotEmpty) throw ServerPurgeFailure(errors);
  }
}

/// One or more [ServerPurgeHooks] failed.
class ServerPurgeFailure implements Exception {
  ServerPurgeFailure(this.errors);
  final List<(Object, StackTrace)> errors;

  @override
  String toString() =>
      'ServerPurgeFailure: ${errors.map((e) => e.$1).join('; ')}';
}

final serverPurgeHooksProvider = Provider<ServerPurgeHooks>(
  (ref) => ServerPurgeHooks(),
);
