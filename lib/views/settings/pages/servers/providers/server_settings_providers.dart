import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'server_settings_providers.g.dart';

/// How many files an indexing run reads before its library is counted again.
const int _countEvery = 250;

/// Albums, artists and songs of the server in use, for the server card.
///
/// Null with no server. Only the active server can be counted — the
/// services answer for the one they are connected to. Re-counts when the
/// library changes, when an indexing run ends and now and then during one.
@riverpod
Future<({int albums, int artists, int songs})?> activeLibraryCounts(
  Ref ref,
) async {
  final service = ref.watch(ownMusicServiceProvider);
  ref.watch(
    musicServiceControllerProvider.select(
      (s) => s.value?.currentServer?.libraryId,
    ),
  );
  ref.watch(
    localIndexingProvider.select(
      (s) => s.isIndexing ? s.scanned ~/ _countEvery : -1,
    ),
  );
  if (service is NullMusicService) return null;
  // One request on Jellyfin, one query on the indexed backends.
  final c = await service.getCounts();
  return (albums: c.albums, artists: c.artists, songs: c.songs);
}

/// The libraries (Plex sections, Jellyfin views) of the server in use.
/// Empty for Samba and local folders, which have none.
@riverpod
Future<List<MusicLibrary>> activeLibraries(Ref ref) {
  final service = ref.watch(ownMusicServiceProvider);
  if (service is NullMusicService) return Future.value(const []);
  return service.fetchLibraries();
}
