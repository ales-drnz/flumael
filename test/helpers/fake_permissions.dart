import 'dart:async';

import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';

/// A system that asks for [has], and answers what the test says.
class FakePermissions implements PermissionBackend {
  FakePermissions({this.has = const {}, this.answer, this.allowed = false});

  final Set<SystemPermission> has;

  /// What a question gets at once; null: it waits for [say].
  PermissionAnswer? answer;

  /// Whether the audio files may be read, as the system says it.
  bool allowed;

  /// Each question, and whether the app said it was the first.
  final asked = <bool>[];
  final opened = <SystemSettingsPage>[];
  Completer<PermissionAnswer>? _waiting;

  void say(PermissionAnswer answer) {
    _waiting!.complete(answer);
    _waiting = null;
  }

  @override
  Future<bool> exists(SystemPermission permission) async =>
      has.contains(permission);

  @override
  Future<bool?> given(SystemPermission permission) async =>
      permission == SystemPermission.audio ? allowed : null;

  @override
  Future<PermissionAnswer> ask(
    SystemPermission permission, {
    required bool first,
  }) async {
    asked.add(first);
    final said = answer ?? await (_waiting = Completer()).future;
    if (permission == SystemPermission.audio) {
      allowed = said == PermissionAnswer.granted;
    }
    return said;
  }

  @override
  Future<bool> openSettings(SystemSettingsPage page) async {
    opened.add(page);
    return true;
  }

  @override
  Future<bool> notificationsMayBeAsked() async => false;
}

/// On Wi-Fi, always.
class WifiOnly implements DeviceNetwork {
  const WifiOnly();

  @override
  Future<bool> onMobileData() async => false;

  @override
  Stream<bool> get offline => Stream.value(false);

  @override
  Stream<void> get connections => const Stream.empty();
}
