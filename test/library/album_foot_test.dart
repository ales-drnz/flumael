// Under an album's songs: the artist's other albums and what goes with it,
// asked for only when the end of the songs is near.
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/artist_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/real_fonts.dart';
import 'library_harness.dart';

const _album = MediaEntity(
  id: 'al1',
  name: 'Luce di marea',
  type: MediaItemType.album,
  artist: 'Neon Harbour',
  artistId: 'ar1',
);

MediaEntity _song(String id, {String album = 'al1', String artist = 'ar1'}) =>
    MediaEntity(
      id: id,
      name: 'Song $id',
      type: MediaItemType.song,
      artist: 'Artist $artist',
      artistId: artist,
      album: 'Album $album',
      albumId: album,
      durationTicks: 4 * 60 * 10000000,
    );

class _Service extends FakeMusicService {
  _Service({this.others = 3, int similar = 4, bool down = false}) {
    supportsRadio = true;
    radio = (_) => down
        ? throw Exception('raw words')
        : [
            for (var i = 0; i < similar; i++)
              _song('r$i', album: 'near$i', artist: 'b$i'),
          ];
  }

  final int others;
  int asked = 0;

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async {
    asked++;
    return [
      _album,
      for (var i = 0; i < others; i++)
        MediaEntity(
          id: 'o$i',
          name: 'Other $i',
          type: MediaItemType.album,
          artistId: artistId,
        ),
    ];
  }
}

Future<LibraryRig> _pump(
  WidgetTester tester,
  _Service service, {
  int songs = 3,
  MediaEntity album = _album,
}) => pumpLibrary(
  tester,
  AlbumPage(id: 'al1', album: album),
  service: service,
  overrides: [
    itemEntityProvider.overrideWith((ref, id) async => album),
    albumTracksProvider.overrideWith(
      (ref, id) async => [for (var i = 0; i < songs; i++) _song('t$i')],
    ),
  ],
);

void main() {
  setUpAll(loadRealFonts);

  testWidgets('the other albums, without this one, then what goes with it', (
    tester,
  ) async {
    final rig = await _pump(tester, _Service());
    final others = tester.getTopLeft(find.text('More albums by Neon Harbour'));
    final similar = tester.getTopLeft(find.text('Similar to Luce di marea'));
    expect(others.dy, lessThan(similar.dy));
    expect(find.text('Other 0'), findsOneWidget);
    expect(find.text('Luce di marea'), findsOneWidget);
    await tester.tap(find.text('All'));
    expect((rig.opened.single as ArtistPage).id, 'ar1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('neither is there with nothing to show', (tester) async {
    await _pump(tester, _Service(others: 0, similar: 2));
    expect(find.textContaining('More albums by'), findsNothing);
    expect(find.textContaining('Similar to'), findsNothing);
    await _pump(tester, _Service(others: 0, down: true));
    expect(find.textContaining('Similar to'), findsNothing);
    expect(find.text('Song t0'), findsOneWidget);
  });

  testWidgets('an album of several artists has no others', (tester) async {
    final service = _Service();
    await _pump(
      tester,
      service,
      album: _album.copyWith(artist: 'Various Artists'),
    );
    expect(service.asked, 0);
    expect(find.textContaining('More albums by'), findsNothing);
  });

  testWidgets('nothing is asked for before the end is near', (tester) async {
    final service = _Service();
    await _pump(tester, service, songs: 80);
    expect(service.asked, 0);
    expect(service.radioCalls, isEmpty);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -9000),
    );
    await settle(tester);
    expect(service.asked, 1);
    expect(service.radioCalls, hasLength(1));
  });
}
