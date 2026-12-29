import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/widgets/collection/collection_file.dart';

/// Saves [tracks], the playlist called [name], as an `.m3u8` where the user
/// says. Whether it was saved: not when they changed their mind.
Future<bool> exportPlaylist(
  CollectionFiles files,
  MusicService library,
  String name,
  List<MediaEntity> tracks,
) async {
  final Object service = library;
  if (service is! TrackPaths) return false;
  final paths = await service.pathsOf([for (final t in tracks) t.id]);
  return files.save(
    '${_fileName(name)}.m3u8',
    M3u.encode([
      for (final t in tracks)
        if (paths[t.id] case final path?)
          (
            path: path,
            title: t.name,
            artist: t.artist,
            seconds: switch (t.durationTicks) {
              final ticks? => ticks ~/ 10000000,
              null => null,
            },
          ),
    ]),
  );
}

/// [name] without what a file's name cannot have.
String _fileName(String name) {
  final plain = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_').trim();
  return plain.isEmpty || plain.startsWith('.') ? 'playlist$plain' : plain;
}
