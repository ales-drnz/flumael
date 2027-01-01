import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/known_libraries.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Somewhere music comes from: a library of a server, a folder or a share.
@immutable
class MusicSource {
  final MusicServer server;

  /// Null for a server whose libraries are not known yet.
  final KnownLibrary? library;
  final bool inUse;

  const MusicSource({required this.server, this.library, required this.inUse});

  /// A folder is one library: only a server's are chosen.
  String? get libraryId => library?.id;

  String get key => '${server.id}/${libraryId ?? ''}';

  ArtworkRef? get artwork => library?.artworkOf(server.id);

  @override
  bool operator ==(Object other) =>
      other is MusicSource &&
      other.server == server &&
      other.library == library &&
      other.inUse == inUse;

  @override
  int get hashCode => Object.hash(server, library, inUse);
}

/// Every source there is, in the order the servers were added and each has its
/// libraries in: choosing one moves none.
final musicSourcesProvider = Provider.autoDispose<List<MusicSource>>((ref) {
  final (servers, active) = ref.watch(
    musicServiceControllerProvider.select(
      (s) => (s.value?.servers, s.value?.currentServer),
    ),
  );
  final known = ref.watch(knownLibrariesProvider);
  return [
    for (final server in servers ?? const <MusicServer>[])
      ..._of(server, known[server.id] ?? const [], active),
  ];
});

List<MusicSource> _of(
  MusicServer server,
  List<KnownLibrary> libraries,
  MusicServer? active,
) {
  final inUse = server.id == active?.id;
  if (libraries.isEmpty) return [MusicSource(server: server, inUse: inUse)];
  // With none chosen, or one that is gone, the first is played.
  final chosen =
      libraries.where((l) => l.id == active?.libraryId).firstOrNull ??
      libraries.first;
  return [
    for (final library in libraries)
      MusicSource(
        server: server,
        library: library,
        inUse: inUse && library.id == chosen.id,
      ),
  ];
}
