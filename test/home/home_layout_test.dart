// Home's sections: which ones show and the room between them, what it says
// when the server failed, and what each one does.

import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/image/cover_source.dart';
import 'package:flumael/shared/widgets/library/genre_tiles.dart';
import 'package:flumael/shared/widgets/library/pin_drag.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/arrivals_section.dart';
import 'package:flumael/views/home/for_you/stage_section.dart';
import 'package:flumael/views/home/mix_page.dart';
import 'package:flumael/views/home/room_home_sections.dart';
import 'package:flumael/views/home/shortcuts_section.dart';
import 'package:flumael/views/settings/pages/servers/add_server_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/hidden_controls.dart';
import '../helpers/real_fonts.dart';
import '../helpers/rebuilds.dart';
import '../helpers/turned_round.dart';
import '../settings/server_fakes.dart';
import 'home_harness.dart';

class _Album extends NullMusicService {
  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async => [
    homeSong(1),
    homeSong(2),
  ];
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('sections stand one gap apart, and a hidden one leaves none', (
    tester,
  ) async {
    for (final (width, gap) in [
      (390.0, FlumaelTokens.sectionGapDense),
      (900.0, FlumaelTokens.sectionGap),
    ]) {
      // Most played is empty and sits between the other two.
      await pumpHome(
        tester,
        HomeData(),
        sections: ['recently_added', 'most_played', 'genres'],
        width: width,
      );
      expect(find.byType(TracksSection), findsNothing);
      expect(
        tester.getRect(find.byType(GenresSection)).top -
            tester.getRect(find.byType(ArrivalsSection)).bottom,
        closeTo(gap, 0.01),
      );
    }
  });

  testWidgets('a wide pane has the stage and what to go back to side by side', (
    tester,
  ) async {
    for (final stageFirst in [true, false]) {
      await pumpHome(
        tester,
        HomeData()..mixes = 5,
        sections: stageFirst
            ? ['for_you', 'shortcuts', 'recently_added']
            : ['shortcuts', 'for_you', 'recently_added'],
        width: 1200,
        pane: true,
      );
      expect(tester.takeException(), isNull);
      final stage = tester.getRect(find.byType(StageSection));
      final back = tester.getRect(find.byType(ShortcutsSection));
      expect(stage.left < back.left, stageFirst);
      expect(stage.overlaps(back), isFalse);
      expect(back.bottom, closeTo(stage.bottom, 1));
      expect(
        tester.getRect(find.byType(ArrivalsSection)).top,
        greaterThan(stage.bottom),
      );
    }
    // One over the other with another between them, or with less width.
    for (final (width, sections) in [
      (1200.0, ['for_you', 'recently_added', 'shortcuts']),
      (1000.0, ['for_you', 'shortcuts']),
    ]) {
      await pumpHome(
        tester,
        HomeData()..mixes = 5,
        sections: sections,
        width: width,
        pane: true,
      );
      expect(
        tester.getRect(find.byType(ShortcutsSection)).top,
        greaterThan(tester.getRect(find.byType(StageSection)).bottom),
      );
    }
  });

  testWidgets('with nothing on it Home says why, and what to do', (
    tester,
  ) async {
    final data = HomeData()..recent = const [];
    await pumpHome(tester, data, sections: ['recently_added']);
    expect(find.text(l10n.homeNoMusicTitle), findsOneWidget);
    data.recent = HomeData().recent;
    await tester.tap(find.text(l10n.refresh));
    await tester.pumpAndSettle();
    expect(find.byType(ArrivalsSection), findsOneWidget);

    // There is music: what is missing is the sections that show it.
    for (final (sections, title) in [
      (<String>[], l10n.homeAllHiddenTitle),
      (['friends'], l10n.homeNothingTitle),
    ]) {
      await pumpHome(tester, data, sections: sections);
      expect(find.text(title), findsOneWidget);
      expect(find.text(l10n.homeChooseSections), findsOneWidget);
      expect(find.text(l10n.homeNoMusicTitle), findsNothing);
    }
  });

