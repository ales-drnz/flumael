import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'server_settings_providers.g.dart';

/// The libraries (Plex sections, Jellyfin views) of the server in use.
/// Empty for Samba and local folders, which have none.
@riverpod
Future<List<MusicLibrary>> activeLibraries(Ref ref) {
  final service = ref.watch(ownMusicServiceProvider);
  if (service is NullMusicService) return Future.value(const []);
  return service.fetchLibraries();
}
