// The profile's page: the figures over a period, another period without a
// flash, a server that does not answer, no listening yet, the two sections
// and the links that open them.

import 'dart:async';

import 'package:flumael/infrastructure/models/listening_stats.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/router.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/rows/slice_grid.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/profile/listened_covers.dart';
import 'package:flumael/views/profile/listening_chart.dart';
import 'package:flumael/views/profile/profile_providers.dart';
import 'package:flumael/views/profile/profile_screen.dart';
import 'package:flumael/views/profile/recent_listens.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';
import '../helpers/memory_database.dart';
import '../helpers/real_fonts.dart';
import '../helpers/recording_player.dart';

/// Tuesday 22 December 2026.
final _now = DateTime(2026, 12, 22, 15);

ListeningStats _stats(
  ListeningPeriod period, {
  Duration time = const Duration(hours: 12, minutes: 40),
  Duration? before = const Duration(hours: 10, minutes: 40),
  int plays = 1204,
}) {
  final starts = period.bars(_now);
  return ListeningStats(
    period: period,
    everListened: true,
    time: time,
    plays: plays,
    artists: 1,
    tracks: 87,
    before: period.days == null ? null : before,
    bars: [
      for (final (i, s) in starts.indexed)
        (start: s, time: Duration(minutes: plays == 0 ? 0 : (i % 3) * 45)),
    ],
    topArtists: const [
      ListenedItem(id: 'ar1', plays: 9, time: Duration(minutes: 72)),
      ListenedItem(id: 'gone', plays: 8, time: Duration(minutes: 60)),
    ],
    topAlbums: const [
      ListenedItem(id: 'al1', plays: 9, time: Duration(minutes: 72)),
    ],
    topTracks: const [
      ListenedItem(id: 'gone', plays: 12, time: Duration(minutes: 40)),
      ListenedItem(id: 't1', plays: 9, time: Duration(minutes: 30)),
    ],
    genres: const ['Rock', 'Nowhere'],
  );
}

const _items = {
  'ar1': MediaEntity(id: 'ar1', name: 'Neon', type: MediaItemType.artist),
  'al1': MediaEntity(id: 'al1', name: 'Sale', type: MediaItemType.album),
  't1': MediaEntity(
    id: 't1',
    name: 'Undertow',
    type: MediaItemType.song,
    artist: 'Neon',
  ),
};

/// What the player was asked to play.
final plays = <(List<String>, int?)>[];