  testWidgets('every section failing is one error, with a working Retry', (
    tester,
  ) async {
    final data = HomeData()
      ..recent = null
      ..genres = null
      ..played = null;
    await pumpHome(tester, data, sections: ['recently_added', 'genres']);
    expect(find.text(l10n.homeLoadFailedTitle), findsOneWidget);

    final back = HomeData();
    data
      ..recent = back.recent
      ..genres = back.genres
      ..played = back.played;
    await tester.tap(find.text(l10n.commonTryAgain));
    await tester.pumpAndSettle();
    expect(find.text(l10n.homeLoadFailedTitle), findsNothing);
    expect(find.byType(ArrivalsSection), findsOneWidget);
    expect(find.byType(GenresSection), findsOneWidget);
  });

  testWidgets('a server out of reach is said as no connection', (tester) async {
    await pumpHome(
      tester,
      HomeData()
        ..recent = null
        ..failure = const SocketException('unreachable'),
      sections: ['recently_added'],
    );
    expect(find.text(l10n.noConnection), findsOneWidget);
    expect(find.text(l10n.commonTryAgain), findsOneWidget);
  });

  testWidgets('one failing section does not take Home down', (tester) async {
    await pumpHome(
      tester,
      HomeData()..genres = null,
      sections: ['recently_added', 'genres'],
    );
    expect(find.text(l10n.homeLoadFailedTitle), findsNothing);
    expect(find.byType(GenresSection), findsNothing);
    expect(find.byType(ArrivalCard), findsWidgets);
  });

