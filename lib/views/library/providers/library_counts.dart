import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'library_counts.g.dart';

/// How many of a section's things the library in use holds.
@riverpod
Future<int> libraryCount(Ref ref, LibrarySortCategory category) {
  final service = ref.watch(musicServiceProvider);
  return switch (category) {
    LibrarySortCategory.albums => service.getAlbumsCount(),
    LibrarySortCategory.artists => service.getArtistsCount(),
    LibrarySortCategory.genres => service.getGenresCount(),
    LibrarySortCategory.playlists => service.getPlaylistsCount(),
    LibrarySortCategory.songs ||
    LibrarySortCategory.artistDetail ||
    LibrarySortCategory.genreDetail ||
    LibrarySortCategory.other => service.getSongsCount(),
  };
}

/// Where each letter starts among the library's songs by name, or null where
/// the library in use does not say.
@riverpod
Future<List<LetterRun>?> songLetters(Ref ref) async {
  final service = ref.watch(musicServiceProvider);
  return service is LetteredLibrary
      ? (service as LetteredLibrary).songLetters()
      : null;
}
