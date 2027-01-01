import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/shared/utils/local_address.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The name of the server in use, where the local network is the only way to
/// it; null for any other.
final localServerProvider = FutureProvider.autoDispose<String?>((ref) async {
  final server = ref.watch(
    musicServiceControllerProvider.select((s) => s.value?.currentServer),
  );
  if (server == null || server.type == 'local') return null;
  for (final address in server.addresses) {
    if (!await isOnLocalNetwork(address)) return null;
  }
  return server.name;
});
