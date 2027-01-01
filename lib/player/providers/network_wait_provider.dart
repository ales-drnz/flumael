import 'dart:async';

import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the player holds until the network is back.
final waitsForNetworkProvider = StreamProvider.autoDispose<bool>(
  (ref) => ref.watch(playbackServiceProvider).waitsForNetwork,
);

/// Whether the player gave up on the network and paused.
final gaveUpOnNetworkProvider = StreamProvider<bool>(
  (ref) => ref.watch(playbackServiceProvider).gaveUpOnNetwork,
);

/// Counts the times Play ended with nothing playing.
final couldNotPlayProvider = StreamProvider<int>(
  (ref) => ref.watch(playbackServiceProvider).couldNotPlay,
);

/// The wait, once there is a reason to say so: something should be playing,
/// and the wait is no hiccup. The players say it where the artist or
/// "Preparing next" stands.
class NetworkWaitShown extends Notifier<bool> {
  static const Duration after = Duration(seconds: 1);

  @override
  bool build() {
    final waits =
        ref.watch(waitsForNetworkProvider.select((s) => s.value ?? false)) &&
        ref.watch(
          playerControllerProvider.select(
            (s) => s.value?.playWhenReady ?? false,
          ),
        );
    if (waits) {
      final timer = Timer(after, () => state = true);
      ref.onDispose(timer.cancel);
    }
    return false;
  }
}

final networkWaitShownProvider =
    NotifierProvider.autoDispose<NetworkWaitShown, bool>(NetworkWaitShown.new);