  group('no server in use', () {
    const nas = MusicServer(
      id: 'nas',
      name: 'NAS',
      url: 'http://nas.lan:8096',
      type: 'jellyfin',
    );

    testWidgets('with none saved it offers the sources, each its form', (
      tester,
    ) async {
      final rig = await pumpHome(
        tester,
        HomeData()..server = false,
        sections: ['recently_added'],
      );
      expect(find.text(l10n.homeSourcesFirst), findsOneWidget);
      expect(find.text(l10n.settingsServersYourSources), findsNothing);
      await tester.tap(find.text(l10n.settingsAddSambaTitle));
      expect((rig.opened.single as AddServerPage).type, 'samba');
    });

    testWidgets('a saved one comes first, and a tap goes back to it', (
      tester,
    ) async {
      final controller = FakeServers(const [nas]);
      await pumpHome(
        tester,
        HomeData()..server = false,
        sections: ['recently_added'],
        controller: controller,
      );
      expect(find.text(l10n.homeSourcesFirst), findsNothing);
      expect(find.text(l10n.homeSourcesSaved), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('NAS')).dy,
        lessThan(tester.getTopLeft(find.text('Plex')).dy),
      );
      await tester.tap(find.text('NAS'));
      await tester.pumpAndSettle();
      expect(controller.used, ['nas']);
    });
  });

  testWidgets('nothing below moves when "Recently added" arrives', (
    tester,
  ) async {
    for (final width in [390.0, 900.0]) {
      final data = HomeData()
        ..recentGate = Completer<void>()
        ..mixes = 1;
      await pumpHome(
        tester,
        data,
        sections: ['recently_added', 'for_you'],
        width: width,
      );
      expect(find.byType(ArrivalCard), findsNothing, reason: 'on its way');
      final before = tester.getRect(find.text('Mix 0'));
      data.recentGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(ArrivalCard), findsWidgets);
      expect(tester.getRect(find.text('Mix 0')), before);
    }
  });

  testWidgets('a most played track plays the whole list from itself', (
    tester,
  ) async {
    final rig = await pumpHome(
      tester,
      HomeData()..mostPlayed = [for (var i = 0; i < 12; i++) homeSong(i)],
      sections: ['most_played'],
      width: 900,
    );
    // Two columns read along the rows, each track with its place.
    expect(find.byType(TrackRow), findsNWidgets(6));
    final one = tester.getTopLeft(find.text('Song 0'));
    final two = tester.getTopLeft(find.text('Song 1'));
    expect(two.dy, one.dy);
    expect(two.dx, greaterThan(one.dx));
    expect(find.text('6'), findsOneWidget);
    // Home shows no figures of what was heard.
    expect(find.textContaining(RegExp(r'\bplays?\b')), findsNothing);
    await tester.tap(find.text('Song 3'));
    await tester.pumpAndSettle();
    final (ids, at) = rig.plays.single;
    expect(ids, [for (var i = 0; i < 12; i++) 'so$i']);
    expect(at, 3);
  });

  testWidgets('shortcuts take turns between what was played, the favourites', (
    tester,
  ) async {
    for (final (width, columns) in [(390.0, 2), (900.0, 3)]) {
      final rig = await pumpHome(
        tester,
        HomeData()
          ..favouriteAlbums = [
            for (var i = 0; i < 5; i++) homeAlbum(i, favourite: true),
          ]
          ..favouriteArtists = [for (var i = 0; i < 4; i++) homeArtist(i)],
        sections: ['shortcuts'],
        width: width,
      );
      final tiles = find.descendant(
        of: find.byType(ShortcutsSection),
        matching: find.descendant(
          of: find.byType(EvenColumns),
          matching: find.byType(Text),
        ),
      );
      expect(tiles, findsNWidgets(6));
      final tops = {
        for (var i = 0; i < 6; i++) tester.getRect(tiles.at(i)).left,
      };
      expect(tops, hasLength(columns));
      await tester.tap(tiles.at(0));
      expect(rig.opened, hasLength(1));
    }
  });

  testWidgets('on a phone the pinned come first, none of them twice', (
    tester,
  ) async {
    List<String> names() => [
      for (final p in tester.widgetList<PinDrag>(
        find.descendant(
          of: find.byType(ShortcutsSection),
          matching: find.byType(PinDrag),
        ),
      ))
        p.item.name,
    ];
    HomeData data() => HomeData()
      ..favouriteAlbums = [
        for (var i = 0; i < 5; i++) homeAlbum(i, favourite: true),
      ]
      ..pins = [
        favouriteSongsPlaylist(''),
        homeAlbum(1, favourite: true),
        const MediaEntity(id: 'p', name: 'Mine', type: MediaItemType.playlist),
      ];
    await pumpHome(tester, data(), sections: ['shortcuts'], width: 390);
    final phone = names();
    expect(phone.take(3), ['Favourite songs', 'Fav 1', 'Mine']);
    expect(phone, hasLength(6));
    expect(phone.toSet(), hasLength(6));

    // Beside the sidebar, which has them, nothing changes.
    await pumpHome(
      tester,
      data()..sidebar = true,
      sections: ['shortcuts'],
      width: 390,
    );
    final beside = names();
    await pumpHome(
      tester,
      data()..pins = null,
      sections: ['shortcuts'],
      width: 390,
    );
    expect(beside, names());

    // The favourite songs alone do not open the section.
    await pumpHome(
      tester,
      HomeData()
        ..played = const []
        ..pins = [favouriteSongsPlaylist('')],
      sections: ['shortcuts', 'recently_added'],
      width: 390,
    );
    expect(find.byType(ShortcutsSection), findsNothing);
  });

  testWidgets('a shortcut\'s name has the whole tile, Play over its end', (
    tester,
  ) async {
    final data = HomeData()
      ..favouriteAlbums = [
        for (var i = 0; i < 6; i++) homeAlbum(i, favourite: true, long: true),
      ];
    await pumpHome(tester, data, sections: ['shortcuts'], width: 900);
    Finder inTiles(Finder what) =>
        find.descendant(of: find.byType(EvenColumns), matching: what);
    final tile = find
        .ancestor(
          of: inTiles(find.byType(Text)).first,
          matching: find.byType(Pressable),
        )
        .first;
    final name = tester.getRect(inTiles(find.byType(Text)).first);
    final box = tester.getRect(tile);
    // Cover, its room and the gap after it, and no more.
    expect(name.right, greaterThan(box.right - 24));

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    // Each mask is a picture of its own at every frame: none at rest.
    expect(inTiles(find.byType(ShaderMask)), findsNothing);
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await pointer.addPointer(location: Offset.zero);
    addTearDown(pointer.removePointer);
    await pointer.moveTo(box.center);
    await tester.pumpAndSettle();
    expect(inTiles(find.byType(ShaderMask)), findsOneWidget);
    final play = find.descendant(of: tile, matching: find.byTooltip('Play'));
    expect(play.hitTestable(), findsOneWidget);
    expect(tester.getRect(play).right, lessThanOrEqualTo(box.right - 8));
    expect(
      tester.getRect(inTiles(find.byType(Text)).first),
      name,
      reason: 'the name stays where it is',
    );

    // Large text has two in a row.
    await pumpHome(
      tester,
      data,
      sections: ['shortcuts'],
      width: 900,
      textScale: 1.5,
    );
    expect(tester.widget<EvenColumns>(find.byType(EvenColumns)).count, 2);
  });

  testWidgets('in large text a phone has four tiles, one under the other', (
    tester,
  ) async {
    for (final (scale, columns) in [(1.0, 2), (1.5, 1), (2.0, 1)]) {
      await pumpHome(
        tester,
        HomeData()
          ..played = [for (var i = 0; i < 6; i++) homeSong(i, albumId: 'r$i')],
        sections: ['shortcuts'],
        width: 390,
        textScale: scale,
      );
      final tiles = tester.widget<EvenColumns>(find.byType(EvenColumns));
      expect(tiles.count, columns);
      if (columns == 1) {
        expect(tiles.children.length, lessThanOrEqualTo(4));
      } else {
        expect(tiles.children.length, greaterThan(4));
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the tile of the playing album pauses it and plays it on', (
    tester,
  ) async {
    for (final playing in [true, false]) {
      final rig = await pumpHome(
        tester,
        HomeData()
          ..current = homeSong(9, albumId: 'r1')
          ..playing = playing,
        sections: ['shortcuts'],
        width: 900,
      );
      final label = playing ? 'Pause' : 'Play';
      final button = find.descendant(
        of: find.ancestor(
          of: find.text('Record r1'),
          matching: find.byType(Pressable),
        ),
        matching: find.byTooltip(label),
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(rig.transport, [playing ? 'pause' : 'play']);
      expect(rig.opened, isEmpty);
    }
  });

  testWidgets('any other tile plays under a pointer; on a phone none does', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    final data = HomeData()..service = _Album();
    final rig = await pumpHome(
      tester,
      data,
      sections: ['shortcuts'],
      width: 900,
    );
    final play = find.descendant(
      of: find.ancestor(
        of: find.text('Record r1'),
        matching: find.byType(Pressable),
      ),
      matching: find.byTooltip('Play'),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Record r1')));
    await tester.pumpAndSettle();
    await mouse.moveTo(tester.getCenter(play));
    await mouse.down(tester.getCenter(play));
    await mouse.up();
    await tester.pumpAndSettle();
    await mouse.removePointer();
    expect(rig.plays.single.$1, ['so1', 'so2']);
    expect(rig.opened, isEmpty);

    await pumpHome(tester, data, sections: ['shortcuts']);
    expect(find.byTooltip('Play'), findsNothing);
  });

  testWidgets('nothing below moves when "Most played" arrives', (tester) async {
    for (final width in [390.0, 900.0]) {
      final data = HomeData()
        ..playedGate = Completer<void>()
        ..mostPlayed = [for (var i = 0; i < 12; i++) homeSong(i)];
      await pumpHome(
        tester,
        data,
        sections: ['most_played', 'genres'],
        width: width,
      );
      expect(find.byType(TrackRow), findsNothing, reason: 'on its way');
      final before = tester.getRect(find.text(l10n.commonGenres));
      data.playedGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(TrackRow), findsWidgets);
      expect(tester.getRect(find.text(l10n.commonGenres)), before);
    }
  });

  testWidgets('the second suggestion is the last thing on Home', (
    tester,
  ) async {
    for (final width in [390.0, 900.0]) {
      final rig = await pumpHome(
        tester,
        HomeData()
          ..because = [
            for (var i = 0; i < 2; i++)
              (
                because: homeArtist(i),
                items: [for (var j = 0; j < 4; j++) homeAlbum(j)],
              ),
          ],
        sections: ['because', 'recently_added'],
        width: width,
      );
      final [first, last] = [
        for (var i = 0; i < 2; i++) tester.getRect(find.text('Singer $i')),
      ];
      final between = tester.getRect(find.byType(ArrivalsSection));
      expect(first.bottom, lessThan(between.top));
      expect(last.top, greaterThan(between.bottom));
      await tester.tap(find.text('Singer 1'));
      expect(rig.opened, hasLength(1));
    }
  });

  testWidgets('nothing to come back to: no shortcuts', (tester) async {
    await pumpHome(
      tester,
      HomeData()..played = const [],
      sections: ['shortcuts', 'recently_added'],
    );
    expect(find.byType(ShortcutsSection), findsNothing);
    expect(find.byType(ArrivalsSection), findsOneWidget);
  });

  testWidgets('the genres wait for the listening they are ordered by', (
    tester,
  ) async {
    final taste = Completer<TasteProfile>();
    await pumpHome(
      tester,
      HomeData()..taste = taste.future,
      sections: ['genres'],
    );
    expect(tester.widget<GenreTiles>(find.byType(GenreTiles)).genres, isNull);
    taste.complete(
      TasteProfile.fromEvents([
        PlayEvent(
          trackId: 't',
          genres: const ['genre 3'],
          startedAt: DateTime.now(),
          completed: true,
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<GenreTiles>(find.byType(GenreTiles))
          .genres!
          .map((g) => g.id),
      ['ge3', 'ge0', 'ge1', 'ge2', 'ge4'],
    );
  });

  testWidgets('a mix plays from its button, and from its menu', (tester) async {
    for (final width in [390.0, 900.0]) {
      final rig = await pumpHome(
        tester,
        HomeData()..mixes = 1,
        sections: ['for_you'],
        width: width,
      );
      await tester.tap(
        width > 600 ? find.text('Play') : find.byTooltip('Play'),
      );
      await tester.pumpAndSettle();
      expect(rig.plays, hasLength(1));
      expect(rig.opened, isEmpty);

      await tester.tap(find.text('Mix 0'), buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      for (final label in ['Shuffle', 'Play next', 'Add to queue']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      await tester.tap(find.text('Play').last);
      await tester.pumpAndSettle();
      expect(rig.plays, hasLength(2));
    }
  });

  testWidgets('a strip of the stage opens in place, then goes to its page', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final rig = await pumpHome(
      tester,
      HomeData()..mixes = 7,
      sections: ['for_you'],
      width: 1100,
    );
    final stage = tester.getRect(find.byType(StageSection));
    Finder act(int i) => find
        .ancestor(of: find.text('Mix $i'), matching: find.byType(Pressable))
        .first;
    double sideOf(int i) => tester.getSize(act(i)).width;
    expect(sideOf(0), greaterThan(400));
    expect(sideOf(1), StageMetrics.strip);
    // Only the open one can be played.
    expect(find.semantics.byLabel('Play'), findsOne);

    final full = sideOf(0);
    await tester.tap(act(2));
    await tester.pump();
    // On the way only places change.
    final builds = await rebuildsDuring(
      () => pumpFrames(tester, const Duration(milliseconds: 100)),
    );
    expect(sideOf(2), inExclusiveRange(StageMetrics.strip, full - 1));
    expect(builds[TitleText], isNull);
    expect(builds[CoverScope], isNull);
    await tester.pumpAndSettle();
    expect(rig.opened, isEmpty);
    expect(sideOf(2), greaterThan(400));
    expect(sideOf(1), StageMetrics.strip);
    expect(tester.getRect(find.byType(StageSection)), stage);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Mix 2'));
    expect((rig.opened.single as MixPage).mixId, 'mix2');
    handle.dispose();
  });

  testWidgets('the open mix goes to its page with its cover, as it is cut', (
    tester,
  ) async {
    final rig = await pumpHome(
      tester,
      HomeData()
        ..mixes = 7
        ..ownServerId = 'test',
      sections: ['for_you'],
      width: 1100,
    );
    final act = tester.getRect(
      find
          .ancestor(of: find.text('Mix 0'), matching: find.byType(Pressable))
          .first,
    );
    await tester.tap(find.text('Mix 0'));
    expect((rig.opened.single as MixPage).mixId, 'mix0');
    final frame = rig.from.single.source! as RenderCoverFrame;
    expect(frame.place, act);
    expect(frame.over, isNotNull, reason: 'the veil and the words');
  });

  for (final reduce in [false, true]) {
    testWidgets('the stage called back to the mix it left '
        '${reduce ? 'is there at once' : 'keeps its speed'}', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduce);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpHome(
        tester,
        HomeData()..mixes = 7,
        sections: ['for_you'],
        width: 1100,
      );
      Finder act(int i) => find
          .ancestor(of: find.text('Mix $i'), matching: find.byType(Pressable))
          .first;
      double sideOf(int i) => tester.getSize(act(i)).width;
      final full = sideOf(0);
      await tester.tap(act(1));
      await tester.pump();
      if (reduce) {
        expect(sideOf(0), StageMetrics.strip);
        await tester.tap(act(0));
        await tester.pump();
        expect(sideOf(0), full);
      } else {
        await tester.pump(const Duration(milliseconds: 40));
        await expectKeepsItsSpeed(
          tester,
          () => sideOf(1),
          () => tester.tap(act(0)),
        );
        await tester.pump(const Duration(milliseconds: 40));
        await expectKeepsItsSpeed(
          tester,
          () => sideOf(1),
          () => tester.tap(act(1)),
        );
        await tester.tap(act(0));
      }
      await tester.pumpAndSettle();
      expect(sideOf(0), full);
      expect(sideOf(1), StageMetrics.strip);
    });
  }

  group('the stage under a drag', () {
    Finder act(int i) => find
        .ancestor(of: find.text('Mix $i'), matching: find.byType(Pressable))
        .first;
    Future<(HomeRig, double Function(int), double)> pumpStage(
      WidgetTester tester,
    ) async {
      final rig = await pumpHome(
        tester,
        HomeData()..mixes = 7,
        sections: ['for_you'],
        width: 1100,
      );
      double sideOf(int i) =>
          act(i).evaluate().isEmpty ? 0 : tester.getSize(act(i)).width;
      return (rig, sideOf, sideOf(0));
    }

    for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
      testWidgets('its edge goes with the ${kind.name}, and it opens '
          'or comes back', (tester) async {
        final (rig, sideOf, full) = await pumpStage(tester);
        final way = full - StageMetrics.strip;
        final from = tester.getCenter(find.byType(StageSection));
        var hand = await tester.startGesture(from, kind: kind);
        await hand.moveBy(const Offset(-30, 0));
        await tester.pump();
        final edge = tester.getRect(act(1)).left;
        await hand.moveBy(const Offset(-100, 0));
        await tester.pump();
        expect(tester.getRect(act(1)).left, closeTo(edge - 100, 0.5));
        expect(sideOf(0) + sideOf(1), closeTo(full + StageMetrics.strip, 0.5));
        // Held still, then let go past a quarter: it goes on.
        await hand.moveBy(Offset(-way * 0.3, 0));
        await tester.pump(const Duration(seconds: 1));
        await hand.up(timeStamp: const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(sideOf(1), full);
        expect(sideOf(0), StageMetrics.strip);
        expect(rig.opened, isEmpty);

        // Not far enough: back.
        hand = await tester.startGesture(from, kind: kind);
        await hand.moveBy(const Offset(-30, 0));
        await hand.moveBy(Offset(-way * 0.15, 0));
        await tester.pump(const Duration(seconds: 1));
        await hand.up(timeStamp: const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(sideOf(1), full);

        // Thrown, a short way is enough.
        await tester.flingFrom(
          from,
          const Offset(120, 0),
          900,
          deviceKind: kind,
        );
        await tester.pumpAndSettle();
        expect(sideOf(0), full);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('one drag passes several and comes back, and stops at the '
        'ends', (tester) async {
      final (_, sideOf, full) = await pumpStage(tester);
      final way = full - StageMetrics.strip;
      final hand = await tester.startGesture(
        tester.getCenter(find.byType(StageSection)),
        kind: PointerDeviceKind.mouse,
      );
      // Nothing before the first.
      await hand.moveBy(const Offset(20, 0));
      await hand.moveBy(const Offset(300, 0));
      await tester.pump();
      expect(sideOf(0), full);
      // No way to make up for: the other way answers at once.
      await hand.moveBy(Offset(-way * 2.5, 0));
      await tester.pump();
      expect(sideOf(2), closeTo((full + StageMetrics.strip) / 2, 1));
      expect(sideOf(3), closeTo((full + StageMetrics.strip) / 2, 1));
      await hand.moveBy(Offset(way * 1.5, 0));
      await tester.pump();
      expect(sideOf(1), closeTo(full, 1));
      await hand.moveBy(Offset(-way * 9, 0));
      await tester.pump();
      expect(sideOf(6), closeTo(full, 1));
      await hand.up();
      await tester.pumpAndSettle();
      expect(sideOf(6), full);
      expect(tester.takeException(), isNull);
    });

    testWidgets('taken on its way it does not jump', (tester) async {
      final (_, sideOf, _) = await pumpStage(tester);
      await tester.tap(act(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      // Sent elsewhere before it was there, then held.
      await tester.tap(act(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final hand = await tester.startGesture(
        tester.getCenter(find.byType(StageSection)),
        kind: PointerDeviceKind.mouse,
      );
      await hand.moveBy(const Offset(7, 0));
      await tester.pump();
      var sides = [for (var i = 0; i < 7; i++) sideOf(i)];
      for (var step = 0; step < 60; step++) {
        await hand.moveBy(Offset(step < 40 ? 10 : -10, 0));
        await tester.pump();
        final now = [for (var i = 0; i < 7; i++) sideOf(i)];
        for (var i = 0; i < 7; i++) {
          expect(now[i], closeTo(sides[i], 11), reason: 'mix $i, step $step');
        }
        sides = now;
      }
      await hand.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a press with an unsteady hand is still a press', (
      tester,
    ) async {
      final (_, sideOf, full) = await pumpStage(tester);
      final hand = await tester.startGesture(
        tester.getCenter(act(2)),
        kind: PointerDeviceKind.mouse,
      );
      await hand.moveBy(const Offset(4, 0));
      await hand.up();
      await tester.pumpAndSettle();
      expect(sideOf(2), full);
    });

    testWidgets('on its way only places change', (tester) async {
      await pumpStage(tester);
      final hand = await tester.startGesture(
        tester.getCenter(find.byType(StageSection)),
        kind: PointerDeviceKind.mouse,
      );
      await hand.moveBy(const Offset(-20, 0));
      await hand.moveBy(const Offset(-20, 0));
      await tester.pump();
      final builds = await rebuildsDuring(() async {
        for (var i = 0; i < 6; i++) {
          await hand.moveBy(const Offset(-20, 0));
          await tester.pump();
        }
      });
      expect(builds[TitleText], isNull);
      expect(builds[CoverScope], isNull);
      await hand.up();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('a mix is read with its artists, and opens its page', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final rig = await pumpHome(
      tester,
      HomeData()..mixes = 1,
      sections: ['for_you'],
    );
    final card = find.semantics.byLabel(RegExp('Mix 0'));
    expect(card, findsOne);
    expect(card.evaluate().single.label, contains('Artist A, Artist B'));
    expect(labelledPressablesHidingControls(tester), isEmpty);
    await tester.tap(find.text('Mix 0'));
    expect((rig.opened.single as MixPage).mixId, 'mix0');
    handle.dispose();
  });

  for (final width in [390.0, 760.0, 900.0, 940.0]) {
    for (final scale in [1.0, 1.3, 1.5, 2.0]) {
      testWidgets('everything holds its words at $width, ${scale}x', (
        tester,
      ) async {
        await pumpHome(
          tester,
          HomeData()
            ..friends = true
            ..mixes = 3
            ..because = [
              for (var i = 0; i < 2; i++)
                (
                  because: homeArtist(i),
                  items: [for (var j = 0; j < 8; j++) homeAlbum(j, long: true)],
                ),
            ]
            ..recent = [for (var i = 0; i < 8; i++) homeAlbum(i, long: true)]
            ..mostPlayed = [for (var i = 0; i < 12; i++) homeSong(i)]
            ..favouriteArtists = [for (var i = 0; i < 4; i++) homeArtist(i)],
          sections: [
            'shortcuts',
            'friends',
            'because',
            'recently_added',
            'for_you',
            'artists',
            'most_played',
            'genres',
          ],
          width: width,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        // A card's last line ends inside its row, a title is never cut.
        for (final card in find.byType(ArrivalCard).evaluate()) {
          final it = find.byWidget(card.widget);
          final row = find.ancestor(of: it, matching: find.byType(ListView));
          final words = find.descendant(of: it, matching: find.byType(Text));
          expect(
            tester.getRect(words.last).bottom,
            lessThanOrEqualTo(tester.getRect(row.first).bottom + 0.01),
          );
        }
        for (final title in [l10n.homeRecentlyAdded, l10n.homeShortcuts]) {
          final p = tester.renderObject<RenderParagraph>(find.text(title));
          expect(p.didExceedMaxLines, isFalse, reason: title);
        }
      });
    }
  }
}
