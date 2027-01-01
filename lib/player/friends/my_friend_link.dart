import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// This device's friend link for a code on screen, read again when the
/// network changes; null while it has no address.
final myFriendLinkProvider = StreamProvider.autoDispose<String?>((ref) async* {
  final reachable = ref.watch(
    friendsControllerProvider.select((s) => s.reachable),
  );
  final friends = ref.read(friendsControllerProvider.notifier);
  final link = await friends.myLink();
  // Friends are still starting: there is nothing to say yet.
  if (link != null || reachable) yield link;
  if (!reachable) return;
  try {
    await for (final _ in ref.read(deviceNetworkProvider).connections) {
      yield await friends.myLink();
    }
  } catch (_) {
    // A system that cannot say: the link stays as it was read.
  }
});
