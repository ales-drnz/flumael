import 'dart:async';

import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where a [PermissionPass] stands.
enum PassStage {
  /// What the permission is for, before the system asks.
  explain,

  /// The system is asking.
  asking,

  /// The user said no.
  refused,

  /// It was given on this page, and what it was for is under way: shown only
  /// while the page waits.
  open,
}

/// The user went on without the permission: nothing failed.
class PassedBy implements Exception {
  const PassedBy();
}

/// The way of one page through a permission: it says what it is for, has the
/// system ask, and waits. Refused, it stays until the permission is given in
/// the settings, and then goes on by itself, or until the user takes another
/// way. The page shows its [stage]; null, there is nothing to show.
class PermissionPass extends ChangeNotifier {
  PermissionPass(this._ref);

  /// How often a refusal is looked at again while it is in sight: a Mac shows
  /// its settings beside the app.
  static const Duration lookEvery = Duration(seconds: 3);

  final WidgetRef _ref;

  PassStage? _stage;
  PassStage? get stage => _stage;

  SystemPermission _what = SystemPermission.localNetwork;
  SystemPermission get what => _what;

  /// Who is to be reached, as the page calls it; empty for a search.
  String name = '';

  /// The servers of the network are to be looked for: a no is no obstacle.
  bool _searching = false;

  /// Only the system's settings change the refusal.
  bool get blocked => _permissions.of(_what) == PermissionStatus.blocked;

  Completer<bool>? _going;
  ProviderSubscription<PermissionStatus>? _sub;
  Timer? _looks;
  bool _gone = false;

  Permissions get _permissions => _ref.read(permissionsProvider.notifier);

  /// Returns once [what] is allowed, or the system says nothing about it; at
  /// once where it is already, or where [attempt] is given up. Throws
  /// [PassedBy] when the user goes [without] it.
  Future<void> through(
    SystemPermission what, {
    required RequestScope attempt,
    String name = '',
  }) => _go(what, attempt: attempt, name: name);

  /// As [through] for the local network, where one of [addresses] is on it.
  Future<void> toReach(
    Iterable<String> addresses, {
    required RequestScope attempt,
    required String name,
  }) async {
    _end(true);
    _clear();
    if (!await _permissions.missingFor(addresses)) return;
    if (_gone || attempt.isCancelled) return;
    await _go(SystemPermission.localNetwork, attempt: attempt, name: name);
  }

  /// Before the servers of the network are looked for. Asked only once: what
  /// was refused is said in the place of what would be found.
  Future<void> toSearch({required RequestScope attempt}) async {
    const p = SystemPermission.localNetwork;
    _clear();
    await _permissions.ready();
    if (_gone || attempt.isCancelled) return;
    if (_permissions.of(p) != PermissionStatus.notAsked) return;
    await _go(p, attempt: attempt, searching: true);
  }

  Future<void> _go(
    SystemPermission what, {
    required RequestScope attempt,
    String name = '',
    bool searching = false,
  }) async {
    _end(true);
    _clear();
    final permissions = _permissions;
    await permissions.ready();
    if (_gone || attempt.isCancelled || permissions.of(what).allowed) return;
    if (permissions.of(what).isRefusal) await permissions.refresh();
    if (_gone || attempt.isCancelled) return;
    final now = permissions.of(what);
    if (now.allowed) return;
    _what = what;
    this.name = name;
    _searching = searching;
    final going = _going = Completer<bool>();
    attempt.onCancel(() {
      if (identical(going, _going)) _end(true);
    });
    _sub = _ref.listenManual(permissionProvider(what), (_, now) {
      if (now.allowed && _stage != PassStage.asking) _end(true, given: true);
    });
    now.isRefusal ? _refuse() : _show(PassStage.explain);
    if (!await going.future) throw const PassedBy();
  }

  /// The page's button.
  void press() {
    if (_stage != PassStage.explain && _stage != PassStage.refused) return;
    if (blocked) {
      unawaited(_permissions.openSettings());
    } else {
      unawaited(_ask());
    }
  }

  Future<void> _ask() async {
    final going = _going;
    _looks?.cancel();
    _show(PassStage.asking);
    final now = await _permissions.ask(_what);
    if (_gone || !identical(going, _going)) return;
    // Nothing said: what is tried next tells.
    now.isRefusal && !_searching ? _refuse() : _end(true, given: now.allowed);
  }

  void _refuse() {
    _looks?.cancel();
    if (_what == SystemPermission.localNetwork) {
      _looks = Timer.periodic(lookEvery, (_) {
        final state = WidgetsBinding.instance.lifecycleState;
        // A Mac's window beside the settings is in sight, and not resumed.
        if (state == null ||
            state == AppLifecycleState.resumed ||
            state == AppLifecycleState.inactive) {
          unawaited(_permissions.refresh());
        }
      });
    }
    _show(PassStage.refused);
  }

  /// The other way, where there is one.
  void without() => _end(false);

  void _show(PassStage stage) {
    _stage = stage;
    if (!_gone) notifyListeners();
  }

  void _clear() {
    if (_stage == null) return;
    _stage = null;
    if (!_gone) notifyListeners();
  }

  void _end(bool on, {bool given = false}) {
    final going = _going;
    if (going == null) return;
    _going = null;
    _looks?.cancel();
    _looks = null;
    _sub?.close();
    _sub = null;
    _stage = given && name.isNotEmpty ? PassStage.open : null;
    going.complete(on);
    if (!_gone) notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _end(true);
    super.dispose();
  }
}
