// The one detail page: album, playlist, artist and genre with the app's own
// font at every width and text size, the figures it gives only once they
// are final, and the genre page's parts and requests.
import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_button.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/head_bar.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/home/for_you/mix_covers.dart';
import 'package:flumael/views/home/mix_page.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/artist_page.dart';
import 'package:flumael/views/library/pages/downloaded_album_page.dart';
import 'package:flumael/views/library/pages/genre_page.dart';
import 'package:flumael/views/library/pages/playlist_page.dart';
import 'package:flumael/views/library/providers/downloads_providers.dart';
import 'package:flumael/views/library/providers/playlist_entity.dart';
import 'package:flumael/views/library/widgets/reorderable_track_list.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';
import '../helpers/real_fonts.dart';
import '../helpers/recording_player.dart';
import 'library_harness.dart';

/// Four minutes, in ticks (100 ns).
const int _fourMinutes = 4 * 60 * 10000000;

MediaEntity _song(String id, {int plays = 0, String artist = 'Neon Harbour'}) =>
    MediaEntity(
      id: id,
      name: 'Song $id',
      type: MediaItemType.song,
      artist: artist,
      albumId: 'al1',
      durationTicks: _fourMinutes,
      playCount: plays,
    );

const _album = MediaEntity(
  id: 'al1',
  name: 'Luce di marea',
  type: MediaItemType.album,
  artist: 'Neon Harbour',
  artistId: 'ar1',
  productionYear: 2024,
  genres: ['Elettronica'],
);

const _playlist = MediaEntity(
  id: 'pl1',
  name: 'Sera lenta',
  type: MediaItemType.playlist,
);

const _artist = MediaEntity(
  id: 'ar1',
  name: 'Neon Harbour',
  type: MediaItemType.artist,
  genres: ['Elettronica', 'Indie'],
);

const _genre = MediaEntity(id: 'g1', name: 'Jazz', type: MediaItemType.genre);

MediaEntity _albumOf(String id, String artistId, String artist) => MediaEntity(
  id: id,
  name: 'Album $id',
  type: MediaItemType.album,
  artist: artist,
  artistId: artistId,
);

/// Answers what the detail pages ask and logs every call; anything else
/// throws, so a request a page should not make fails the test.
class _Service extends FakeMusicService {
  List<MediaEntity> genreTracks = const [];
  List<MediaEntity> genreAlbums = const [];
  final calls = <String>[];

  /// The tracks of an artist or a genre cannot be read.
  bool tracksDown = false;
  bool reorders = false;
  ServiceCapabilities? can;

  @override
  ServiceCapabilities get capabilities =>
      can ?? ServiceCapabilities(playlistReorder: reorders);

  /// While set, the albums wait for it.
  Completer<void>? gate;

  @override
  Future<List<MediaEntity>> getGenreTracks(
    String genreId, {
    int startIndex = 0,
    int limit = 100,
    SortField? sortBy,
    bool descending = false,
  }) async {
    calls.add('getGenreTracks');
    if (tracksDown) throw Exception('raw words');
    return genreTracks;
  }

  @override
  Future<List<MediaEntity>> getGenreAlbums(
    String genreId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async {
    calls.add('getGenreAlbums');
    return startIndex == 0 ? genreAlbums : const [];
  }

  @override
  Future<List<MediaEntity>> getArtistAlbums(
    String artistId, {
    int startIndex = 0,
    int limit = 50,
    SortField? sortBy,
    bool descending = false,
  }) async {
    await gate?.future;
    return [_albumOf('al1', 'ar1', 'Neon Harbour')];
  }

  @override
  Future<List<MediaEntity>> getArtistTracks(String artistId) async {
    if (tracksDown) throw Exception('raw words');
    return [_song('t1'), _song('t2')];
  }
}

/// A player that writes down what was put in the queue.
class _QueuePlayer extends RecordingPlayer {
  _QueuePlayer._(this.plays) : super(plays);
  factory _QueuePlayer() => _QueuePlayer._([]);

  final List<(List<String>, int?)> plays;
  final queued = <String>[];
  final transport = <String>[];

  @override
  void play() => transport.add('play');

  @override
  void pause() => transport.add('pause');

