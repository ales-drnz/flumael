import 'dart:io';

import 'package:flutter/services.dart';

/// Android's permission to read the audio files of other apps: without it a
/// music folder looks empty, not unreadable. Every other platform has none.
///
/// See `MainActivity.kt`.
abstract final class AudioAccess {
  static const _channel = MethodChannel('flumael/audio_access');

  /// Whether music folders can be read, asking for it if it was not given.
  /// Android itself answers no, without a dialog, once refused twice.
  static Future<bool> request() async =>
      !Platform.isAndroid ||
      (await _channel.invokeMethod<bool>('request') ?? false);

  /// Whether music folders can be read now, without asking.
  static Future<bool> granted() async =>
      !Platform.isAndroid ||
      (await _channel.invokeMethod<bool>('granted') ?? false);
}
