import 'dart:async';

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Looks for new music in the folder or share in use at launch and whenever the
/// app comes back (`MusicServiceController.lookForChanges`). Watched by the
/// shell (`AppNavigation`).
final libraryCheckProvider = Provider<void>((ref) {
  Future<void> look() async {
    await ref.read(musicServiceControllerProvider.future);
    if (!ref.mounted) return;
    await ref.read(musicServiceControllerProvider.notifier).lookForChanges();
  }

  final listener = AppLifecycleListener(onResume: () => unawaited(look()));
  ref.onDispose(listener.dispose);
  unawaited(look());
});
