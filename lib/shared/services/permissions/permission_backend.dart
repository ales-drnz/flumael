import 'dart:io';

import 'package:flumael/infrastructure/storage/audio_access.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the app asks the system for beside the notifications, which have their
/// own (`NotificationBackend`).
enum SystemPermission {
  /// iPhone, iPad, and a Mac from macOS 15.
  localNetwork,

  /// Android: the audio files of other apps.
  audio,
}

/// What the system answered.
enum PermissionAnswer {
  granted,

  /// No, and it may be asked again.
  refused,

  /// No, and only its settings change it.
  blocked,

  /// Nothing: with no network, for one, there is nothing to ask about.
  unknown,
}

/// A page of the system's settings.
enum SystemSettingsPage { app, notifications }

/// The system's permissions, behind a class so that the rules over them are
/// testable without a platform.
///
/// See `ios/Runner/Permissions.swift` and `MainActivity.kt`.
class PermissionBackend {
  const PermissionBackend();

  static const _channel = MethodChannel('flumael/permissions');

  /// Whether this system has [permission] at all.
  Future<bool> exists(SystemPermission permission) async {
    switch (permission) {
      case SystemPermission.audio:
        return Platform.isAndroid;
      case SystemPermission.localNetwork:
        if (defaultTargetPlatform != TargetPlatform.iOS &&
            defaultTargetPlatform != TargetPlatform.macOS) {
          return false;
        }
        return await _ask<bool>('asksForLocalNetwork') ?? false;
    }
  }

  /// Whether it is given, without asking; null where only asking can tell.
  Future<bool?> given(SystemPermission permission) async =>
      permission == SystemPermission.audio ? AudioAccess.granted() : null;

  /// Asks the system. A system that was asked before answers by itself, and
  /// shows nothing: [first] says that it was not.
  Future<PermissionAnswer> ask(
    SystemPermission permission, {
    required bool first,
  }) async {
    switch (permission) {
      case SystemPermission.localNetwork:
        return switch (await _ask<String>('localNetwork', first)) {
          'granted' => PermissionAnswer.granted,
          // The system asks for it only once.
          'denied' => PermissionAnswer.blocked,
          _ => PermissionAnswer.unknown,
        };
      case SystemPermission.audio:
        if (await AudioAccess.request()) return PermissionAnswer.granted;
        // The first time it may have been dismissed, which is no answer.
        return first || await _maySayWhy('audio')
            ? PermissionAnswer.refused
            : PermissionAnswer.blocked;
    }
  }

  /// Opens [page] of the system's settings; false where it has none.
  Future<bool> openSettings(SystemSettingsPage page) async =>
      await _ask<bool>('openSettings', page.name) ?? false;

  /// Android: whether a permission was refused once, and not for good.
  Future<bool> _maySayWhy(String permission) async =>
      await _ask<bool>('maySayWhy', permission) ?? false;

  /// As [_maySayWhy], for the notifications.
  Future<bool> notificationsMayBeAsked() => _maySayWhy('notifications');

  Future<T?> _ask<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    }
  }
}
