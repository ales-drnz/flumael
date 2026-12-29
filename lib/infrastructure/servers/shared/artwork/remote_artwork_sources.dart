import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'remote_artwork_sources.g.dart';

/// Artwork namespaces that are not the connected server, with the service
/// that fetches their covers.
///
/// Used for the listening room this device is a guest in. Its tracks carry
/// the host's ids, cached under the room's own namespace, and their covers
/// come from the host (`/art`), never from the guest's server — which would
/// look the ids up and find nothing, or worse, something else.
/// `artworkPathProvider` consults this when a ref's server is not the
/// active one; without an entry it answers null.
@Riverpod(keepAlive: true)
class RemoteArtworkSources extends _$RemoteArtworkSources {
  @override
  Map<String, MusicService> build() => const {};

  void put(String serverId, MusicService service) =>
      state = {...state, serverId: service};

  void remove(String serverId) {
    if (!state.containsKey(serverId)) return;
    state = {
      for (final e in state.entries)
        if (e.key != serverId) e.key: e.value,
    };
  }
}
