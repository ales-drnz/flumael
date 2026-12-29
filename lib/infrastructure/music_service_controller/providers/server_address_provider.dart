import 'dart:async';

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The address in use of the server in use, where it has several and one of
/// them answered; null otherwise.
final serverAddressProvider = NotifierProvider<ServerAddress, String?>(
  ServerAddress.new,
);

class ServerAddress extends Notifier<String?> {
  @override
  String? build() {
    // Another server: nothing is known of it yet.
    ref.watch(ownServerIdProvider);
    return null;
  }

  void use(String address) => state = address;
}

/// Looks again for the address that answers whenever the network may be
/// another: the system says so, or the app comes back to the front. Of every
/// server, since one that is not in use may still have tracks in the queue.
/// Nothing runs where each has one address. Watched by the shell (`AppNavigation`).
final serverAddressCheckProvider = Provider<void>((ref) {
  final several = ref.watch(
    musicServiceControllerProvider.select(
      (s) => s.value?.servers.any((s) => s.otherUrls.isNotEmpty) ?? false,
    ),
  );
  if (!several) return;
  final controller = ref.read(musicServiceControllerProvider.notifier);
  unawaited(controller.checkAddress(changed: false));
  void look() => unawaited(controller.checkAddress());
  final networks = ref
      .read(deviceNetworkProvider)
      .connections
      .listen(
        (_) => look(),
        // A system that cannot say: coming back to the app still asks.
        onError: (Object e, StackTrace s) => ErrorReporter.reportOnce(
          e,
          s,
          source: 'network',
          key: 'connectivity',
          context: 'following the network',
        ),
      );
  final lifecycle = AppLifecycleListener(onResume: look);
  ref.onDispose(() {
    lifecycle.dispose();
    unawaited(networks.cancel());
  });
});
