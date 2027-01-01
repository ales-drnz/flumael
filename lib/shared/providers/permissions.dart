import 'dart:async';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/utils/local_address.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The system's side. Overridden in tests with a fake.
final permissionBackendProvider = Provider<PermissionBackend>(
  (_) => const PermissionBackend(),
);

/// How a [SystemPermission] stands.
enum PermissionStatus {
  /// This system does not ask for it.
  notNeeded,
  notAsked,
  granted,

  /// Refused, and it may be asked again.
  refused,

  /// Refused, and only the system's settings change it.
  blocked;

  bool get allowed => this == notNeeded || this == granted;
  bool get isRefusal => this == refused || this == blocked;
}

/// A server is on the local network, which the user has not let the app use:
/// nothing was sent.
class LocalNetworkRefused implements Exception {
  const LocalNetworkRefused();

  @override
  String toString() => 'The local network may not be used';
}

/// The permissions of the system: **asked for before what needs them is
/// tried**, and waited for. Nobody else asks the system, nor tries the local
/// network to make it ask.
///
/// Apple has no way to read the one for the local network without asking, so
/// the last answer is kept, and checked when the app comes back to the front.
final permissionsProvider =
    NotifierProvider<Permissions, Map<SystemPermission, PermissionStatus>>(
      Permissions.new,
    );

/// How [SystemPermission] stands.
final permissionProvider = Provider.family<PermissionStatus, SystemPermission>(
  (ref, permission) => ref.watch(
    permissionsProvider.select(
      (s) => s[permission] ?? PermissionStatus.notNeeded,
    ),
  ),
);

class Permissions extends Notifier<Map<SystemPermission, PermissionStatus>> {
  static String _key(SystemPermission p) => 'permission_${p.name}';

  final Map<SystemPermission, Future<PermissionStatus>> _asking = {};
  AppLifecycleListener? _lifecycle;
  Future<void>? _ready;

  @override
  Map<SystemPermission, PermissionStatus> build() {
    ref.onDispose(() => _lifecycle?.dispose());
    _ready = null;
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(ready());
    });
    return const {};
  }

  PermissionBackend get _backend => ref.read(permissionBackendProvider);

  PermissionStatus of(SystemPermission p) =>
      state[p] ?? PermissionStatus.notNeeded;

  /// What is known of each, read once.
  Future<void> ready() => _ready ??= _read();

  Future<void> _read() async {
    final found = <SystemPermission, PermissionStatus>{};
    for (final p in SystemPermission.values) {
      try {
        if (!await _backend.exists(p)) continue;
        final prefs = await SharedPreferences.getInstance();
        final kept = PermissionStatus.values
            .where((s) => s.name == prefs.getString(_key(p)))
            .firstOrNull;
        found[p] = switch (await _backend.given(p)) {
          true => PermissionStatus.granted,
          // It was given, and the system took it back.
          false when kept == PermissionStatus.granted =>
            PermissionStatus.refused,
          _ => kept ?? PermissionStatus.notAsked,
        };
      } catch (e, s) {
        _report(e, s);
      }
    }
    if (!ref.mounted || found.isEmpty) return;
    state = found;
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(refresh()));
    // Changed while the app was closed, maybe.
    if (found.values.any((s) => s.isRefusal)) unawaited(_look());
  }

  /// Once what is being asked has been answered.
  Future<void> settled() => Future.wait([..._asking.values]);

  /// Asks the system for [p], and answers once the user has. Where it was
  /// asked before, it answers by itself. Never throws.
  Future<PermissionStatus> ask(SystemPermission p) async {
    await ready();
    if (!ref.mounted || of(p) == PermissionStatus.notNeeded) {
      return PermissionStatus.notNeeded;
    }
    return _asking[p] ??= _ask(p).whenComplete(() {
      // Not returned: it is this very future, which would wait for itself.
      _asking.remove(p);
    });
  }

  Future<PermissionStatus> _ask(SystemPermission p) async {
    try {
      final answer = await _backend.ask(
        p,
        first: of(p) == PermissionStatus.notAsked,
      );
      final now = switch (answer) {
        PermissionAnswer.granted => PermissionStatus.granted,
        PermissionAnswer.refused => PermissionStatus.refused,
        PermissionAnswer.blocked => PermissionStatus.blocked,
        PermissionAnswer.unknown => null,
      };
      if (now == null || !ref.mounted) return of(p);
      await _keep(p, now);
      return now;
    } catch (e, s) {
      _report(e, s);
      return ref.mounted ? of(p) : PermissionStatus.notNeeded;
    }
  }

  Future<void> _keep(SystemPermission p, PermissionStatus now) async {
    if (of(p) != now) state = {...state, p: now};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(p), now.name);
  }

  /// Looks again at what was asked before: the settings may have changed it.
  Future<void> refresh() async {
    await ready();
    await _look();
  }

  Future<void> _look() async {
    for (final p in SystemPermission.values) {
      if (!ref.mounted) return;
      final now = of(p);
      if (now == PermissionStatus.notNeeded || _asking.containsKey(p)) continue;
      try {
        final given = await _backend.given(p);
        if (!ref.mounted) return;
        if (given == null) {
          if (now != PermissionStatus.notAsked) await ask(p);
        } else if (given != now.allowed) {
          if (given) {
            await _keep(p, PermissionStatus.granted);
          } else if (now == PermissionStatus.granted) {
            await _keep(p, PermissionStatus.refused);
          }
        }
      } catch (e, s) {
        _report(e, s);
      }
    }
  }

  /// Whether reaching a server at one of [addresses] needs the local network,
  /// and it is not given. On mobile data there is none to use.
  Future<bool> missingFor(Iterable<String> addresses) async {
    await ready();
    if (!ref.mounted) return false;
    if (of(SystemPermission.localNetwork).allowed) return false;
    if (await ref.read(deviceNetworkProvider).onMobileData()) return false;
    for (final address in addresses) {
      if (await isOnLocalNetwork(address)) return ref.mounted;
    }
    return false;
  }

  /// Before something is asked of a server at [addresses]: the system is asked
  /// for the local network, if that is where it is and it never was. With
  /// [refuse] a no is a [LocalNetworkRefused], where no other address is left.
  Future<void> beforeReaching(
    Iterable<String> addresses, {
    bool refuse = false,
  }) async {
    if (!await missingFor(addresses)) return;
    const p = SystemPermission.localNetwork;
    if (of(p) == PermissionStatus.notAsked) {
      await ask(p);
    } else if (refuse) {
      // The settings may have changed it since.
      await refresh();
    }
    if (!refuse || !ref.mounted || !of(p).isRefusal) return;
    for (final address in addresses) {
      if (!await isOnLocalNetwork(address)) return;
    }
    throw const LocalNetworkRefused();
  }

  Future<bool> openSettings([
    SystemSettingsPage page = SystemSettingsPage.app,
  ]) => _backend.openSettings(page);

  void _report(Object e, StackTrace s) => ErrorReporter.report(
    e,
    s,
    source: 'permissions',
    context: 'asking the system',
  );
}
