import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether the user has reached [AgeSignal.minimum], as far as the system says.
enum AgeSignal {
  oldEnough,
  tooYoung,

  /// The law asks nothing here, the user did not share it, or the system does
  /// not know.
  unknown;

  /// From this age Discord can be turned on, in every country: the highest
  /// that Discord asks for anywhere.
  static const int minimum = 16;

  /// What the ages from [lower] to [upper] say, either of them null when open.
  static AgeSignal of(int? lower, int? upper) {
    if (lower != null && lower >= minimum) return oldEnough;
    if (upper != null && upper <= minimum) return tooYoung;
    return unknown;
  }
}

/// The age range that the App Store or Google Play shares with an app. Some
/// laws make every app ask for it at launch, and others forbid it where no law
/// does: the system knows which, and is asked that first
/// (`AgeRange.swift`, `AgeRange.kt`).
///
/// The range is neither kept, nor logged, nor sent.
class AgeSignalReader {
  const AgeSignalReader();

  static const _channel = MethodChannel('flumael/age_range');

  /// Only these systems' stores say it to this app.
  bool get available =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  /// The system may show a question of its own: only with the app in sight.
  Future<AgeSignal> read() async {
    try {
      final range = await _channel.invokeListMethod<int?>(
        'read',
        AgeSignal.minimum,
      );
      if (range == null || range.length != 2) return AgeSignal.unknown;
      return AgeSignal.of(range[0], range[1]);
    } on MissingPluginException {
      return AgeSignal.unknown;
    } on PlatformException catch (e, s) {
      ErrorReporter.reportOnce(e, s, source: 'age', key: 'age-range');
      return AgeSignal.unknown;
    }
  }
}
