// The genres' tiles: each with the cover of one of its albums, read a few at a
// time and only for those that are there, and never a row left half empty.
import 'dart:async';

import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/shared/providers/genre_covers.dart';
import 'package:flumael/shared/widgets/library/genre_tiles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Service extends NullMusicService {
  final asked = <String>[];
  final waiting = <Completer<void>>[];
  bool fail = false;

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async {
    asked.add(genreId);
    final gate = Completer<void>();
    waiting.add(gate);
    await gate.future;
    if (fail) throw StateError('no');
    return [
      MediaEntity(id: 'bare-$genreId', name: 'A', type: MediaItemType.album),
      MediaEntity(
        id: 'al-$genreId',
        name: 'B',
        type: MediaItemType.album,
        imageTag: 't',
      ),
    ];
  }

  void answer() {
    final all = [...waiting];
    waiting.clear();
    for (final gate in all) {
      gate.complete();
    }
  }
}

void main() {
  late _Service service;
  late ProviderContainer container;

  setUp(() {
    service = _Service();
    container = ProviderContainer(
      overrides: [
        catalogueServiceProvider.overrideWithValue(service),
        ownMusicServiceProvider.overrideWithValue(NullMusicService()),
      ],
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
  });

  ProviderSubscription<AsyncValue<MediaEntity?>> watch(String id) =>
      container.listen(genreCoverProvider((id: id, own: false)), (_, _) {});

  test('an album with a picture stands for the genre, three asked at a time, '
      'and none for a tile that is gone', () async {
    final tiles = [for (var i = 0; i < 6; i++) watch('g$i')];
    await pumpEventQueue();
    expect(service.asked, ['g0', 'g1', 'g2']);

    tiles[3].close();
    await pumpEventQueue();
    service.answer();
    await pumpEventQueue();
    expect(service.asked, ['g0', 'g1', 'g2', 'g4', 'g5']);
    expect(tiles.first.read().value?.id, 'al-g0');

    service.answer();
    await pumpEventQueue();
    // Kept for the next time the tile is in sight.
    tiles.first.close();
    await pumpEventQueue();
    expect(watch('g0').read().value?.id, 'al-g0');
    expect(service.asked, hasLength(5));
  });

  test('an answer that did not come leaves the icon, and is asked again the '
      'next time', () async {
    service.fail = true;
    final tile = watch('g0');
    await pumpEventQueue();
    service.answer();
    await pumpEventQueue();
    expect(tile.read(), isA<AsyncData<MediaEntity?>>());
    expect(tile.read().value, isNull);

    tile.close();
    await pumpEventQueue();
    service.fail = false;
    final again = watch('g0');
    await pumpEventQueue();
    service.answer();
    await pumpEventQueue();
    expect(again.read().value?.id, 'al-g0');
  });

  test('a short selection fills whole rows', () {
    // Two in a row, whatever the phone.
    expect(GenreTiles.fitting(358, 8), 8);
    expect(GenreTiles.fitting(358, 7), 6);
    expect(GenreTiles.fitting(358, 1), 1);
    // Five in a row.
    expect(GenreTiles.fitting(960, 8), 5);
    expect(GenreTiles.fitting(960, 4), 4);
    expect(GenreTiles.fitting(960, 30, most: 6), 5);
    // Seven: a row of them, though it is more than the most.
    expect(GenreTiles.fitting(1290, 30, most: 6), 7);
    expect(GenreTiles.fitting(358, 30, most: 6), 6);
  });
}
