// A track's row: what it says of the track, to the eye and to a screen
// reader, and that the keyboard reaches it.
import 'dart:ui' show Tristate;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_button.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/real_fonts.dart';
import 'library_harness.dart';

const _track = MediaEntity(
  id: 't1',
  name: 'Undertow',
  type: MediaItemType.song,
  artist: 'Neon Harbour',
);

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('the playing row is announced as selected', (tester) async {
    final handle = tester.ensureSemantics();
    for (final playing in [true, false]) {
      await pumpLibrary(
        tester,
        TrackRow(track: _track, onTap: () {}),
        playing: playing ? _track : null,
      );
      final node = find.semantics.byLabel(RegExp('Undertow')).evaluate().first;
      expect(
        node.getSemanticsData().flagsCollection.isSelected == Tristate.isTrue,
        playing,
      );
    }
    handle.dispose();
  });

  testWidgets('a number of three figures has its room in a large text', (
    tester,
  ) async {
    await tester.runAsync(loadRealFonts);
    for (final scale in [1.0, 1.5, 2.0, 3.0]) {
      await pumpLibrary(
        tester,
        MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          maxScaleFactor: scale,
          child: TrackRow(track: _track, number: 128, onTap: () {}),
        ),
      );
      final number = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text('128'), matching: find.byType(RichText)),
      );
      expect(number.didExceedMaxLines, isFalse, reason: 'at $scale');
    }
  });

  testWidgets('a wide row has a place for each thing, whatever it holds', (
    tester,
  ) async {
    await tester.runAsync(loadRealFonts);
    const full = MediaEntity(
      id: 't1',
      name: 'Undertow',
      type: MediaItemType.song,
      artist: 'Neon Harbour',
      album: 'Low Tide',
      productionYear: 2014,
      playCount: 14,
      durationTicks: 1500000000,
    );
    final bare = full.copyWith(id: 't2', name: 'Salt', playCount: null);
    Widget rows() => Column(
      children: [
        TrackRow(key: const Key('a'), track: full, onTap: () {}),
        TrackRow(key: const Key('b'), track: bare, onTap: () {}),
      ],
    );
    final downloads = FakeDownloads(here: {'t1'});

    await pumpLibrary(
      tester,
      rows(),
      size: const Size(1200, 700),
      downloads: downloads,
    );
    Finder of(String row, String text) =>
        find.descendant(of: find.byKey(Key(row)), matching: find.text(text));
    expect(find.text(l10n.trackPlays(14)), findsOneWidget);
    expect(find.text(l10n.trackPlays(0)), findsNothing);
    for (final text in ['Neon Harbour', 'Low Tide', '2014', '2:30']) {
      expect(
        tester.getRect(of('a', text)).left,
        moreOrLessEquals(tester.getRect(of('b', text)).left),
        reason: '$text, with a tick and without one',
      );
    }
    expect(
      tester.getCenter(of('a', 'Neon Harbour')).dy,
      moreOrLessEquals(tester.getCenter(of('a', 'Undertow')).dy, epsilon: 2),
    );

    // An artist's own list does not say the artist on every row.
    await pumpLibrary(
      tester,
      TrackRow(
        track: full,
        ofArtist: true,
        omitArtist: 'Neon Harbour',
        onTap: () {},
      ),
      size: const Size(1200, 700),
    );
    expect(find.text('Neon Harbour'), findsNothing);
    expect(find.text('2014'), findsOneWidget);

    // Less room: the artist is under the name, and the rest gives way.
    await pumpLibrary(tester, rows(), size: const Size(800, 700));
    expect(find.text('2014'), findsNothing);
    expect(
      tester.getTopLeft(of('a', 'Neon Harbour')).dx,
      tester.getTopLeft(of('a', 'Undertow')).dx,
    );
  });

  testWidgets('it says whether the track is on the device', (tester) async {
    final handle = tester.ensureSemantics();
    final row = TrackRow(track: _track, onTap: () {});
    await pumpLibrary(tester, row);
    expect(find.bySemanticsLabel(RegExp(l10n.trackDownloaded)), findsNothing);
    await pumpLibrary(tester, row, downloads: FakeDownloads(here: {'t1'}));
    expect(find.bySemanticsLabel(RegExp(l10n.trackDownloaded)), findsOneWidget);
    await pumpLibrary(
      tester,
      row,
      downloads: FakeDownloads(progress: {'t1': 0.4}),
    );
    expect(
      find.bySemanticsLabel(
        RegExp(RegExp.escape(l10n.trackDownloadingPercent(40))),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('a favourite has a heart after its name, whole beside a name '
      'that is not', (tester) async {
    await tester.runAsync(loadRealFonts);
    final loved = _track.copyWith(isFavorite: true, name: 'Undertow ' * 20);
    await pumpLibrary(
      tester,
      Column(
        children: [
          TrackRow(track: loved, onTap: () {}),
          TrackRow(
            track: _track.copyWith(id: 't2'),
            onTap: () {},
          ),
          TrackRow(
            track: loved.copyWith(id: 't3'),
            heart: false,
            onTap: () {},
          ),
        ],
      ),
    );
    final heart = find.byIcon(AppIcons.favorite);
    expect(heart, findsOneWidget);
    expect(tester.getSize(heart), const Size.square(14));
    final name = tester.getRect(find.textContaining('Undertow').first);
    expect(tester.getRect(heart).left, closeTo(name.right + 4, 0.01));
  });

  testWidgets("an album's own artist is left out, another one is not", (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      TrackRow(track: _track, omitArtist: 'Neon Harbour', onTap: () {}),
    );
    expect(find.text('Neon Harbour'), findsNothing);
    await pumpLibrary(
      tester,
      TrackRow(track: _track, omitArtist: 'Somebody', onTap: () {}),
    );
    expect(find.text('Neon Harbour'), findsOneWidget);
  });

  group('its album', () {
    final track = _track.copyWith(album: 'Glass', albumId: 'al1');

    testWidgets('from a wide row, past its middle, and opens by itself', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var played = 0;
      final row = TrackRow(track: track, onTap: () => played++);
      final rig = await pumpLibrary(tester, row, size: const Size(900, 400));
      // The row between the page's insets of 32.
      expect(
        tester.getTopLeft(find.text('Glass')).dx,
        closeTo(32 + 0.55 * (900 - 64), 1),
      );
      expect(
        find.semantics.byLabel('Glass').evaluate().single.getSemanticsData(),
        isSemantics(isButton: true, hasTapAction: true),
      );
      // A little over the word is still the album's.
      await tester.tapAt(
        tester.getTopLeft(find.text('Glass')) + const Offset(4, -6),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect((rig.opened.single as AlbumPage).id, 'al1');
      expect(played, 0);
      await tester.tap(find.text('Undertow'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(played, 1);
      handle.dispose();
    });

    testWidgets('not in a narrow row, an album or a ranking', (tester) async {
      Future<void> none(TrackRow row, {double width = 900}) async {
        await pumpLibrary(tester, row, size: Size(width, 400));
        expect(find.text('Undertow'), findsOneWidget);
        expect(find.text('Glass'), findsNothing);
      }

      await none(TrackRow(track: track, onTap: () {}), width: 390);
      await none(TrackRow(track: track, number: 1, onTap: () {}));
      await none(TrackRow(track: track, rank: 1, onTap: () {}));
      await none(TrackRow(track: track, excludeAlbumId: 'al1', onTap: () {}));
    });
  });

  testWidgets('where everything is on the device only a download shows', (
    tester,
  ) async {
    final row = TrackRow(track: _track, downloaded: false, onTap: () {});
    await pumpLibrary(tester, row, downloads: FakeDownloads(here: {'t1'}));
    expect(find.byIcon(AppIcons.download_done), findsNothing);
    await pumpLibrary(
      tester,
      row,
      downloads: FakeDownloads(progress: {'t1': 1}),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('a download of unknown length is still under reduce motion', (
    tester,
  ) async {
    for (final reduced in [true, false]) {
      await pumpLibrary(
        tester,
        MediaQuery(
          data: MediaQueryData(
            size: const Size(900, 400),
            disableAnimations: reduced,
          ),
          child: TrackRow(track: _track, onTap: () {}),
        ),
        downloads: FakeDownloads(progress: {'t1': -1}),
      );
      final ring = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(ring.value == null, !reduced);
    }
  });

  group('its length', () {
    final long = _track.copyWith(
      durationTicks: 2220000000,
      name: 'A name that is much longer than its line',
    );
    final bare = _track.copyWith(name: 'Short', durationTicks: 1800000000);
    Future<void> rows(
      WidgetTester tester,
      double scale, {
      double width = 390,
    }) => pumpLibrary(
      tester,
      ListView(
        children: [
          TrackRow(track: long, onTap: () {}),
          TrackRow(track: bare, omitArtist: 'Neon Harbour', onTap: () {}),
          const LoadingSegments(count: 1),
        ],
      ),
      size: Size(width, 900),
      textScale: scale,
    );
    final beside = find.textContaining(RegExp(r'^\d+:\d\d$'));

    testWidgets('goes after the artist where the text is very large, and the '
        'rows are as tall as one another', (tester) async {
      await rows(tester, 2);
      expect(tester.takeException(), isNull);
      // After the artist where both have room, or it is left out.
      expect(find.textContaining('Neon Harbour'), findsOneWidget);
      expect(beside, findsOneWidget);
      final name = find.text(long.name);
      expect(tester.widget<Text>(name).maxLines, 2);
      expect(tester.getSize(name).height, 96);
      final heights = {
        for (final row in find.byType(HoverRow).evaluate()) row.size!.height,
      };
      expect(heights, hasLength(1));
      expect(heights.single, greaterThan(100));
      expect(find.byTooltip('More options for Short'), findsOneWidget);
    });

    testWidgets('gives way to the artist before the artist is cut', (
      tester,
    ) async {
      await tester.runAsync(loadRealFonts);
      Future<RenderParagraph> line(double width) async {
        await pumpLibrary(
          tester,
          TrackRow(
            track: long.copyWith(artist: 'Marta Ferrante'),
            onTap: () {},
          ),
          size: Size(width, 900),
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        return tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.textContaining('Marta Ferrante'),
            matching: find.byType(RichText),
          ),
        );
      }

      final narrow = await line(390);
      expect(narrow.text.toPlainText(), 'Marta Ferrante');
      expect(narrow.didExceedMaxLines, isFalse);
      final wide = await line(560);
      expect(wide.text.toPlainText(), startsWith('Marta Ferrante, '));
      expect(wide.didExceedMaxLines, isFalse);
    });

    testWidgets('stays at the end under half as much again, and on a wide '
        'page', (tester) async {
      for (final (scale, width) in [(1.0, 390.0), (1.4, 390.0), (2.0, 900.0)]) {
        await rows(tester, scale, width: width);
        expect(beside, findsNWidgets(2));
        expect(tester.widget<Text>(find.text(long.name)).maxLines, 1);
      }
      await rows(tester, 1);
      expect(tester.getSize(find.byType(HoverRow).first).height, 60);
    });
  });

  testWidgets('all of its end opens its menu, and nothing else moves', (
    tester,
  ) async {
    for (final number in [null, 3]) {
      var played = 0;
      await pumpLibrary(
        tester,
        Align(
          alignment: Alignment.topCenter,
          child: TrackRow(
            track: _track,
            number: number,
            place: RowPlace.only,
            onTap: () => played++,
          ),
        ),
        size: const Size(390, 844),
      );
      final row = tester.getRect(find.byType(HoverRow));
      final dots = tester.getRect(find.byIcon(AppIcons.more_horiz));
      // Drawn as before: on the row's own line, whatever feels the finger.
      expect(row.right - dots.right, closeTo(number == null ? 18 : 16, 0.01));
      final menu = find.text('Play next');
      for (final at in [
        Offset(row.right - 1, row.center.dy),
        Offset(row.right - 47, row.center.dy),
        Offset(row.right - 1, row.top + 1),
        Offset(row.right - 40, row.bottom - 1),
        dots.center,
      ]) {
        await tester.tapAt(at);
        await settle(tester);
        expect(menu, findsOneWidget, reason: '$at');
        await tester.tapAt(const Offset(2, 840));
        await settle(tester);
        expect(menu, findsNothing);
      }
      expect(played, 0);
      await tester.tapAt(Offset(row.right - 56, row.center.dy));
      await settle(tester);
      expect(played, 1);
    }
  });

  testWidgets('Tab reaches it and Enter plays it', (tester) async {
    var played = 0;
    await pumpLibrary(tester, TrackRow(track: _track, onTap: () => played++));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(seconds: 1));
    expect(played, 1);
  });

  testWidgets('without its file it can be neither reached nor pressed', (
    tester,
  ) async {
    await pumpLibrary(tester, const TrackRow(track: _track, onTap: null));
    expect(find.text('Undertow'), findsOneWidget);
    expect(find.byType(EntityMenuButton), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus?.context;
    expect(focused?.findAncestorWidgetOfExactType<TrackRow>(), isNull);
  });
}
