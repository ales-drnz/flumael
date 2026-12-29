import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the system sends the sound on an iPhone or an iPad
/// (ios/Runner/AirPlay.swift): the name of what plays it in the place of the
/// device, null while the device does. A change made in Control Center comes
/// here too.
class AirPlayOutput extends Notifier<String?> {
  @visibleForTesting
  static const channel = MethodChannel('flumael/air_play');

  /// Whether the system has a picker of outputs for the app.
  static bool get isSupported => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  String? build() {
    if (!isSupported) return null;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'output') state = call.arguments as String?;
    });
    ref.onDispose(() => channel.setMethodCallHandler(null));
    _ask();
    return null;
  }

  Future<void> _ask() async {
    try {
      final name = await channel.invokeMethod<String>('output');
      if (ref.mounted) state = name;
    } on MissingPluginException {
      // The pictures of the stores and the tests: no system to ask.
    }
  }
}

final airPlayOutputProvider =
    NotifierProvider.autoDispose<AirPlayOutput, String?>(AirPlayOutput.new);
