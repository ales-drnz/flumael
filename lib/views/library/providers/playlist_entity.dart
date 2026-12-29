import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'playlist_entity.g.dart';

/// A playlist as the server has it, with this app's rename and favourite
/// over it.
@riverpod
Future<MediaEntity?> playlistEntity(Ref ref, String playlistId) async {
  final entity = await ref.watch(serverItemProvider(playlistId).future);
  if (entity == null) return null;

  final nameOverride = ref.watch(nameOverridesProvider)[playlistId];
  final isFavorite = ref.watch(
    favoritesRepositoryProvider.select(
      (s) =>
          s.effectiveFavorite(playlistId, serverIsFavorite: entity.isFavorite),
    ),
  );

  return entity.copyWith(
    name: nameOverride ?? entity.name,
    isFavorite: isFavorite,
  );
}
