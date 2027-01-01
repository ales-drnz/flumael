// The artist's page: five tracks in a room that is there from the first
// frame, the page with all of them, and two sections that fail alone.
import 'dart:async';

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/views/library/pages/artist_page.dart';
import 'package:flumael/views/library/pages/artist_singles.dart';
import 'package:flumael/views/library/pages/artist_tracks_page.dart';
import 'package:flumael/views/library/widgets/selection_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/real_fonts.dart';
import 'library_harness.dart';

const _artist = MediaEntity(
  id: 'ar1',
  name: 'Neon Harbour',
  type: MediaItemType.artist,
);

MediaEntity _song(String id, {int plays = 0, int year = 2020, int? number}) =>
    MediaEntity(
      id: id,
      name: 'Song $id',
      type: MediaItemType.song,
      artist: 'Neon Harbour',
      album: 'Album $year',
      albumId: 'al$year',
      productionYear: year,
      indexNumber: number,
      durationTicks: 4 * 60 * 10000000,
      playCount: plays,
    );

class _Service extends FakeMusicService {
  _Service(this.tracks, {this.byYear = true});

  List<MediaEntity> tracks;
  final bool byYear;
  List<MediaEntity> more = const [];
  Completer<void>? tracksGate;
  bool tracksDown = false;
  bool albumsDown = false;
  final calls = <String>[];

  @override
  ServiceCapabilities get capabilities => byYear
      ? const ServiceCapabilities()
      : const ServiceCapabilities(sorts: {});

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async {
    calls.add('tracks');
    await tracksGate?.future;
    if (tracksDown) throw Exception('raw words');
    return tracks;
  }

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async {
    calls.add('albums ${sortBy?.name} ${descending ? 'down' : 'up'}');
    if (albumsDown) throw Exception('raw words');
    return [
      const MediaEntity(id: 'al2020', name: 'Glass', type: MediaItemType.album),
      ...more,
    ];
  }
}

Future<LibraryRig> _pump(
  WidgetTester tester,
  _Service service, {
  double width = 900,
  double scale = 1,
  List<Override> overrides = const [],
}) => pumpLibrary(
  tester,
  const ArtistPage(id: 'ar1', artist: _artist),
  service: service,
  size: Size(width, 1600),
  textScale: scale,
  overrides: [
    itemEntityProvider.overrideWith((ref, id) async => _artist),
    ...overrides,
  ],
);

List<String> _rows(WidgetTester tester) => [
  for (final r in tester.widgetList<TrackRow>(find.byType(TrackRow)))
    r.track.id,
];

const _failed = "Couldn't load the songs.";

