// The playlists of the sidebar and of Home's shortcuts: every page of them, up
// to a limit, and an error when they cannot be read.

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/shared/providers/library_playlists.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Service extends NullMusicService {
  _Service(this.count, {this.fail = false});
  final int count;
  final bool fail;
  final starts = <int>[];

  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async {
    starts.add(startIndex);
    if (fail) throw StateError('down');
    return [
      for (var i = startIndex; i < count && i < startIndex + limit; i++)
        MediaEntity(id: 'pl$i', name: 'P$i', type: MediaItemType.playlist),
    ];
  }
}

Future<AsyncValue<List<MediaEntity>>> _read(_Service service) async {
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      isAuthenticatedProvider.overrideWithValue(true),
      musicServiceProvider.overrideWithValue(service),
      catalogueServiceProvider.overrideWithValue(service),
    ],
  );
  addTearDown(c.dispose);
  c.listen(libraryPlaylistsProvider, (_, _) {});
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
  return c.read(libraryPlaylistsProvider);
}

void main() {
  test('all of them, page by page', () async {
    final service = _Service(120);
    expect((await _read(service)).value, hasLength(120));
    expect(service.starts, [0, 50, 100]);
  });

  test('no more than the limit', () async {
    final service = _Service(900);
    expect((await _read(service)).value, hasLength(libraryPlaylistsLimit));
    expect(service.starts, [0, 50, 100, 150]);
  });

  test('a failure is not "none"', () async {
    final read = await _read(_Service(3, fail: true));
    expect(read.hasError, isTrue);
    expect(read.hasValue, isFalse);
  });
}
