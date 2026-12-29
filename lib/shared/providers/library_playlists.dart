import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/providers/live_library_updates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How many playlists [libraryPlaylistsProvider] reads at most. A list of
/// this length may have been cut: the Library's own list has them all.
const libraryPlaylistsLimit = 200;

/// The playlists Home's shortcuts show, and the sidebar while songs are
/// dragged: by name, up to [libraryPlaylistsLimit]. An error when they cannot
/// be read, never an empty list. Read again when a playlist is made here
/// ([libraryMutationSignalProvider]) and when the server says its lists
/// changed.
final libraryPlaylistsProvider =
    StreamNotifierProvider.autoDispose<LibraryPlaylists, List<MediaEntity>>(
      LibraryPlaylists.new,
    );

class LibraryPlaylists extends StreamNotifier<List<MediaEntity>> {
  /// What one `getPlaylists` answers unless told otherwise.
  static const _page = 50;

  /// The library whose playlists were last read to the end.
  MusicService? _whole;

  @override
  Stream<List<MediaEntity>> build() async* {
    if (!ref.watch(isAuthenticatedProvider)) {
      yield const [];
      return;
    }
    ref.watch(libraryMutationSignalProvider);
    ref.watch(libraryLiveRevisionProvider);
    final service = ref.watch(musicServiceProvider);
    // By id: a playlist made while the pages are read moves one across them.
    final all = <String, MediaEntity>{};
    for (var at = 0; at < libraryPlaylistsLimit; at += _page) {
      final page = await service.getPlaylists(startIndex: at);
      for (final p in page) {
        all.putIfAbsent(p.id, () => p);
      }
      if (page.length < _page) break;
      // The first time they show as they come; read again, the list on
      // screen stays whole until the new one is.
      if (!identical(_whole, service)) yield [...all.values];
    }
    _whole = service;
    yield [...all.values];
  }
}

/// [libraryPlaylistsProvider] with this app's own changes over it: a new
/// name at once, a deleted one gone at once.
List<MediaEntity> watchPlaylists(WidgetRef ref) {
  final names = ref.watch(nameOverridesProvider);
  final gone = ref.watch(deletedEntityIdsProvider);
  return [
    for (final p
        in ref.watch(libraryPlaylistsProvider).value ?? const <MediaEntity>[])
      if (!gone.contains(p.id))
        if (names[p.id] case final name?) p.copyWith(name: name) else p,
  ];
}