  /// What each queue was said to come from.
  final sources = <QueueSource?>[];

  @override
  Future<void> playAlbum(
    List<MediaEntity> tracks, {
    int? initialIndex,
    bool own = false,
    QueueSource? from,
    int? ask,
  }) {
    sources.add(from);
    return super.playAlbum(tracks, initialIndex: initialIndex, own: own);
  }

  @override
  Future<void> playAllNext(
    List<MediaEntity> tracks, {
    bool own = false,
    String? after,
  }) async => queued.add('next ${tracks.map((t) => t.id).join(' ')}');

  @override
  Future<void> addAllToQueue(
    List<MediaEntity> tracks, {
    bool own = false,
  }) async => queued.add('last ${tracks.map((t) => t.id).join(' ')}');
}

/// A queue that came from [source].
class _From extends QueueSourceNotifier {
  _From(this.source);

  final QueueSource source;

  @override
  QueueSource? build() => source;
}

Future<LibraryRig> _pump(
  WidgetTester tester,
  MediaEntity entity, {
  _Service? service,
  RecordingPlayer? player,
  QueueSource? from,
  Future<List<MediaEntity>> Function()? tracks,
  double width = 900,
  double scale = 1,
  double height = 1400,
  bool pane = false,
}) {
  Widget placed(Widget page) => pane
      ? PageBar(bare: true, builder: (_) => const SizedBox(), child: page)
      : page;
  final list =
      tracks ??
      () async => [_song('t1'), _song('t2'), _song('t3', artist: 'Marta Vela')];
  return pumpLibrary(
    tester,
    placed(switch (entity.type) {
      MediaItemType.album => AlbumPage(id: entity.id, album: entity),
      MediaItemType.playlist => PlaylistPage(id: entity.id, playlist: entity),
      MediaItemType.artist => ArtistPage(id: entity.id, artist: entity),
      _ => GenrePage(id: entity.id, genre: entity),
    }),
    service: service ?? _Service(),
    player: player,
    own: from == null ? null : ('s1', memoryDatabase()),
    size: Size(width, height),
    textScale: scale,
    overrides: [
      if (service?.can != null)
        ownMusicServiceProvider.overrideWithValue(service!),
      if (from != null) queueSourceProvider.overrideWith(() => _From(from)),
      itemEntityProvider.overrideWith((ref, id) async => entity),
      playlistEntityProvider.overrideWith((ref, id) async => entity),
      albumTracksProvider.overrideWith((ref, id) => list()),
      playlistTracksProvider.overrideWith((ref, id) => list()),
    ],
  );
}

String _meta(WidgetTester tester) =>
    tester.widget<DetailPage>(find.byType(DetailPage)).meta!;

void main() {
  setUpAll(loadRealFonts);

  group('Play is in sight in a low window', () {
    for (final (width, height, scale) in [
      (1100.0, 480.0, 1.0),
      (500.0, 480.0, 1.0),
      (360.0, 420.0, 1.0),
      (500.0, 290.0, 1.0),
      (360.0, 480.0, 1.3),
    ]) {
      testWidgets('$width by $height, text at $scale', (tester) async {
        await _pump(tester, _album, width: width, height: height, scale: scale);
        expect(tester.takeException(), isNull);
        final cover = tester.getRect(find.byType(DetailCover).first);
        final play = tester.getRect(find.byType(DetailPlayButton));
        expect(play.bottom, lessThanOrEqualTo(height));
        expect(cover.width, cover.height);
        expect(cover.width, greaterThanOrEqualTo(103));
        // Too low for one over the other, side by side.
        if (height < 300) expect(play.left, greaterThan(cover.right));
      });
    }

    testWidgets('and with room the cover leaves it to the songs', (
      tester,
    ) async {
      for (final (width, side) in [(390.0, 200.0), (500.0, 200.0)]) {
        await _pump(tester, _album, width: width, height: 700);
        expect(tester.getSize(find.byType(DetailCover).first).width, side);
      }
      // Smaller where a song would not be in sight.
      await _pump(tester, _album, width: 390, height: 420);
      expect(
        tester.getSize(find.byType(DetailCover).first).width,
        lessThan(200),
      );
      expect(tester.getRect(find.text('Song t1')).bottom, lessThan(420));
    });
  });

  testWidgets('scrolled, the arrow is a bar with the name and Play', (
    tester,
  ) async {
    final player = _QueuePlayer();
    await _pump(
      tester,
      _album,
      width: 390,
      height: 800,
      player: player,
      from: QueueSource.of(_album)!.on('s1'),
      tracks: () async => [for (var i = 0; i < 40; i++) _song('t$i')],
    );
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(find.byType(DetailPlayButton), findsOneWidget);
    // Play is still under the clock.
    final play = tester.getRect(find.byType(DetailPlayButton));
    position.jumpTo(play.top);
    await settle(tester);
    expect(find.byType(HeadBar).hitTestable(), findsNothing);
    position.jumpTo(play.bottom + 10);
    await settle(tester);
    final bar = find.byType(HeadBar);
    Finder inBar(Finder of) => find.descendant(of: bar, matching: of);
    expect(inBar(find.text('Luce di marea')), findsOneWidget);
    expect(inBar(find.byIcon(AppIcons.play_arrow)), findsOneWidget);
    // The queue is this album's: it goes on, as the header's does.
    await tester.tap(inBar(find.byType(DetailPlayButton)));
    expect(player.transport, ['play']);
    await tester.tap(inBar(find.text('Luce di marea')));
    await settle(tester);
    expect(position.pixels, 0);
    expect(find.byType(DetailPlayButton), findsOneWidget);
  });

  group('on a wide pane the header stands beside the sheet', () {
    for (final entity in [_album, _playlist, _artist, _genre]) {
      testWidgets(entity.type.name, (tester) async {
        for (final (width, scale) in [(1040.0, 1.0), (1500.0, 1.5)]) {
          await _pump(
            tester,
            entity,
            width: width,
            height: 900,
            scale: scale,
            pane: true,
          );
          expect(tester.takeException(), isNull, reason: '$width, $scale');
          final sheet = tester.getRect(find.byType(PageScroll));
          expect((sheet.left, sheet.top), (380, 0));
          expect((sheet.right, sheet.bottom), (width, 900));
          final cover = tester.getRect(find.byType(DetailCover).first);
          final title = tester.getRect(find.byType(DetailTitle));
          final play = tester.getRect(find.byType(DetailPlayButton));
          // As far from the pane's side as from its top.
          expect(cover.left, cover.top);
          expect(title.top, greaterThan(cover.bottom));
          expect(play.top, greaterThan(title.bottom));
          for (final r in [cover, title, play]) {
            expect(r.right, lessThan(sheet.left));
          }
        }
      });
    }

    testWidgets('and stays while the songs scroll', (tester) async {
      await _pump(
        tester,
        _album,
        width: 1200,
        height: 700,
        pane: true,
        tracks: () async => [for (var i = 0; i < 40; i++) _song('t$i')],
      );
      final play = tester.getRect(find.byType(DetailPlayButton));
      final first = tester.getRect(find.text('Song t6'));
      await tester.drag(find.byType(PageScroll), const Offset(0, -150));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(find.byType(DetailPlayButton)), play);
      expect(tester.getRect(find.text('Song t6')).top, lessThan(first.top));
    });

    testWidgets('songs without a number keep their order', (tester) async {
      await _pump(
        tester,
        _album,
        tracks: () async => [for (var i = 0; i < 40; i++) _song('t$i')],
      );
      for (var i = 1; i < 10; i++) {
        expect(
          tester.getTopLeft(find.text('Song t$i')).dy,
          greaterThan(tester.getTopLeft(find.text('Song t${i - 1}')).dy),
        );
      }
    });

    testWidgets('but over it where there is little width or height', (
      tester,
    ) async {
      for (final (width, height) in [(1039.0, 900.0), (1300.0, 540.0)]) {
        await _pump(tester, _album, width: width, height: height, pane: true);
        expect(tester.takeException(), isNull);
        expect(tester.getRect(find.byType(PageScroll)).left, 0);
      }
    });
  });