Future<GoRouter> _pump(
  WidgetTester tester, {
  FutureOr<ListeningStats> Function(ListeningPeriod period)? stats,
  bool offline = false,
  List<PlayEvent> listens = const [],
  Locale? locale,
  double width = 900,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'room_settings': '{"name":"Marta"}'});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: '/profile',
    routes: [
      GoRoute(
        path: '/profile',
        builder: (_, state) =>
            ProfileScreen(tab: state.uri.queryParameters['tab']),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        friendsControllerProvider.overrideWith(FakeFriends.new),
        ownServerIdProvider.overrideWithValue('srv'),
        currentServerIdProvider.overrideWithValue('srv'),
        listeningStatsProvider.overrideWith(
          (_, period) async => (stats ?? _stats)(period),
        ),
        recentListensProvider.overrideWith(
          (_, limit) => Stream.value(listens.take(limit).toList()),
        ),
        playerControllerProvider.overrideWith(() => RecordingPlayer(plays)),
        ownItemProvider.overrideWith(
          (_, id) async => offline ? throw StateError('no answer') : _items[id],
        ),
        ownGenresProvider.overrideWith(
          (_) async => offline
              ? throw StateError('no answer')
              : {
                  'rock': const MediaEntity(
                    id: 'g1',
                    name: 'Rock',
                    type: MediaItemType.genre,
                  ),
                },
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          maxScaleFactor: scale,
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('the figures, the days and what was listened to', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(find.text('Marta'), findsOneWidget);
    expect(find.text('12 hours and 40 minutes'), findsOneWidget);
    expect(find.text('2 hours more than in the 7 days before'), findsOneWidget);
    expect(find.text('1,204'), findsOneWidget);
    expect(find.text('artist'), findsOneWidget);
    expect(find.text('87'), findsOneWidget);
    // One sentence for who cannot see the bars.
    expect(find.bySemanticsLabel(RegExp('1 hour and 30 minutes')), findsOne);
    expect(find.text('Neon'), findsWidgets);
    expect(find.text('1 h 12 min'), findsNWidgets(2));
    expect(find.text('Rock'), findsOneWidget);
    // What the server has no more is left out, and the ranks close up.
    final row = tester.widget<TrackRow>(find.byType(TrackRow));
    expect((row.track.id, row.rank, row.track.playCount), ('t1', 1, 9));
    semantics.dispose();
  });

  group('the last listens', () {
    final now = DateTime.now();
    final noon = DateTime(now.year, now.month, now.day, 12);
    PlayEvent listen(String id, DateTime at) => PlayEvent(
      trackId: id,
      title: 'Song $id',
      artistName: 'Neon',
      startedAt: at,
      durationMs: 200000,
    );

    testWidgets('five of them with how long ago, played again by a press, and '
        'one the server has no more is greyed', (tester) async {
      plays.clear();
      await _pump(
        tester,
        listens: [
          listen('t1', now.subtract(const Duration(minutes: 12, seconds: 5))),
          for (var i = 0; i < 6; i++)
            listen('gone$i', now.subtract(Duration(hours: 2 + i))),
        ],
      );
      final rows = tester
          .widgetList<ListenRow>(find.byType(ListenRow))
          .toList();
      expect(rows, hasLength(5));
      expect(find.text('12 min ago'), findsOneWidget);
      // The server's own name of it, once it says it.
      final first = find.byType(ListenRow).first;
      await tester.ensureVisible(first);
      await tester.tap(first);
      await tester.pump();
      expect(plays.single.$1, ['t1']);
      final gone = tester.widget<TrackRow>(
        find.descendant(
          of: find.byType(ListenRow).at(1),
          matching: find.byType(TrackRow),
        ),
      );
      expect(gone.onTap, isNull);
    });

    testWidgets('with the server away they are there, from the log', (
      tester,
    ) async {
      await _pump(tester, offline: true, listens: [listen('t1', now)]);
      expect(find.text('Song t1'), findsOneWidget);
      expect(
        tester
            .widget<TrackRow>(
              find.descendant(
                of: find.byType(ListenRow),
                matching: find.byType(TrackRow),
              ),
            )
            .onTap,
        isNotNull,
      );
    });

    testWidgets('nothing where nothing was heard', (tester) async {
      await _pump(tester);
      expect(find.text('Recent listens'), findsNothing);
    });

    testWidgets('their page goes by day', (tester) async {
      await _pump(
        tester,
        locale: const Locale('it'),
        width: 390,
        scale: 1.5,
        listens: [
          listen('t1', noon),
          for (var i = 0; i < 5; i++)
            listen('t1', DateTime(now.year, now.month, now.day - 1, 9 - i)),
        ],
      );
      expect(tester.takeException(), isNull);
      final all = find.descendant(
        of: find.ancestor(
          of: find.text('Ultimi ascolti'),
          matching: find.byType(SectionHeader),
        ),
        matching: find.text('Tutti'),
      );
      await tester.ensureVisible(all);
      await tester.tap(all);
      await tester.pumpAndSettle();
      expect(find.text('Oggi'), findsOneWidget);
      expect(find.text('Ieri'), findsOneWidget);
      expect(find.textContaining('12:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('a day has its name', () async {
      final it = await AppLocalizations.delegate.load(const Locale('it'));
      await initializeDateFormatting('it');
      String name(DateTime d) => RecentListensPage.dayName(it, d, _now);
      expect(name(DateTime(2026, 12, 22, 1)), 'Oggi');
      expect(name(DateTime(2026, 12, 21, 23)), 'Ieri');
      expect(name(DateTime(2026, 12, 20)), 'Domenica 20 dicembre');
      expect(name(DateTime(2025, 12, 20)), contains('2025'));
    });
  });

  testWidgets('the figures are whole on a narrow phone with large text', (
    tester,
  ) async {
    await _pump(tester, width: 320, scale: 2);
    expect(tester.takeException(), isNull);
    final slice = tester.getSize(find.byType(SliceFigure).first).width;
    for (final text in ['1,204', 'plays', 'artist']) {
      final p = tester.renderObject<RenderParagraph>(find.text(text));
      expect(p.didExceedMaxLines, isFalse, reason: text);
      // As drawn, once it has shrunk.
      final drawn = MatrixUtils.transformRect(
        p.getTransformTo(null),
        Offset.zero & p.size,
      );
      expect(drawn.width, lessThanOrEqualTo(slice + 0.5), reason: text);
    }
  });

  testWidgets('a bar tapped says its day, tapped again lets it go', (
    tester,
  ) async {
    await _pump(tester);
    final chart = tester.getRect(find.byType(ListeningChart));
    final first = Offset(chart.left + 10, chart.bottom - 60);
    await tester.tapAt(first);
    await tester.pump();
    expect(find.text('Wednesday, nothing played'), findsOneWidget);
    await tester.tapAt(first);
    await tester.pump();
    expect(find.text('Wednesday, nothing played'), findsNothing);
  });

  testWidgets('another period keeps the page until it is read', (tester) async {
    final month = Completer<ListeningStats>();
    await _pump(
      tester,
      stats: (p) => p == ListeningPeriod.month ? month.future : _stats(p),
    );
    final covers = tester.getTopLeft(find.byType(ListenedCovers).first);
    await tester.tap(find.text('30 days'));
    await tester.pumpAndSettle();
    expect(find.text('12 hours and 40 minutes'), findsOneWidget);
    month.complete(
      _stats(ListeningPeriod.month, time: const Duration(minutes: 5)),
    );
    await tester.pumpAndSettle();
    expect(find.text('5 minutes'), findsOneWidget);
    expect(find.text('12 hours and 40 minutes'), findsNothing);
    expect(tester.getTopLeft(find.byType(ListenedCovers).first), covers);
  });

  testWidgets('with nothing before to compare, it says the period', (
    tester,
  ) async {
    await _pump(tester, stats: (p) => _stats(p, before: null));
    expect(find.textContaining('before'), findsNothing);
    expect(find.text('In the last 7 days'), findsOneWidget);
  });

  testWidgets('a server that does not answer leaves the figures and the days', (
    tester,
  ) async {
    await _pump(tester, offline: true);
    expect(find.text('12 hours and 40 minutes'), findsOneWidget);
    expect(find.byType(ListeningChart), findsOneWidget);
    expect(find.text('Rock'), findsNothing);
    expect(find.byType(TrackRow), findsNothing);
    expect(find.text('1 h 12 min'), findsNothing);
  });

  testWidgets('no listening yet is one message', (tester) async {
    await _pump(tester, stats: (p) => ListeningStats(period: p));
    expect(find.byType(PageMessage), findsOneWidget);
    expect(find.text('Browse the Library'), findsOneWidget);
    expect(find.byType(ListeningChart), findsNothing);
    expect(find.text('30 days'), findsNothing);
  });

  testWidgets('a log that cannot be read offers to read it again', (
    tester,
  ) async {
    var broken = true;
    await _pump(
      tester,
      stats: (p) => broken ? throw StateError('locked') : _stats(p),
    );
    broken = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('12 hours and 40 minutes'), findsOneWidget);
  });

  testWidgets('the name is written over in its place', (tester) async {
    await _pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ProfileScreen)),
    );
    String name() => container.read(roomSettingsControllerProvider).displayName;
    final title = find.byKey(const ValueKey('profile_name'));
    final field = find.byKey(const ValueKey('profile_name_field'));
    Future<void> write(String text) async {
      await tester.tap(title);
      await tester.pumpAndSettle();
      await tester.enterText(field, text);
    }

    await write('Alex');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(name(), 'Alex');
    expect(field, findsNothing);
    expect(find.text('Alex'), findsWidgets);

    await write('Bea');
    await tester.tap(find.byKey(const ValueKey('profile_name_keep')));
    await tester.pumpAndSettle();
    expect(name(), 'Bea');

    await write('Never mind');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(name(), 'Bea');

    // Nothing written keeps the name there was.
    await write('  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(name(), 'Bea');

    // The page left with the box open counts too.
    await write('Alessandro');
    unawaited(
      Navigator.of(tester.element(find.byType(ProfileScreen))).push(
        PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox()),
      ),
    );
    await tester.pumpAndSettle();
    expect(name(), 'Alessandro');
  });

  testWidgets('the colour is drawn once, then kept', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    int read() {
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);
      return c.read(roomSettingsControllerProvider).color;
    }

    final first = read();
    expect(first, inInclusiveRange(0, roomAvatarPaletteSize - 1));
    for (var i = 0; i < 5; i++) {
      expect(read(), first);
    }
  });

  for (final width in [390.0, 700.0, 1280.0]) {
    testWidgets('lays out at ${width.round()}, large text included', (
      tester,
    ) async {
      await _pump(tester, width: width, scale: 1.3);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('12 months'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the old places of the sharing lead to the settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        isAuthenticatedProvider.overrideWithValue(true),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    Future<String> lands(String at) async {
      final matches = await router.routeInformationParser
          .parseRouteInformationWithDependencies(
            RouteInformation(uri: Uri.parse(at)),
            context,
          );
      return matches.uri.toString();
    }

    for (final old in [
      '/friends/profile',
      '/friends?tab=profile',
      '/settings/listen-together',
      '/settings?tab=integrations',
      '/profile?tab=sharing',
    ]) {
      expect(await lands(old), SharingPage.location, reason: old);
    }
    expect(await lands('/friends?tab=requests'), '/friends?tab=requests');
    expect(await lands('/profile'), '/profile');
  });
}
