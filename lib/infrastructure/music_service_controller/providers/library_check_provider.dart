import 'dart:async';

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Looks for new music in the folder or share in use at launch, whenever the
/// app comes back and when there is a network again (`MusicServiceController.lookForChanges`). Watched by the
/// shell (`AppNavigation`).
final libraryCheckProvider = Provider<void>((ref) {
  Future<void> look() async {
    await ref.read(musicServiceControllerProvider.future);
    if (!ref.mounted) return;
    await ref.read(musicServiceControllerProvider.notifier).lookForChanges();
  }

  final listener = AppLifecycleListener(onResume: () => unawaited(look()));
  final networks = ref
      .read(deviceNetworkProvider)
      .connections
      .listen(
        (_) => unawaited(look()),
        // A system that cannot say: coming back to the app still looks.
        onError: (Object e, StackTrace s) => ErrorReporter.reportOnce(
          e,
          s,
          source: 'network',
          key: 'connectivity',
          context: 'following the network',
        ),
      );
  ref.onDispose(() {
    listener.dispose();
    unawaited(networks.cancel());
  });
  unawaited(look());
});
