import 'dart:async';

import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart' show Device;

/// The outputs there are, as they come and go.
final audioDevicesProvider = StreamProvider.autoDispose<List<Device>>(
  (ref) => ref.watch(playbackServiceProvider).audioDevices,
);

/// The output in use out of [there]: the [chosen] one, or the system's while
/// that is away.
String outputInUse(String chosen, List<Device> there) =>
    there.any((d) => d.name == chosen) ? chosen : 'auto';

/// The output chosen in the settings, while it is not there and the system's
/// plays in its place; null the rest of the time.
final missingOutputProvider = StreamProvider<String?>((ref) {
  final missing = ref.watch(playbackServiceProvider).missingDevice;
  final told = StreamController<String?>();
  void tell() => told.add(missing.value);
  missing.addListener(tell);
  tell();
  ref.onDispose(() {
    missing.removeListener(tell);
    unawaited(told.close());
  });
  return told.stream;
});