void main() {
  testWidgets("an artist's songs are picked, and played plainly without", (
    tester,
  ) async {
    final songs = [_song('a', plays: 9), _song('b', plays: 5), _song('c')];
    final rig = await pumpLibrary(
      tester,
      ArtistTracksPage(artist: _artist, tracks: songs),
      service: _Service(songs),
    );
    await tester.tap(find.text('Song b'));
    expect(rig.plays.single.$2, 1);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.text('Song b'));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    expect(find.text('Add to queue'), findsOneWidget);
    // With something picked a press picks.
    await tester.tap(find.text('Song c'));
    await settle(tester);
    expect(rig.plays, hasLength(1));
    await tester.tap(
      find.descendant(
        of: find.byType(SelectionBar),
        matching: find.text('Play'),
      ),
    );
    expect(rig.plays.last.$1, ['b', 'c']);
  });

  setUpAll(loadRealFonts);

  final seven = [
    _song('g', number: 2),
    _song('a', year: 2024, number: 2),
    _song('c', plays: 3),
    _song('b', year: 2024, number: 1),
    _song('f', number: 1),
    _song('d', plays: 9),
    _song('e', year: 2010),
  ];

  test('the order is the same whatever the server sent', () {
    const order = ['d', 'c', 'b', 'a', 'f', 'g', 'e'];
    for (final sent in [
      seven,
      seven.reversed.toList(),
      [...seven]..shuffle(),
    ]) {
      expect(artistTracksOrder(sent).map((t) => t.id), order);
    }
  });

  for (final width in [390.0, 900.0]) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('nothing moves when the tracks arrive, at $width x$scale', (
        tester,
      ) async {
        final service = _Service(seven)..tracksGate = Completer<void>();
        await _pump(tester, service, width: width, scale: scale);
        expect(find.byType(TrackRow), findsNothing);
        List<double> tops() => [
          for (final f in [
            find.text('Songs'),
            find.text('Albums'),
            find.byType(CoverCard),
          ])
            tester.getTopLeft(f).dy,
        ];
        final before = tops();
        service.tracksGate!.complete();
        await settle(tester);
        expect(_rows(tester), ['d', 'c', 'b', 'a', 'f']);
        // "All 7" beside the title rounds its line up in larger text.
        for (final (i, top) in tops().indexed) {
          expect(top, closeTo(before[i], scale == 1 ? 0 : 1));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('two requests, and a row plays the whole list from there', (
    tester,
  ) async {
    final service = _Service(seven);
    final rig = await _pump(tester, service);
    expect(service.calls..sort(), ['albums year down', 'tracks']);
    expect(find.text('Newest first'), findsOneWidget);
    await tester.tap(find.text('Song b'));
    expect(rig.plays.single.$1, ['d', 'c', 'b', 'a', 'f', 'g', 'e']);
    expect(rig.plays.single.$2, 2);
  });

  testWidgets('all of them have a page, opened without a request', (
    tester,
  ) async {
    final service = _Service(seven);
    final rig = await _pump(tester, service);
    await tester.tap(find.text('All 7'));
    final page = rig.opened.single as ArtistTracksPage;
    service.calls.clear();
    final list = await pumpLibrary(tester, page, service: service);
    expect(find.text('Songs by Neon Harbour'), findsOneWidget);
    expect(_rows(tester), hasLength(7));
    expect(service.calls, isEmpty);
    await tester.tap(find.text('Play'));
    expect(list.plays.single.$1.first, 'd');
  });

  testWidgets('five or fewer: those, and nothing more to open', (tester) async {
    await _pump(tester, _Service(seven.take(5).toList()));
    expect(_rows(tester), hasLength(5));
    expect(find.textContaining('All '), findsNothing);
    await _pump(tester, _Service(seven.take(2).toList()));
    expect(_rows(tester), hasLength(2));
    await _pump(tester, _Service(const []));
    expect(find.text('Songs'), findsNothing);
    expect(find.text('Albums'), findsOneWidget);
  });

  testWidgets('a phone says the album under the name, never the artist', (
    tester,
  ) async {
    await _pump(tester, _Service([_song('a')]), width: 390);
    final row = find.byType(TrackRow);
    Finder inRow(String s) => find.descendant(of: row, matching: find.text(s));
    expect(inRow('Album 2020'), findsOneWidget);
    expect(inRow('Neon Harbour'), findsNothing);
  });

  testWidgets('tracks that fail leave the albums where they are', (
    tester,
  ) async {
    final service = _Service(seven)..tracksDown = true;
    final gate = service.tracksGate = Completer<void>();
    await _pump(tester, service);
    final album = tester.getRect(find.byType(CoverCard));
    gate.complete();
    await settle(tester);
    expect(find.text(_failed), findsOneWidget);
    expect(tester.getRect(find.byType(CoverCard)), album);
    service
      ..tracksDown = false
      ..calls.clear();
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(service.calls, ['tracks']);
    expect(_rows(tester), hasLength(5));
    expect(tester.getRect(find.byType(CoverCard)), album);
  });

  testWidgets('without its songs and without its albums the page says it once, '
      'and asks for both again', (tester) async {
    final service = _Service(seven)
      ..tracksDown = true
      ..albumsDown = true;
    await _pump(tester, service);
    expect(find.text("Couldn't load the artist"), findsOneWidget);
    expect(find.text(_failed), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    service
      ..tracksDown = false
      ..albumsDown = false
      ..calls.clear();
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(service.calls, unorderedEquals(['tracks', 'albums year down']));
    expect(_rows(tester), hasLength(5));
    expect(find.byType(CoverCard), findsOneWidget);
  });

  testWidgets('albums that fail leave the tracks', (tester) async {
    final service = _Service(seven)..albumsDown = true;
    await _pump(tester, service);
    expect(_rows(tester), hasLength(5));
    service
      ..albumsDown = false
      ..calls.clear();
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(service.calls, ['albums year down']);
    expect(find.byType(CoverCard), findsOneWidget);
  });

  MediaEntity release(String id, int count, {int? minutes}) => MediaEntity(
    id: id,
    name: 'Release $id',
    type: MediaItemType.album,
    artistId: 'ar1',
    childCount: count,
    durationTicks: minutes == null ? null : minutes * 60 * 10000000,
  );

  test('a single or an EP is six songs at most in under half an hour', () {
    MediaEntity on(String album, int n) => _song(
      '$album$n',
    ).copyWith(albumId: album, durationTicks: 4 * 60 * 10000000);
    for (final (count, minutes, short) in [
      (1, 3, true),
      (6, 29, true),
      (6, 30, false),
      (7, 20, false),
      (2, 40, false),
    ]) {
      expect(
        isShortRelease(release('x', count, minutes: minutes), null),
        short,
        reason: '$count songs, $minutes minutes',
      );
    }
    // A length the album does not say comes from the songs.
    final five = release('x', 5);
    expect(isShortRelease(five, null), isNull);
    expect(
      isShortRelease(five, [for (var i = 0; i < 5; i++) on('x', i)]),
      true,
    );
    // In doubt it is an album.
    expect(isShortRelease(five, [on('x', 0)]), false);
    expect(isShortRelease(five.copyWith(childCount: null), null), false);
  });

  testWidgets('singles and EPs have a row under the albums, and a page when '
      'they are many', (tester) async {
    final service = _Service(seven)
      ..more = [
        for (var i = 0; i < 11; i++) release('s$i', 2, minutes: 8),
        release('long', 12, minutes: 50),
      ];
    final rig = await _pump(tester, service);
    final albums = tester.getTopLeft(find.text('Albums')).dy;
    final singles = tester.getTopLeft(find.text('Singles and EPs')).dy;
    expect(albums, lessThan(singles));
    for (final (name, above) in [('Glass', true), ('Release long', true)]) {
      expect(tester.getTopLeft(find.text(name)).dy < singles, above);
    }
    expect(tester.getTopLeft(find.text('Release s0')).dy, greaterThan(singles));
    await tester.tap(find.text('All'));
    final page = rig.opened.single as ArtistSinglesPage;
    expect(page.items, hasLength(11));
    await pumpLibrary(tester, page, service: service);
    expect(find.text('Singles and EPs by Neon Harbour'), findsOneWidget);
    expect(find.byType(CoverCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no cover goes from one group to the other in sight', (
    tester,
  ) async {
    final service = _Service(seven)
      ..more = [release('ep', 5)]
      ..tracksGate = Completer<void>();
    await _pump(tester, service);
    expect(find.byType(CoverCard), findsNothing);
    service.tracksGate!.complete();
    await settle(tester);
    expect(find.text('Glass'), findsOneWidget);
    expect(find.text('Release ep'), findsOneWidget);
  });

  testWidgets('a library without years orders by name, and says nothing', (
    tester,
  ) async {
    final service = _Service(seven, byYear: false);
    await _pump(tester, service);
    expect(service.calls, contains('albums name up'));
    expect(find.text('Newest first'), findsNothing);
  });

  testWidgets('of some of the albums: those first, the others apart', (
    tester,
  ) async {
    final service = _Service([_song('1'), _song('2', year: 1999)])
      ..more = const [
        MediaEntity(
          id: 'al1999',
          name: 'Slate',
          type: MediaItemType.album,
          artistId: 'ar1',
        ),
      ];
    await _pump(
      tester,
      service,
      overrides: [
        collectingProvider.overrideWithValue(true),
        collectionProvider.overrideWith(_Glass.new),
      ],
    );
    expect(find.text('Other albums'), findsOneWidget);
    expect(find.text('Song 1'), findsOneWidget);
    expect(find.text('Song 2'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Glass')).dy,
      lessThan(tester.getTopLeft(find.text('Slate')).dy),
    );
  });
}

/// A Library with one album in it.
class _Glass extends CollectionController {
  @override
  Collection build() => Collection(
    on: true,
    pieces: const [
      MediaEntity(id: 'al2020', name: 'Glass', type: MediaItemType.album),
    ],
  );
}
