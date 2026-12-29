import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/providers/request_scope_ref.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'library_data_providers.g.dart';

/// Read with `ref.read(.future)` by the album page's pager and by Play on a
/// card, so it carries no scope of its own (see [requestScopeOf]): its
/// request runs in its reader's — cancelled with the pager, never for Play.
@riverpod
Future<List<MediaEntity>> albumTracks(Ref ref, String albumId) async {
  final musicService = ref.watch(catalogueServiceProvider);
  return musicService.getAlbumTracks(albumId);
}

/// Like [albumTracksProvider]: no scope of its own, its reader's.
@riverpod
Future<List<MediaEntity>> playlistTracks(Ref ref, String playlistId) async {
  final musicService = ref.watch(catalogueServiceProvider);
  return musicService.getPlaylistTracks(playlistId);
}

/// The item as the server has it — the one network-backed half of
/// [itemEntity] / `playlistEntity`.
///
/// It is its own provider so that the local overlays those two apply (favourite
/// flag, renamed title) can change without a round trip: in one provider with
/// the fetch, flipping a favourite would fetch the item again. Invalidate THIS
/// provider when the server-side item changed (tracks added or removed, a
/// refresh); the overlay follows.
///
/// Its request is cancelled when the page that watched it closes, or when
/// it is invalidated before the answer came ([requestScopeOf]).
@riverpod
Future<MediaEntity?> serverItem(Ref ref, String itemId) async {
  final musicService = ref.watch(catalogueServiceProvider);
  return requestScopeOf(ref).run(() => musicService.getItem(itemId));
}

@riverpod
Future<MediaEntity?> itemEntity(Ref ref, String itemId) async {
  final entity = await ref.watch(serverItemProvider(itemId).future);
  if (entity == null) return null;

  final nameOverride = ref.watch(nameOverridesProvider)[itemId];
  final isFavorite = ref.watch(
    favoritesRepositoryProvider.select(
      (s) => s.effectiveFavorite(itemId, serverIsFavorite: entity.isFavorite),
    ),
  );

  return entity.copyWith(
    name: nameOverride ?? entity.name,
    isFavorite: isFavorite,
  );
}