  group('fits', () {
    for (final entity in [_album, _playlist, _artist, _genre]) {
      testWidgets('a page of ${entity.type.name}, phone and desktop, larger '
          'text too', (tester) async {
        for (final width in [390.0, 1280.0]) {
          for (final scale in [1.0, 1.3]) {
            await _pump(tester, entity, width: width, scale: scale);
            expect(tester.takeException(), isNull, reason: '$width, $scale');
            expect(find.text(entity.name), findsWidgets);
            // The name and what can be done stand beside the picture (wide)
            // or under it, in the middle of the page (phone).
            final title = tester.getRect(find.byType(DetailTitle));
            final cover = tester.getRect(find.byType(DetailCover).first);
            final play = tester.getRect(find.byType(DetailPlayButton));
            if (width > 760) {
              expect(title.left, greaterThan(cover.right));
              expect(play.left, title.left);
            } else {
              expect(cover.center.dx, closeTo(width / 2, 0.01));
              expect(title.top, greaterThan(cover.bottom));
              expect(title.center.dx, closeTo(width / 2, 0.01));
              expect(play.top, greaterThan(title.bottom));
              // One axis: what the block holds stands on the page's line.
              expect(play.left, FlumaelTokens.gutterNarrow);
            }
          }
        }
      });
    }

    for (final width in [360.0, 390.0]) {
      testWidgets('every action of a playlist in reach at $width', (
        tester,
      ) async {
        for (final scale in [1.0, 1.3]) {
          await _pump(tester, _playlist, width: width, scale: scale);
          expect(tester.takeException(), isNull);
          final page = tester.widget<DetailPage>(find.byType(DetailPage));
          final actions = [...page.actions, page.menu!];
          // Its download and "Add songs" are in the ⋯.
          expect(actions, hasLength(4));
          final rects = [
            for (final a in actions) tester.getRect(find.byWidget(a)),
          ];
          // One line: Play, long, and circles.
          for (final r in rects.skip(1)) {
            expect(r.center.dy, closeTo(rects.first.center.dy, 1));
            expect(r.width, r.height);
          }
          expect(
            rects.first.width,
            greaterThanOrEqualTo(FlumaelTokens.controlXL * 1.5),
          );
          for (final (i, r) in rects.indexed) {
            for (final other in rects.skip(i + 1)) {
              expect(r.deflate(0.01).overlaps(other), isFalse);
            }
            // Whole on screen, and it takes a tap at its middle.
            expect(r.left, greaterThanOrEqualTo(0));
            expect(r.right, lessThanOrEqualTo(width));
            expect(find.byWidget(actions[i]).hitTestable(), findsOneWidget);
          }
        }
      });
    }

    testWidgets('an album at 460: Play, its buttons and the ⋯ on one line', (
      tester,
    ) async {
      await _pump(tester, _album, width: 460);
      final page = tester.widget<DetailPage>(find.byType(DetailPage));
      final rects = [
        for (final a in [...page.actions, page.menu!])
          tester.getRect(find.byWidget(a)),
      ];
      for (final r in rects) {
        expect(r.center.dy, closeTo(rects.first.center.dy, 1));
      }
      for (final r in rects.skip(1)) {
        expect(r.width, r.height);
      }
      expect(rects.last.right, 460 - FlumaelTokens.gutterNarrow);
    });

    testWidgets('the actions keep to one line on a desktop page', (
      tester,
    ) async {
      // A 1440 and a 1280 window between the sidebar and the player, and the
      // least a wide page is.
      for (final width in [828.0, 664.0, 620.0]) {
        for (final scale in [1.0, 1.5]) {
          for (final entity in [_album, _playlist, _artist, _genre]) {
            await _pump(tester, entity, width: width, scale: scale);
            final reason = '${entity.type.name} at $width, $scale';
            expect(tester.takeException(), isNull, reason: reason);
            final page = tester.widget<DetailPage>(find.byType(DetailPage));
            final rects = [
              for (final a in [...page.actions, page.menu!])
                tester.getRect(find.byWidget(a)),
            ];
            for (final r in rects) {
              expect(
                r.center.dy,
                closeTo(rects.first.center.dy, 1),
                reason: reason,
              );
            }
            expect(rects.last.right, lessThanOrEqualTo(width - 24));
            // A circle, or long: never an oval.
            final play = rects.first;
            expect(
              (play.width - play.height).abs() < 0.01 ||
                  play.width >= 1.5 * play.height,
              isTrue,
              reason: '$reason: $play',
            );
          }
        }
      }
    });

    testWidgets('nor beside the sheet, in large text', (tester) async {
      for (final entity in [_album, _playlist, _artist, _genre]) {
        for (final width in [1040.0, 1200.0, 1440.0]) {
          for (final scale in [1.5, 2.0]) {
            await _pump(
              tester,
              entity,
              width: width,
              scale: scale,
              height: 900,
              pane: true,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '${entity.type.name} at $width, $scale',
            );
          }
        }
      }
    });

    testWidgets('nothing overflows at twice the text', (tester) async {
      for (final entity in [_album, _playlist, _artist, _genre]) {
        for (final width in [
          360.0,
          390.0,
          600.0,
          620.0,
          700.0,
          828.0,
          1000.0,
        ]) {
          for (final scale in [1.5, 2.0]) {
            await _pump(tester, entity, width: width, scale: scale);
            final reason = '${entity.type.name} at $width, $scale';
            expect(tester.takeException(), isNull, reason: reason);
            final page = tester.widget<DetailPage>(find.byType(DetailPage));
            for (final a in [...page.actions, page.menu!]) {
              expect(
                tester.getRect(find.byWidget(a)).right,
                lessThanOrEqualTo(width - FlumaelTokens.gutterNarrow),
                reason: reason,
              );
            }
          }
        }
      }
    });

    testWidgets('the ⋯ has what is not a button beside it', (tester) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      Future<List<String>> menu() async {
        await tester.tap(find.byIcon(AppIcons.more_horiz).first);
        await settle(tester);
        return [
          for (final i in tester.widgetList<AppMenuItem>(
            find.byType(AppMenuItem),
          ))
            i.label,
        ];
      }

      final service = _Service()..can = const ServiceCapabilities(radio: true);
      // An album on a computer: Play, the heart, Shuffle and the download are
      // in sight.
      await _pump(tester, _album, service: service);
      expect(await menu(), [
        l10n.menuPlayNext,
        l10n.menuPlayLast,
        l10n.menuStartRadio,
        l10n.menuAddToPlaylist,
        l10n.commonGoToArtist,
      ]);
      // On a phone the download is not.
      await _pump(tester, _album, service: service, width: 390);
      expect(await menu(), [
        l10n.menuPlayNext,
        l10n.menuPlayLast,
        l10n.menuStartRadio,
        l10n.menuAddToPlaylist,
        l10n.commonDownload,
        l10n.commonGoToArtist,
      ]);
      // A genre has no heart beside it.
      await _pump(tester, _genre, service: service, width: 390);
      expect(await menu(), [
        l10n.menuPlayNext,
        l10n.menuPlayLast,
        l10n.menuStartRadio,
        l10n.playerAddToFavorites,
      ]);
    });

    testWidgets('Play pauses and goes on with what came from its page', (
      tester,
    ) async {
      for (final width in [390.0, 900.0]) {
        final player = _QueuePlayer();
        Future<void> plays(bool on) async {
          player.state = AsyncData(PlaybackSnapshot(playWhenReady: on));
          await tester.pump();
        }

        await _pump(
          tester,
          _album,
          width: width,
          player: player,
          from: QueueSource.of(_album)!.on('s1'),
        );
        await plays(true);
        final button = find.byType(DetailPlayButton);
        final size = tester.getSize(
          find.descendant(of: button, matching: find.byType(FlumaelButton)),
        );
        await tester.tap(find.text('Pause'));
        expect(player.transport, ['pause']);
        await plays(false);
        // The other word takes the same room.
        expect(
          tester.getSize(
            find.descendant(of: button, matching: find.byType(FlumaelButton)),
          ),
          size,
        );
        await tester.tap(find.text('Play'));
        expect(player.transport, ['pause', 'play']);
        expect(player.plays, isEmpty);
      }
    });

    testWidgets('and starts what only looks like it', (tester) async {
      const other = MediaEntity(
        id: 'al1',
        name: 'Luce di marea',
        type: MediaItemType.playlist,
      );
      for (final source in [
        QueueSource.of(other)!.on('s1'),
        QueueSource.of(_album)!.on('s2'),
        const QueueSource.mix(id: 'al1', name: 'Luce di marea', serverId: 's1'),
      ]) {
        final player = _QueuePlayer();
        await _pump(tester, _album, player: player, from: source);
        player.state = const AsyncData(PlaybackSnapshot(playWhenReady: true));
        await tester.pump();
        await tester.tap(find.text('Play'));
        expect(player.plays, hasLength(1));
        expect(player.transport, isEmpty);
      }
    });

    double titleSize(WidgetTester tester, String name) => tester
        .widget<Text>(
          find.descendant(
            of: find.byType(DetailTitle),
            matching: find.text(name),
          ),
        )
        .style!
        .fontSize!;

    /// The names whose title breaks inside a word.
    Future<List<String>> broken(
      WidgetTester tester,
      double width,
      double scale,
    ) async {
      final out = <String>[];
      for (final name in const [
        'Sale',
        'Hummingbird Collective',
        'Il lungo inverno che non finisce mai (Deluxe Edition)',
        'Straordinariamente malinconico',
        'Internationalization',
      ]) {
        await _pump(
          tester,
          _album.copyWith(name: name),
          width: width,
          scale: scale,
        );
        final p = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byType(DetailTitle),
            matching: find.byType(RichText),
          ),
        );
        double line(int i) =>
            p.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dy;
        for (var i = 1; i < name.length; i++) {
          if (line(i) != line(i - 1) && name[i - 1] != ' ' && name[i] != ' ') {
            out.add('${name.substring(0, i)}|${name.substring(i)}');
          }
        }
      }
      return out;
    }

    testWidgets('a long name steps down instead of breaking a word', (
      tester,
    ) async {
      expect(await broken(tester, 1280, 1), isEmpty);
      expect(await broken(tester, 1280, 1.3), isEmpty);
      const long = 'Il lungo inverno che non finisce mai (Deluxe Edition)';
      await _pump(tester, _album.copyWith(name: 'Sale'), width: 390);
      final short = titleSize(tester, 'Sale');
      await _pump(tester, _album.copyWith(name: long), width: 390);
      expect(titleSize(tester, long), lessThan(short));
    });

    testWidgets('nor does a phone break one', (tester) async {
      for (final width in [360.0, 390.0]) {
        for (final scale in [1.0, 1.3]) {
          expect(await broken(tester, width, scale), isEmpty);
        }
      }
    });
  });

  group('the figures', () {
    testWidgets('an album: year, tracks and length, blank until they are in', (
      tester,
    ) async {
      final tracks = Completer<List<MediaEntity>>();
      await _pump(tester, _album, tracks: () => tracks.future);
      // The year is known already; the rest is not guessed at.
      expect(_meta(tester), '2024');
      final before = tester.getRect(find.byType(DetailPlayButton));
      tracks.complete([_song('t1'), _song('t2'), _song('t3')]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_meta(tester), '2024, 3 songs, 12 min');
      expect(tester.getRect(find.byType(DetailPlayButton)), before);
    });

    testWidgets('a playlist: its artists, the most frequent first', (
      tester,
    ) async {
      await _pump(tester, _playlist);
      expect(_meta(tester), '3 songs, 12 min');
      expect(find.text('Neon Harbour, Marta Vela'), findsOneWidget);
    });

    testWidgets('an artist: no album count until the last page is in', (
      tester,
    ) async {
      final service = _Service()..gate = Completer<void>();
      await _pump(tester, _artist, service: service);
      expect(_meta(tester), '2 songs');
      service.gate!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_meta(tester), '1 album, 2 songs');
    });

    test('parts it does not know are left out', () async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(detailMetaLine(l10n), isEmpty);
      expect(detailMetaLine(l10n, albums: 2, tracks: 0), '2 albums');
      expect(
        detailMetaLine(l10n, tracks: 23, duration: const Duration(minutes: 92)),
        '23 songs, 1 h 32 min',
      );
      // Play takes at most so many: that is not the genre's count.
      expect(genreTrackCount(null), isNull);
      expect(genreTrackCount(List.filled(500, _song('x'))), isNull);
      expect(genreTrackCount([_song('x')]), 1);
    });
  });

  testWidgets('Play after a reorder plays the new order', (tester) async {
    final service = _Service()..reorders = true;
    final rig = await _pump(tester, _playlist, service: service);
    final list = tester.widget<ReorderableTrackList>(
      find.byType(ReorderableTrackList),
    );
    list.onMoved!([list.tracks[1], list.tracks[0], list.tracks[2]]);
    await settle(tester);
    await tester.tap(find.byType(DetailPlayButton));
    expect(rig.plays.single.$1, ['t2', 't1', 't3']);
  });

  testWidgets('tracks that could not be read: said, and read again', (
    tester,
  ) async {
    for (final entity in [_artist, _genre]) {
      final service = _Service()
        ..tracksDown = true
        ..genreTracks = [_song('t1')];
      final rig = await _pump(tester, entity, service: service);
      const failed = "Couldn't load the songs.";
      expect(find.text(failed), findsOneWidget);
      await tester.tap(find.byType(DetailPlayButton), warnIfMissed: false);
      expect(rig.plays, isEmpty);

      // Pulling the page down asks for them again too.
      Future<void> pull() async {
        await tester.fling(
          find.byType(CustomScrollView),
          const Offset(0, 400),
          1000,
        );
        await settle(tester);
        await settle(tester);
      }

      await pull();
      expect(find.text(failed), findsOneWidget);
      service.tracksDown = false;
      if (entity == _artist) {
        await pull();
      } else {
        await tester.tap(find.text('Try again'));
        await settle(tester);
      }
      expect(find.text(failed), findsNothing);
      await tester.tap(find.byType(DetailPlayButton));
      expect(rig.plays.single.$1.first, 't1');

      // Once in hand, a failure does not take them away.
      service.tracksDown = true;
      await pull();
      expect(find.text(failed), findsNothing);
      await tester.tap(find.byType(DetailPlayButton));
      expect(rig.plays, hasLength(2));
    }
  });

  testWidgets('a dragged row has a ground of its own', (tester) async {
    await _pump(tester, _playlist, service: _Service()..reorders = true);
    Finder raised() => find.byWidgetPredicate(
      (w) => w is FillLevel && w.surface == FillSurface.sheet,
    );
    expect(raised(), findsNothing);
    final drag = await tester.startGesture(
      tester.getCenter(find.text('Song t1')),
    );
    await tester.pump(const Duration(seconds: 1));
    await drag.moveBy(const Offset(0, 30));
    await tester.pump(const Duration(milliseconds: 100));
    expect(raised(), findsOneWidget);
    await drag.up();
    await settle(tester);
    expect(raised(), findsNothing);
  });

  group('a downloaded album', () {
    final snapshot = AlbumSnapshot(
      album: _album,
      tracks: [_song('t1'), _song('t2'), _song('t3')],
    );
    Future<LibraryRig> pump(WidgetTester tester, Set<String> here) =>
        pumpLibrary(
          tester,
          const DownloadedAlbumPage(albumId: 'al1'),
          downloads: FakeDownloads(here: here),
          overrides: [
            downloadedAlbumProvider.overrideWith((ref, id) async => snapshot),
          ],
        );

    testWidgets('counts what is here, without a tick on each', (tester) async {
      await pump(tester, {'t1', 't2'});
      expect(_meta(tester), '2024, 2 of 3 songs, 8 min');
      expect(
        find.descendant(
          of: find.byType(TrackRow),
          matching: find.byIcon(AppIcons.download_done),
        ),
        findsNothing,
      );
      await pump(tester, {'t1', 't2', 't3'});
      expect(_meta(tester), '2024, 3 songs, 12 min');
    });

    testWidgets('leads to its artist', (tester) async {
      final rig = await pump(tester, {'t1'});
      await tester.tap(find.text('Neon Harbour').first);
      expect((rig.opened.single as ArtistPage).id, 'ar1');
    });
  });

  testWidgets('a mix: its three covers, and the whole of it into the queue', (
    tester,
  ) async {
    final mix = ForYouMixResult(
      id: 'm1',
      kind: MixKind.values.first,
      title: 'Daily Mix 1',
      artists: const ['Neon Harbour', 'Marta Vela'],
      tracks: [_song('t1'), _song('t2')],
      coverAlbumIds: const ['a', 'b', 'c'],
    );
    for (final (width, item, sent) in const [
      (1280.0, 'Play next', 'next t1 t2'),
      (390.0, 'Add to queue', 'last t1 t2'),
    ]) {
      final player = _QueuePlayer();
      await pumpLibrary(
        tester,
        const MixPage(mixId: 'm1'),
        player: player,
        size: Size(width, 900),
        overrides: [
          forYouMixByIdProvider.overrideWith((ref, id) => mix),
          ownMusicServiceProvider.overrideWithValue(
            _Service()..can = const ServiceCapabilities(),
          ),
        ],
      );
      final covers = tester.getSize(find.byType(MixCovers));
      // Wide it grows to the words beside it.
      expect(covers.width, covers.height);
      expect(covers.width, greaterThanOrEqualTo(width > 760 ? 256 : 200));
      // On a phone the line is Play's, with its word.
      expect(
        tester.widget<DetailPage>(find.byType(DetailPage)).actions,
        hasLength(width > 760 ? 3 : 2),
      );
      expect(find.widgetWithText(FlumaelButton, 'Play'), findsOneWidget);
      await tester.tap(find.byTooltip('More options for Daily Mix 1'));
      await settle(tester);
      expect(find.widgetWithText(AppMenuItem, 'Play'), findsNothing);
      expect(find.widgetWithText(AppMenuItem, 'Shuffle'), findsNothing);
      expect(
        find.widgetWithText(AppMenuItem, 'Save as playlist'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(AppMenuItem, 'Download'),
        width > 760 ? findsNothing : findsOneWidget,
      );
      await tester.tap(find.text(item));
      await settle(tester);
      expect(player.queued, [sent]);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a genre has no heart and no download', (tester) async {
    await _pump(tester, _genre);
    expect(find.byType(DetailFavouriteButton), findsNothing);
    expect(find.byType(DetailDownloadButton), findsNothing);
    expect(find.byType(EntityMenuButton), findsOneWidget);
  });

  group('the genre page', () {
    final albums = [
      _albumOf('a1', 'ar1', 'Neon Harbour'),
      _albumOf('a2', 'ar2', 'Marta Vela'),
      _albumOf('a3', 'ar1', 'Neon Harbour'),
      _albumOf('a4', 'ar3', 'Unknown Artist'),
    ];

    testWidgets('popular tracks and artists from what it fetched anyway', (
      tester,
    ) async {
      final service = _Service()
        ..genreTracks = [
          _song('t1', plays: 3),
          _song('t2', plays: 9),
          _song('t3'),
        ]
        ..genreAlbums = albums;
      final player = _QueuePlayer();
      await _pump(tester, _genre, service: service, player: player);
      expect(service.calls.where((c) => c == 'getGenreTracks'), hasLength(1));
      expect(service.calls.toSet(), {'getGenreTracks', 'getGenreAlbums'});

      for (final title in ['Popular songs', 'Artists', 'Albums']) {
        expect(find.text(title), findsOneWidget);
      }
      // Ranked by plays; an unplayed track is not popular.
      expect(find.text('Song t3'), findsNothing);
      await tester.tap(find.text('Song t1'));
      expect(player.plays.single.$1, ['t2', 't1']);
      expect(player.plays.single.$2, 1);
      // The queue goes back to the genre, as with its Play.
      expect(player.sources.single?.id, _genre.id);
      expect(player.sources.single?.type, MediaItemType.genre);
      // Most albums first, no unknown artist.
      expect(
        tester
            .widgetList<CoverCard>(
              find.descendant(
                of: find.byType(CoverRail),
                matching: find.byType(CoverCard),
              ),
            )
            .map((c) => c.entity.id),
        ['ar1', 'ar2'],
      );
      expect(_meta(tester), '4 albums, 3 songs');
    });

    testWidgets('nothing played: no popular tracks, the rest stays', (
      tester,
    ) async {
      await _pump(
        tester,
        _genre,
        service: _Service()
          ..genreTracks = [_song('t1')]
          ..genreAlbums = albums,
      );
      expect(find.text('Popular songs'), findsNothing);
      expect(find.text('Artists'), findsOneWidget);
    });
  });
}
