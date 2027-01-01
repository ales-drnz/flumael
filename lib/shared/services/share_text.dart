import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The system's own way to send a text to someone, on phones and tablets
/// (`ShareText.swift`, `MainActivity.kt`).
abstract final class ShareText {
  static const MethodChannel channel = MethodChannel('flumael/share');

  static bool get available =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  /// [from] is the button it opens out of, on an iPad.
  static Future<void> send(String text, {Rect? from}) =>
      channel.invokeMethod<void>('text', {
        'text': text,
        if (from != null)
          'from': [from.left, from.top, from.width, from.height],
      });
}
