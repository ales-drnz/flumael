import 'dart:async';

import 'package:flumael/shared/services/age_signal.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'age_signal_provider.g.dart';

@Riverpod(keepAlive: true)
AgeSignalReader ageSignalReader(Ref ref) => const AgeSignalReader();

/// The system's word on the user's age, asked once in a launch, when the app
/// is first in sight: one that the home screen's widget started has no window.
@Riverpod(keepAlive: true)
class DeviceAge extends _$DeviceAge {
  bool _asked = false;

  @override
  AgeSignal build() {
    final reader = ref.watch(ageSignalReaderProvider);
    if (reader.available) {
      final life = AppLifecycleListener(onResume: () => unawaited(_ask()));
      ref.onDispose(life.dispose);
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        scheduleMicrotask(_ask);
      }
    }
    return AgeSignal.unknown;
  }

  Future<void> _ask() async {
    if (_asked) return;
    _asked = true;
    final signal = await ref.read(ageSignalReaderProvider).read();
    if (ref.mounted) state = signal;
  }
}
