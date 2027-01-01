import 'dart:async';

// The shell opening and closing the player over the pages — by a tap, a
// drag, the keyboard, Esc and Android's back — and its playback keys, in
// the real AppNavigation over trivial pages.

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/app_navigation.dart';
import 'package:flumael/navigation/back_follow.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/pane_size.dart';
import 'package:flumael/navigation/router.dart' show branchNavigatorKeys;
import 'package:flumael/navigation/shell_keys.dart';
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/navigation/widgets/player_frame.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/navigation/widgets/sidebar.dart';
import 'package:flumael/navigation/widgets/sidebar_rail.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/providers/replaced_queue.dart';
import 'package:flumael/player/widgets/player/cover_flight.dart';
import 'package:flumael/player/widgets/player/open_player.dart';
import 'package:flumael/player/widgets/player/phone_player.dart';
import 'package:flumael/player/widgets/player/player_column.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_queue.dart';
import 'package:flumael/player/widgets/player/player_rail.dart';
import 'package:flumael/player/widgets/player/player_strip.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/track_travel.dart';
import 'package:flumael/shared/providers/app_notifications.dart'
    show notificationBackendProvider;
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_button.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/track_info/track_info_view.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/providers/library_place.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../friends/friend_fakes.dart' show FakeFriends;
import '../helpers/memory_database.dart';
import '../helpers/real_fonts.dart';
import '../helpers/turned_round.dart';
import '../notifications/notifications_test.dart' show FakeBackend;
import '../player/player_harness.dart';

class _Servers extends MusicServiceController {
  @override
  Future<MusicServiceControllerState> build() async =>
      const MusicServiceControllerState();
  @override
  MusicService? get service => null;
}

const _narrow = Size(390, 844);
const _wide = Size(1280, 800);

Future<PlayerHarness> _pump(
  WidgetTester tester, {
  Size size = _narrow,
  bool reduceMotion = false,
  bool nothingPlaying = false,
  TextDirection direction = TextDirection.ltr,
}) async {
  setWindow(tester, size);
  final queue = [track('1'), track('2')];
  final h = await playerContainer(
    tester,
    current: nothingPlaying ? null : queue[0],
    queue: nothingPlaying ? const [] : queue,
    overrides: [
      localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
      notificationBackendProvider.overrideWithValue(FakeBackend()),
      friendsControllerProvider.overrideWith(FakeFriends.new),
      musicServiceControllerProvider.overrideWith(_Servers.new),
      isAuthenticatedProvider.overrideWithValue(false),
    ],
  );
  final router = GoRouter(
    initialLocation: '/0',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppNavigation(navigationShell: shell),
        branches: [
          for (final (i, key) in branchNavigatorKeys.indexed)
            StatefulShellBranch(
              navigatorKey: key,
              routes: [
                GoRoute(
                  path: '/$i',
                  builder: (_, _) => Center(
                    child: TextButton(onPressed: () {}, child: Text('page $i')),
                  ),
                ),
              ],
            ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: h.container,
      child: MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: Directionality(textDirection: direction, child: child!),
        ),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return h;
}

/// Which part of the window has the keyboard.
String? _part() {
  for (final node in FocusManager.instance.primaryFocus!.ancestors) {
    if (node.debugLabel case final label? when label.endsWith(' pane')) {
      return label;
    }
  }
  return null;
}

/// A page of rows to its [PageEnd], over the section's own.
Future<void> _pushLongPage(WidgetTester tester) async {
  branchNavigatorKeys[0].currentState!.push(
    FlumaelPageRoute<void>.page(
      CustomScrollView(
        slivers: [
          SliverList.builder(
            itemCount: 40,
            itemBuilder: (_, i) => SizedBox(
              height: 56,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text('Row $i'),
              ),
            ),
          ),
          const PageEnd(),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final _openPlayer = find.byType(OpenPlayer);

/// The player's coloured field.
Rect _field(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.byType(PlayerFrame),
        matching: find.byType(RepaintBoundary),
      )
      .first,
);

void _expectOpen(WidgetTester tester) {
  expect(_openPlayer, findsOneWidget);
  expect(_field(tester), Offset.zero & tester.view.physicalSize);
  expect(find.byTooltip('Close player').hitTestable(), findsOneWidget);
}

void _expectClosed(WidgetTester tester) => expect(_openPlayer, findsNothing);

bool _focusIsIn(Finder within) {
  final focused = FocusManager.instance.primaryFocus!.context!.widget;
  return find
      .descendant(of: within, matching: find.byWidget(focused))
      .evaluate()
      .isNotEmpty;
}

void main() {
  setUpAll(loadRealFonts);

  for (final size in [_wide, _narrow]) {
    testWidgets('at $size F6 goes from one part of the window to the next, '
        'and finds its place again', (tester) async {
      await _pump(tester, size: size);
      Future<void> f6({bool back = false}) async {
        if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.f6);
        if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
      }

      final page = Focus.of(tester.element(find.text('page 0')));
      page.requestFocus();
      await tester.pump();
      await f6();
      expect(_part(), 'player pane');
      // Somewhere else in the player.
      FocusManager.instance.primaryFocus!.nextFocus();
      await tester.pump();
      final there = FocusManager.instance.primaryFocus;
      expect(_part(), 'player pane');
      await f6();
      expect(_part(), 'sidebar pane');
      await f6();
      expect(FocusManager.instance.primaryFocus, page);
      await f6();
      expect(FocusManager.instance.primaryFocus, there);
      await f6(back: true);
      expect(FocusManager.instance.primaryFocus, page);

      // A page gone, or under another, is not gone back to.
      await _pushLongPage(tester);
      await f6();
      await f6(back: true);
      expect(FocusManager.instance.primaryFocus, isNot(page));
      await unmount(tester);
    });
  }

  group('on a phone', () {
    testWidgets('the player and the sections draw in together', (tester) async {
      await _pump(tester);
      await _pushLongPage(tester);
      Rect player() => tester.getRect(find.byType(PlayerStrip));
      Rect dock() => tester.getRect(
        // What is painted, under the scale.
        find
            .descendant(
              of: find.byType(PhoneDock),
              matching: find.byType(LayoutBuilder),
            )
            .first,
      );
      final before = player();
      expect(before.width, dock().width);

      await tester.drag(find.text('Row 5'), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(player().width, moreOrLessEquals(before.width * 0.86));
      expect(player().width, moreOrLessEquals(dock().width));
      expect(player().left, moreOrLessEquals(dock().left));
      expect(dock().top - player().bottom, moreOrLessEquals(8 * 0.86));

      // Open, it is the whole window; closed, it is as it was.
      await tester.tapAt(player().centerLeft + const Offset(90, 0));
      await tester.pumpAndSettle();
      expect(_field(tester), Offset.zero & _narrow);
    });

    testWidgets('a tap on the strip opens it, its button closes it', (
      tester,
    ) async {
      await _pump(tester);
      _expectClosed(tester);
      await tester.tap(find.text('Song 1'));
      await tester.pumpAndSettle();
      _expectOpen(tester);
      await tester.tap(find.byTooltip('Close player'));
      await tester.pumpAndSettle();
      _expectClosed(tester);
      await unmount(tester);
    });

    testWidgets('a pull up follows the finger and opens it; down closes it', (
      tester,
    ) async {
      await _pump(tester);
      final rest = _field(tester).top;
      final g = await tester.startGesture(
        tester.getCenter(find.text('Song 1')),
      );
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(_field(tester).top, closeTo(rest - 200, 25));
      await g.up();
      await tester.pumpAndSettle();
      _expectOpen(tester);

      await tester.drag(find.text('Song 1').last, const Offset(0, 80));
      await tester.pumpAndSettle();
      _expectClosed(tester);
      await unmount(tester);
    });

    testWidgets('open, the page under it is not drawn, and is again as it '
        'starts to go', (tester) async {
      await _pump(tester);
      final page = tester.renderObject<RenderRepaintBoundary>(
        find
            .ancestor(
              of: find.text('page 0', skipOffstage: false),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      bool inSight() {
        Layer? at = page.debugLayer;
        while (at?.parent != null) {
          at = at!.parent;
        }
        return at == tester.binding.renderViews.first.debugLayer;
      }

      expect(inSight(), isTrue);
      await tester.tap(find.text('Song 1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(inSight(), isTrue, reason: 'seen round it on the way');
      await tester.pumpAndSettle();
      expect(inSight(), isFalse);

      await tester.tap(find.byTooltip('Close player'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(inSight(), isTrue);
      await tester.pumpAndSettle();
      expect(inSight(), isTrue);
      await unmount(tester);
    });

    testWidgets('it opens with nothing playing too', (tester) async {
      await _pump(tester, nothingPlaying: true);
      await tester.tap(find.byType(PlayerStrip));
      await tester.pumpAndSettle();
      _expectOpen(tester);
      await unmount(tester);
    });
  });

  testWidgets('a queue made by hand that Play replaced is said once, and Undo '
      'puts it back', (tester) async {
    final h = await _pump(tester);
    h.container
        .read(replacedQueueProvider.notifier)
        .say(
          ReplacedQueue(
            tracks: [track('8'), track('9')],
            index: 0,
            position: Duration.zero,
            startOrder: null,
            shuffle: false,
            playing: true,
            source: null,
          ),
        );
    await tester.pumpAndSettle();
    expect(find.text('Your queue was replaced'), findsOneWidget);
    expect(h.container.read(replacedQueueProvider), isNull);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(h.player.calls, ['put back']);
    await unmount(tester);
  });

  testWidgets('in a wide window the column shows the page asked for itself', (
    tester,
  ) async {
    await _pump(tester, size: _wide);
    await tester.tap(find.byTooltip('Queue'));
    await tester.pumpAndSettle();
    _expectClosed(tester);
    expect(find.byType(PlayerQueue), findsOneWidget);
    // Large, it opens on the same page.
    await tester.tap(find.byTooltip('Open player'));
    await tester.pumpAndSettle();
    _expectOpen(tester);
    await tester.tap(find.byTooltip('Close player'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Queue'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerQueue), findsNothing);
    await unmount(tester);
  });

  group('the two columns of a wide window', () {
    Finder edge(String name) => find.byKey(ValueKey('$name edge'));
    double page(WidgetTester tester) =>
        MediaQuery.sizeOf(tester.element(find.text('page 0'))).width;

    testWidgets('are dragged by their edges, and leave the page its room', (
      tester,
    ) async {
      await _pump(tester, size: _wide);
      final before = _field(tester);
      final sidebar = tester.getSize(find.byType(Sidebar)).width;
      await tester.drag(edge('sidebar'), const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(Sidebar)).width,
        greaterThan(sidebar + 20),
      );
      await tester.drag(edge('player'), const Offset(-900, 0));
      await tester.pumpAndSettle();
      expect(_field(tester).width, greaterThan(before.width));
      expect(page(tester), greaterThanOrEqualTo(400));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets("the player's tools are as tall open as folded", (
      tester,
    ) async {
      await _pump(tester, size: _wide);
      Size sizeOf(String name) => tester.getSize(
        find.ancestor(
          of: find.byTooltip(name),
          matching: find.byType(DockPlace),
        ),
      );
      for (final name in ['Lyrics', 'Queue']) {
        expect(sizeOf(name).height, DockPill.place, reason: name);
      }
      // The page shown is the long one, and the way back from it.
      await tester.tap(find.byTooltip('Queue'));
      await tester.pumpAndSettle();
      expect(sizeOf('Queue').width, DockPill.place + 28);
      expect(sizeOf('Queue').width, greaterThan(sizeOf('Lyrics').width * 1.5));
      await tester.tap(find.byTooltip('Queue'));
      await tester.pumpAndSettle();
      expect(sizeOf('Queue').width, sizeOf('Lyrics').width);

      await tester.drag(edge('player'), const Offset(400, 0));
      await tester.pumpAndSettle();
      for (final name in ['Lyrics', 'Queue']) {
        expect(sizeOf(name), const Size.square(DockPill.place), reason: name);
      }
      await unmount(tester);
    });

    testWidgets('fold to a rail by their edge, and open again', (tester) async {
      await _pump(tester, size: _wide);
      final before = page(tester);
      await tester.drag(edge('sidebar'), const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(find.byType(Sidebar), findsNothing);
      expect(tester.getSize(find.byType(SidebarRail)).width, 80);
      expect(find.byType(SectionGlyph), findsNWidgets(4));

      await tester.drag(edge('player'), const Offset(400, 0));
      await tester.pumpAndSettle();
      expect(find.byType(PlayerColumn), findsNothing);
      expect(_field(tester).width, 72);
      expect(page(tester), greaterThan(before + 300));

      // One of its pages opens the column on it.
      await tester.tap(find.byTooltip('Queue'));
      await tester.pumpAndSettle();
      expect(find.byType(PlayerRail), findsNothing);
      expect(find.byType(PlayerQueue), findsOneWidget);
      await tester.drag(edge('sidebar'), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.byType(Sidebar), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('the details are a page of the column, from its place and from '
        "a song's menu", (tester) async {
      await _pump(tester, size: _wide);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(PlayerColumn)),
      );
      await tester.tap(find.byTooltip(l10n.playerInfo));
      await tester.pumpAndSettle();
      expect(find.byType(TrackInfoView), findsOneWidget);
      expect(find.byTooltip(l10n.commonClose), findsNothing);
      await tester.tap(find.byTooltip(l10n.playerInfo));
      await tester.pumpAndSettle();
      expect(find.byType(TrackInfoView), findsNothing);

      // They have a button of their own beside the player's ⋯.
      await tester.tap(find.byType(PlayingMenu).hitTestable().first);
      await tester.pumpAndSettle();
      expect(find.text(l10n.menuViewDetails), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      branchNavigatorKeys[0].currentState!.push(
        FlumaelPageRoute<void>.page(
          Center(child: EntityMenuButton(entity: track('3').track)),
        ),
      );
      await tester.pumpAndSettle();
      final row = find.byWidgetPredicate(
        (w) => w is EntityMenuButton && w.entity.id == track('3').track.id,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.menuViewDetails));
      await tester.pumpAndSettle();
      expect(find.byType(FlumaelSheetBody), findsNothing);
      expect(
        find.descendant(
          of: find.byType(PlayerColumn),
          matching: find.byType(TrackInfoView),
        ),
        findsOneWidget,
      );
      await unmount(tester);
    });

    for (final height in [600.0, 800.0, 1200.0]) {
      testWidgets('nothing overflows in the rails, $height tall', (
        tester,
      ) async {
        await _pump(tester, size: Size(1280, height));
        await tester.drag(edge('sidebar'), const Offset(-400, 0));
        await tester.drag(edge('player'), const Offset(400, 0));
        await tester.pumpAndSettle();
        expect(find.byType(PlayerRail), findsOneWidget);
        // Shuffle and repeat stand round the transport where there is room.
        final modes = height > 700 ? findsOneWidget : findsNothing;
        expect(find.byType(ShuffleButton), modes);
        expect(find.byType(RepeatButton), modes);
        if (height > 700) {
          final skips = find.byType(SkipButton);
          expect(
            tester.getRect(find.byType(ShuffleButton)).bottom,
            lessThan(tester.getRect(skips.first).top),
          );
          expect(
            tester.getRect(find.byType(RepeatButton)).top,
            greaterThan(tester.getRect(skips.last).bottom),
          );
          expect(
            tester.getSize(find.byType(ShuffleButton)),
            const Size.square(FlumaelTokens.controlM),
          );
        }
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }
  });

  for (final size in const [
    Size(1040, 700),
    Size(1280, 800),
    Size(1920, 1080),
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets(
        'its mark opens it, its button closes it, at $size and ${scale}x',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await _pump(tester, size: size);
          // In the cover's corner, as far from its two edges.
          final cover = tester.getRect(find.byType(PlayingCover).first);
          final mark = tester.getRect(find.byTooltip('Open player'));
          expect(cover.right - mark.right, closeTo(mark.top - cover.top, 0.5));
          await tester.tap(find.byTooltip('Open player'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Close player'));
          await tester.pumpAndSettle();
          _expectClosed(tester);
          await unmount(tester);
        },
      );
    }
  }

  group("a phone's dock", () {
    Finder dock(String name) => find.descendant(
      of: find.byType(PhoneDock),
      matching: find.byTooltip(name),
    );
    final search = find.descendant(
      of: find.byType(PhoneDock),
      matching: find.byTooltip('Search'),
    );

    testWidgets('the four places in a pill under the player, and the '
        'search in a circle beside it', (tester) async {
      await _pump(tester);
      expect(_field(tester), const Rect.fromLTWH(16, 692, 358, 64));
      expect(
        tester.getRect(find.byType(PhoneDock)),
        const Rect.fromLTWH(16, 764, 358, 56),
      );
      expect(
        tester.getRect(
          find.ancestor(of: search, matching: find.byType(DockAlone)),
        ),
        const Rect.fromLTWH(318, 764, 56, 56),
      );
      for (final name in ['Library', 'Downloads', 'Friends', 'Home']) {
        await tester.tap(dock(name));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Search'), findsOneWidget, reason: name);
        expect(search.hitTestable(), findsOneWidget, reason: name);
      }
      await unmount(tester);
    });

    testWidgets('its pill goes over the places between, and nothing jumps', (
      tester,
    ) async {
      Rect at(String name) => tester.getRect(
        find.ancestor(of: dock(name), matching: find.byType(DockPlace)),
      );
      const names = ['Home', 'Library', 'Downloads', 'Friends'];
      for (final size in [
        _narrow,
        const Size(360, 780),
        const Size(520, 900),
      ]) {
        await _pump(tester, size: size);
        for (final from in ['Home', 'Friends', 'Library']) {
          final why = '$size, from $from';
          await tester.tap(dock(from));
          await tester.pumpAndSettle();
          await tester.tap(dock('Downloads'));
          await tester.pump();
          var before = [for (final name in names) at(name).center.dx];
          for (var i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 8));
            for (var n = 1; n < names.length; n++) {
              expect(
                at(names[n]).left - at(names[n - 1]).right,
                greaterThan(5.9),
                reason: why,
              );
            }
            final now = [for (final name in names) at(name).center.dx];
            for (var n = 0; n < names.length; n++) {
              expect((now[n] - before[n]).abs(), lessThan(14), reason: why);
            }
            before = now;
          }
          await tester.pumpAndSettle();
          expect(
            at('Downloads').width,
            greaterThan(at('Home').width * 1.5),
            reason: why,
          );
        }
        await unmount(tester);
      }
    });

    testWidgets('its pill dragged to another section opens it', (tester) async {
      await _pump(tester);
      final sections = find.byType(PhoneDock);
      expect(tester.widget<PhoneDock>(sections).section, ShellSection.home);
      await tester.timedDragFrom(
        tester.getCenter(dock('Home')),
        Offset(
          tester.getCenter(dock('Downloads')).dx -
              tester.getCenter(dock('Home')).dx,
          0,
        ),
        const Duration(milliseconds: 400),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<PhoneDock>(sections).section,
        ShellSection.downloads,
      );
      await unmount(tester);
    });

    Rect rect(WidgetTester tester, Finder f) => tester.getRect(f);
    final back = find.byTooltip('Back');

    testWidgets('its search becomes the field, and the section the way back', (
      tester,
    ) async {
      await _pump(tester);
      final bar = rect(tester, find.byType(PhoneDock));
      final glyph = find.descendant(
        of: find.byType(PhoneDock),
        matching: find.byIcon(AppIcons.search),
      );
      final from = tester.getCenter(glyph);
      await tester.tap(search);
      await tester.pumpAndSettle();
      expect(rect(tester, find.byType(PhoneDock)), bar);
      // As far from the field's start as it was from the circle's.
      expect(tester.getCenter(glyph).dx, bar.left + 56 + PhoneDock.gap + 28);
      expect(tester.getCenter(glyph).dy, from.dy);
      // The page first: the keyboard and the × come with a second press.
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.focusNode!.hasFocus, isFalse);
      expect(find.byTooltip('Clear'), findsNothing);
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(field.focusNode!.hasFocus, isTrue);
      expect(
        tester.getCenter(find.byTooltip('Clear')).dx,
        closeTo(bar.right - 28, 6),
      );
      expect(rect(tester, back).center.dx, bar.left + 28);
      expect(rect(tester, back).size, const Size.square(DockPill.place));
      expect(dock('Library').hitTestable(), findsNothing);

      await tester.tap(back);
      await tester.pump();
      expect(field.focusNode!.hasFocus, isFalse, reason: 'at once');
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.text('page 0').hitTestable(), findsOneWidget);
      expect(tester.getCenter(glyph), from);
      // The shell still hears its keys.
      expect(
        FocusManager.instance.primaryFocus!.context!
            .findAncestorWidgetOfExactType<ShellKeys>(),
        isNotNull,
      );
      await unmount(tester);
    });

    testWidgets("the search rides over its own keyboard, and the player's "
        'pill gives it the room', (tester) async {
      await _pump(tester);
      final bar = rect(tester, find.byType(PhoneDock));
      final pill = _field(tester);
      final docked = find.byType(PlayerStrip);
      await tester.tap(search);
      await tester.pumpAndSettle();
      expect(rect(tester, find.byType(PhoneDock)), bar);
      expect(docked.hitTestable(), findsOneWidget);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(
        rect(tester, find.byType(PhoneDock)).bottom,
        _narrow.height - 300 - PhoneDock.gap,
      );
      expect(docked.hitTestable(), findsNothing);

      // Put away, the search stays open and all is back in its place.
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(rect(tester, find.byType(PhoneDock)), bar);
      expect(_field(tester), pill);
      expect(docked.hitTestable(), findsOneWidget);

      // Closed with the keyboard still up, it goes down with it.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pump();
      expect(rect(tester, find.byType(PhoneDock)).bottom, lessThan(bar.bottom));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(rect(tester, find.byType(PhoneDock)), bar);
      await unmount(tester);
    });

    testWidgets("the system's back closes the search, not the page under it", (
      tester,
    ) async {
      await _pump(tester);
      await _pushLongPage(tester);
      await tester.tap(search);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Row 0'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('with less motion the field is there at once', (tester) async {
      await _pump(tester, reduceMotion: true);
      final bar = rect(tester, find.byType(PhoneDock));
      await tester.tap(search);
      await tester.pump();
      expect(rect(tester, back).center.dx, bar.left + 28);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(
        tester.getCenter(find.byTooltip('Clear')).dx,
        closeTo(bar.right - 28, 6),
      );
      await unmount(tester);
    });

    testWidgets('a screen reader has the way back, the field and its ×, and '
        'no section', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      expect(find.bySemanticsLabel('Search'), findsOneWidget);
      await tester.tap(search);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      final heard = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if ('${node.label}${node.tooltip}' case final name
              when name.isNotEmpty)
            name,
      ];
      printOnFailure('$heard');
      final at = heard.indexOf('Back');
      expect(at, isNonNegative);
      expect(heard.sublist(at).take(3), ['Back', 'Search', 'Clear']);
      expect(heard, isNot(contains('Library')));
      await unmount(tester);
      handle.dispose();
    });

    testWidgets('right to left it is its own mirror', (tester) async {
      await _pump(tester, direction: TextDirection.rtl);
      final bar = rect(tester, find.byType(PhoneDock));
      expect(
        tester.getCenter(dock('Home')).dx,
        greaterThan(tester.getCenter(dock('Library')).dx),
      );
      expect(tester.getCenter(search).dx, bar.left + 28);
      await tester.tap(search);
      await tester.pumpAndSettle();
      expect(rect(tester, back).center.dx, bar.right - 28);
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byTooltip('Clear')).dx,
        closeTo(bar.left + 28, 6),
      );
      final field = rect(tester, find.byType(TextField));
      expect(field.right, closeTo(bar.right - 56 - 8 - 52, 0.1));
      await unmount(tester);
    });

    testWidgets("the Library's sections come out of its glyph, held", (
      tester,
    ) async {
      await _pump(tester);
      await tester.longPress(dock('Library'));
      await tester.pumpAndSettle();
      for (final name in ['Albums', 'Artists', 'Songs', 'Genres']) {
        expect(find.text(name).hitTestable(), findsOneWidget, reason: name);
      }
      await tester.tap(find.text('Genres'));
      await tester.pumpAndSettle();
      expect(find.text('page 1'), findsOneWidget);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(PhoneDock)),
        ).read(libraryTabProvider),
        3,
      );
      await unmount(tester);
    });

    for (final (size, safe) in [
      (_narrow, 0.0),
      (_narrow, 48.0),
      (const Size(900, 800), 0.0),
    ]) {
      testWidgets('a page at $size, $safe of the system, ends over it', (
        tester,
      ) async {
        tester.view.viewPadding = FakeViewPadding(bottom: safe);
        tester.view.padding = FakeViewPadding(bottom: safe);
        await _pump(tester, size: size);
        final field = _field(tester);
        final sections = tester.getRect(find.byType(PhoneDock));
        expect(size.height - sections.bottom, safe == 0 ? 24 : safe);
        expect(field.width, lessThanOrEqualTo(560));
        expect(field.center.dx, closeTo(size.width / 2, 0.1));

        final page = MediaQuery.of(tester.element(find.text('page 0')));
        expect(page.size, size);
        expect(page.padding.bottom, size.height - field.top);
        await _pushLongPage(tester);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -9e3));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.text('Row 39')).bottom,
          closeTo(field.top - PageEnd.height, 0.5),
        );
        await unmount(tester);
      });
    }

    testWidgets('the keyboard comes over it, and the page still ends in '
        'sight', (tester) async {
      await _pump(tester);
      await _pushLongPage(tester);
      final rest = _field(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(_field(tester), rest);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -9e3));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Row 39')).bottom,
        closeTo(_narrow.height - 300 - PageEnd.height, 0.5),
      );
      await unmount(tester);
    });

    testWidgets('it draws in while the page is read down', (tester) async {
      await _pump(tester);
      await _pushLongPage(tester);
      double width() => tester.getRect(dock('Home')).width;
      final whole = width();
      final page = find.byType(CustomScrollView);
      await tester.drag(page, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(width(), lessThan(whole));
      await tester.drag(page, const Offset(0, 100));
      await tester.pumpAndSettle();
      expect(width(), whole);
      await unmount(tester);
    });

    testWidgets('a message stands over it', (tester) async {
      await _pump(tester);
      ScaffoldMessenger.of(
        tester.element(find.text('page 0')),
      ).showSnackBar(const SnackBar(content: Text('Added')));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Added')).bottom,
        lessThan(_field(tester).top - 8),
      );
      await unmount(tester);
    });

    testWidgets('the newest message takes the place of the one before', (
      tester,
    ) async {
      await _pump(tester);
      final messenger = ScaffoldMessenger.of(
        tester.element(find.text('page 0')),
      );
      var undone = 0;
      showAppMessage(messenger, 'First');
      await tester.pump(const Duration(milliseconds: 500));
      showAppMessage(messenger, 'Second', onUndo: () => undone++);
      await tester.pumpAndSettle();
      expect(find.text('First'), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(undone, 1);
      // One with a button leaves by itself too.
      showAppMessage(messenger, 'Third', onUndo: () {});
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text('Third'), findsNothing);
      await unmount(tester);
    });

    /// Whether the message is seen: its words, and the ground under them.
    double seen(WidgetTester tester) {
      final words = tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.text('Added'),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      final ground = Theme.of(
        tester.element(find.byType(SnackBar)),
      ).snackBarTheme.backgroundColor!.a;
      expect(ground, moreOrLessEquals(words, epsilon: 0.01));
      return words;
    }

    double foot(WidgetTester tester) =>
        tester.getRect(find.text('Added')).bottom;
    const frame = Duration(milliseconds: 16);

    for (final size in [_narrow, _wide]) {
      testWidgets('a message never jumps as the player opens and closes, at '
          '${size.width}', (tester) async {
        await _pump(tester, size: size);
        var undone = 0;
        showAppMessage(
          ScaffoldMessenger.of(tester.element(find.text('page 0'))),
          'Added',
          onUndo: () => undone++,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(seen(tester), 1);
        final docked = foot(tester);

        /// The places it was seen at, until it rests.
        Future<Set<double>> places() async {
          final at = <double>{};
          var hidden = false;
          for (var i = 0; i < 75; i++) {
            await tester.pump(frame);
            final s = seen(tester);
            hidden |= s == 0;
            if (s > 0) at.add(foot(tester).roundToDouble());
          }
          expect(hidden, isTrue);
          expect(seen(tester), 1);
          return at;
        }

        await tester.tap(
          size == _wide ? find.byTooltip('Open player') : find.text('Song 1'),
        );
        await tester.pump();
        expect(foot(tester), docked);
        final there = await places();
        final open = foot(tester);
        expect(open, isNot(docked));
        expect(there, {docked.roundToDouble(), open.roundToDouble()});

        await tester.tap(find.byTooltip('Close player'));
        await tester.pump();
        expect(await places(), there);
        expect(foot(tester), docked);
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(undone, 1);
        await unmount(tester);
      });
    }

    testWidgets('a message goes and comes back with the finger, and leaves '
        'in its time', (tester) async {
      await _pump(tester);
      showAppMessage(
        ScaffoldMessenger.of(tester.element(find.text('page 0'))),
        'Added',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final docked = foot(tester);
      final g = await tester.startGesture(_field(tester).center);
      await g.moveBy(const Offset(0, -30));
      await g.moveBy(const Offset(0, -100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(seen(tester), inExclusiveRange(0, 1));
      expect(foot(tester), docked);
      await tester.pump(const Duration(milliseconds: 200));
      expect(seen(tester), 0);
      // Thought better of: it is back where it was.
      await g.moveBy(const Offset(0, 130));
      await tester.pump(const Duration(milliseconds: 200));
      await g.up();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 200));
      _expectClosed(tester);
      expect(seen(tester), 1);
      expect(foot(tester), docked);
      // Four seconds in all, whatever happened meanwhile.
      await tester.pump(const Duration(milliseconds: 2700));
      await tester.pumpAndSettle();
      expect(find.text('Added'), findsNothing);
      await unmount(tester);
    });

    for (final size in [_narrow, _wide]) {
      testWidgets('its fade builds no reader of the theme in the page or the '
          'player, at ${size.width}', (tester) async {
        await _pump(tester, size: size);
        var page = 0;
        branchNavigatorKeys[0].currentState!.push(
          FlumaelPageRoute<void>.page(
            Builder(
              builder: (context) {
                Theme.of(context);
                page++;
                return const Center(child: Text('reader'));
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        showAppMessage(
          ScaffoldMessenger.of(tester.element(find.text('reader'))),
          'Added',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Whoever reads the theme that fades, by where it stands.
        final fading = Theme.of(tester.element(find.byType(SnackBar)));
        Theme own(Finder inside) => tester.widget<Theme>(
          find.ancestor(of: inside, matching: find.byType(Theme)).first,
        );
        final before = own(find.byType(PlayerFrame)).data;
        expect(before, isNot(fading));
        page = 0;
        await tester.tap(
          size == _wide ? find.byTooltip('Open player') : find.text('Song 1'),
        );
        var steps = 0;
        var last = seen(tester);
        for (var i = 0; i < 75; i++) {
          await tester.pump(frame);
          final now = seen(tester);
          if (now != last) steps++;
          last = now;
        }
        expect(steps, greaterThan(8), reason: 'nothing faded');
        expect(page, 0);
        // Equal, it tells none of its readers.
        expect(own(find.byType(PlayerFrame)).data, before);
        await unmount(tester);
      });
    }

    testWidgets('under reduce motion a message is simply there', (
      tester,
    ) async {
      await _pump(tester, reduceMotion: true);
      showAppMessage(
        ScaffoldMessenger.of(tester.element(find.text('page 0'))),
        'Added',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final docked = foot(tester);
      await tester.tap(find.text('Song 1'));
      for (var i = 0; i < 30; i++) {
        await tester.pump(frame);
        expect(seen(tester), 1);
      }
      _expectOpen(tester);
      expect(foot(tester), greaterThan(docked));
      await unmount(tester);
    });

    testWidgets('it fades under the finger as the player opens, and comes '
        'back', (tester) async {
      await _pump(tester);
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .descendant(
                  of: find.byType(PhoneDock),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      final rest = _field(tester);
      final g = await tester.startGesture(rest.center);
      await g.moveBy(const Offset(0, -30));
      await g.moveBy(const Offset(0, -100));
      await tester.pump();
      expect(opacity(), inExclusiveRange(0, 1));
      await g.moveBy(const Offset(0, -400));
      await tester.pump();
      expect(opacity(), 0);
      expect(dock('Library').hitTestable(), findsNothing);
      await g.moveBy(const Offset(0, 540));
      await tester.pump(const Duration(seconds: 1));
      await g.up();
      await tester.pumpAndSettle();
      _expectClosed(tester);
      expect(_field(tester), rest);
      expect(opacity(), 1);
      expect(dock('Library').hitTestable(), findsOneWidget);
      await unmount(tester);
    });

    for (final width in [320.0, 360.0, 412.0]) {
      testWidgets('nothing overflows at $width with large text', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _pump(tester, size: Size(width, 800));
        expect(tester.takeException(), isNull);
        final dockRect = tester.getRect(find.byType(PhoneDock));
        final home = tester.getRect(dock('Home'));
        final library = tester.getRect(dock('Library'));
        final last = tester.getRect(search);
        // The first place is as far from the pill's side as from its
        // top, and the search is a circle at the end.
        expect(home.left - dockRect.left, closeTo(home.top - dockRect.top, .1));
        expect(dockRect.right - last.right, closeTo(0, .1));
        // The one the page is in is long, the others are circles.
        expect(home.height, DockPill.place);
        expect(home.width, greaterThan(home.height * 1.35));
        expect(library.width, closeTo(library.height, .1));
        expect(last.size, const Size.square(PhoneDock.bar));
        await unmount(tester);
      });
    }
  });

  testWidgets('a wide window: two panes, and the page knows its own', (
    tester,
  ) async {
    await _pump(tester, size: _wide);
    final player = _field(tester);
    expect(player, const Rect.fromLTRB(920, 8, 1272, 792));
    final page = MediaQuery.of(tester.element(find.text('page 0')));
    expect(page.size, Size(player.left - 8 - Sidebar.width, 784));
    expect(page.padding, EdgeInsets.zero);
    expect(find.byType(PhoneDock), findsNothing);
    await unmount(tester);
  });

  testWidgets('asked for from anywhere, it opens on that page', (tester) async {
    await _pump(tester);
    requestPlayerView(PlayerView.queue);
    await tester.pumpAndSettle();
    expect(find.byType(PlayerQueue).hitTestable(), findsOneWidget);
    expect(_field(tester), Offset.zero & tester.view.physicalSize);
    // The sheet is up: the cover comes back first, with the way out on it.
    await tester.tap(find.text('Song 1').hitTestable().first);
    await tester.pumpAndSettle();
    _expectOpen(tester);
    await unmount(tester);
  });

  group('back', () {
    Future<void> openOverPage(WidgetTester tester) async {
      await _pump(tester);
      branchNavigatorKeys[0].currentState!.push(
        FlumaelPageRoute<void>.page(const Center(child: Text('album'))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Song 1'));
      await tester.pumpAndSettle();
      _expectOpen(tester);
    }

    for (final (name, back) in <(String, Future<void> Function(WidgetTester))>[
      ('Esc', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
      ("Android's back", (t) => t.binding.handlePopRoute()),
    ]) {
      testWidgets('$name closes the player, then the page under it', (
        tester,
      ) async {
        await openOverPage(tester);
        await back(tester);
        await tester.pumpAndSettle();
        _expectClosed(tester);
        expect(find.text('album'), findsOneWidget);
        await back(tester);
        await tester.pumpAndSettle();
        expect(find.text('album'), findsNothing);
        expect(find.text('page 0'), findsOneWidget);
        await unmount(tester);
      });
    }
  });

  group('a page opened from the open player', () {
    Future<void> openFrom(WidgetTester tester, String name) async {
      openPage(
        tester.element(find.byType(PhonePlayer)),
        Center(child: Text(name)),
      );
      await tester.pumpAndSettle();
      _expectClosed(tester);
      expect(find.text(name), findsOneWidget);
    }

    PlayerView view(WidgetTester tester) =>
        tester.widget<PhonePlayer>(find.byType(PhonePlayer)).view;

    for (final on in [PlayerView.cover, PlayerView.queue]) {
      testWidgets('gives it back on ${on.name}, once', (tester) async {
        await _pump(tester);
        requestPlayerView(on);
        await tester.pumpAndSettle();
        await openFrom(tester, 'artist');
        // One further from there is on the way back too.
        openPage(
          tester.element(find.text('artist')),
          const Center(child: Text('album')),
        );
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        _expectClosed(tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(_field(tester), Offset.zero & tester.view.physicalSize);
        expect(view(tester), on);
        expect(find.text('artist', skipOffstage: false), findsNothing);
        if (on != PlayerView.cover) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        _expectClosed(tester);
        await unmount(tester);
      });
    }

    testWidgets(
      'does not once one went elsewhere, or opened the player again',
      (tester) async {
        await _pump(tester);
        requestPlayerView(PlayerView.cover);
        await tester.pumpAndSettle();
        await openFrom(tester, 'artist');
        await tester.tap(find.byTooltip('Library'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Home'));
        await tester.pumpAndSettle();
        expect(find.text('artist'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        _expectClosed(tester);

        requestPlayerView(PlayerView.cover);
        await tester.pumpAndSettle();
        await openFrom(tester, 'album');
        await tester.tap(find.text('Song 1'));
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        _expectClosed(tester);
        expect(find.text('album'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        _expectClosed(tester);
        await unmount(tester);
      },
    );
  });

  group('the name and Play', () {
    for (final view in [PlayerView.cover, PlayerView.queue]) {
      testWidgets('go from the pill to ${view.name} and are never in two '
          'places', (tester) async {
        await _pump(tester);
        // Drawn by the travel alone while it is on its way.
        void one() {
          final travel = tester
              .widget<TravellingTrack>(find.byType(TravellingTrack))
              .travel;
          expect(travel, isA<PlayerTravel>());
          expect(travel.travelling, isTrue);
          final box = tester.renderObject<RenderBox>(
            find.byType(TravellingTrack),
          );
          expect(box.size.isEmpty, isFalse);
        }

        requestPlayerView(view);
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          one();
        }
        // Turned round on its way.
        await tester.binding.handlePopRoute();
        if (view != PlayerView.cover) await tester.binding.handlePopRoute();
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        _expectClosed(tester);
        expect(find.byType(TravellingTrack), findsNothing);
        await unmount(tester);
      });
    }
  });

  group("Android's back gesture", () {
    final android = TargetPlatformVariant.only(TargetPlatform.android);

    Future<void> send(WidgetTester tester, String method, [Object? args]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(method, args),
          ),
          (_) {},
        );
    Map<String, Object?> at(double progress) => {
      'touchOffset': [5.0, 300.0],
      'progress': progress,
      'swipeEdge': 0,
    };
    Future<void> start(WidgetTester tester) =>
        send(tester, 'startBackGesture', at(0));
    Future<void> swipe(WidgetTester tester, {double to = 1}) async {
      for (var i = 1; i <= 10; i++) {
        await send(tester, 'updateBackGestureProgress', at(to * i / 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    double expansion(WidgetTester tester) =>
        tester.widget<PlayerFrame>(find.byType(PlayerFrame)).expansion.value;
    PlayerView view(WidgetTester tester) =>
        tester.widget<OpenPlayer>(_openPlayer).view;

    /// Over a page, so that a gesture it took would show.
    Future<void> open(
      WidgetTester tester, {
      PlayerView on = PlayerView.cover,
      Size size = _narrow,
      bool reduceMotion = false,
    }) async {
      await _pump(tester, size: size, reduceMotion: reduceMotion);
      await _pushLongPage(tester);
      if (size == _narrow) {
        requestPlayerView(on);
      } else {
        await tester.tap(find.byTooltip('Open player'));
      }
      await tester.pumpAndSettle();
      expect(expansion(tester), 1);
    }

    bool pageStays() => branchNavigatorKeys[0].currentState!.canPop();

    for (final size in const [_narrow, _wide]) {
      testWidgets('moves the player and closes it at $size', (tester) async {
        await open(tester, size: size);
        await start(tester);
        await tester.pump();
        expect(_field(tester), Offset.zero & size, reason: 'not yet');
        var last = _field(tester);
        for (final p in [0.2, 0.5, 1.0]) {
          await send(tester, 'updateBackGestureProgress', at(p));
          await tester.pump(const Duration(milliseconds: 16));
          final now = _field(tester);
          expect(now.top, greaterThan(last.top), reason: 'down');
          expect(now.width, lessThan(last.width), reason: 'and in');
          last = now;
        }
        expect(expansion(tester), closeTo(1 - BackFollow.peek, 1e-9));
        expect(_openPlayer, findsOneWidget);

        await send(tester, 'commitBackGesture');
        await tester.pump();
        expect(_field(tester).top, closeTo(last.top, 0.01), reason: 'no jump');
        var e = expansion(tester);
        while (e > 0) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(expansion(tester), lessThanOrEqualTo(e));
          e = expansion(tester);
        }
        await tester.pumpAndSettle();
        _expectClosed(tester);
        expect(pageStays(), isTrue);
        await unmount(tester);
      }, variant: android);
    }

    testWidgets('let go, it leaves with the speed it has', (tester) async {
      Future<double> next({required bool still}) async {
        await open(tester);
        await start(tester);
        await swipe(tester);
        if (still) await tester.pump(const Duration(milliseconds: 100));
        for (var i = 0; still && i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await send(tester, 'commitBackGesture');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        final went = 1 - BackFollow.peek - expansion(tester);
        await tester.pumpAndSettle();
        await unmount(tester);
        return went;
      }

      final moving = await next(still: false);
      final still = await next(still: true);
      expect(moving, greaterThan(still + 0.005));
    }, variant: android);

    testWidgets('taken back, the player returns whole', (tester) async {
      await open(tester);
      await start(tester);
      await swipe(tester, to: 0.7);
      await send(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      _expectOpen(tester);
      expect(pageStays(), isTrue);
      await unmount(tester);
    }, variant: android);

    testWidgets('the cover flies with it', (tester) async {
      await open(tester);
      expect(find.byType(FlyingCover), findsNothing);
      await start(tester);
      await swipe(tester, to: 0.5);
      expect(find.byType(FlyingCover), findsOneWidget);
      await send(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(find.byType(FlyingCover), findsNothing);
      await unmount(tester);
    }, variant: android);

    for (final page in PlayerView.values.where((v) => v != PlayerView.cover)) {
      testWidgets('from ${page.name} the sheet goes first, then the player', (
        tester,
      ) async {
        await open(tester, on: page);
        double rise() => tester
            .widget<TravellingTrack>(find.byType(TravellingTrack))
            .travel
            .way
            .value;
        await start(tester);
        await swipe(tester);
        expect(expansion(tester), 1, reason: 'the player stays');
        expect(rise(), closeTo(1 - BackFollow.peek, 1e-9));
        await send(tester, 'cancelBackGesture');
        await tester.pumpAndSettle();
        expect(view(tester), page);

        await start(tester);
        await swipe(tester, to: 0.4);
        await send(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(view(tester), PlayerView.cover);
        _expectOpen(tester);

        await start(tester);
        await swipe(tester, to: 0.4);
        await send(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        _expectClosed(tester);
        expect(pageStays(), isTrue);

        // With nothing over it the page answers again.
        await start(tester);
        await send(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(pageStays(), isFalse);
        await unmount(tester);
      }, variant: android);
    }

    testWidgets('under reduce motion nothing follows, and it closes at once', (
      tester,
    ) async {
      await open(tester, on: PlayerView.queue, reduceMotion: true);
      await start(tester);
      await swipe(tester);
      await send(tester, 'commitBackGesture');
      await tester.pump();
      expect(view(tester), PlayerView.cover);
      await start(tester);
      await swipe(tester);
      expect(_field(tester), Offset.zero & _narrow);
      await send(tester, 'cancelBackGesture');
      await tester.pump();
      _expectOpen(tester);
      await start(tester);
      await send(tester, 'commitBackGesture');
      await tester.pump();
      await tester.pump(FlumaelMotion.micro);
      await tester.pump();
      _expectClosed(tester);
      await unmount(tester);
    }, variant: android);

    testWidgets('a menu goes first, and nothing moves under it', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byType(PlayingMenu).hitTestable().first);
      await tester.pumpAndSettle();
      expect(AppMenu.isOpen, isTrue);
      await start(tester);
      await swipe(tester);
      expect(expansion(tester), 1);
      await send(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(AppMenu.isOpen, isFalse);
      _expectOpen(tester);
      await unmount(tester);
    }, variant: android);

    testWidgets('a sheet over the player goes first', (tester) async {
      await open(tester);
      unawaited(
        showFlumaelSheet<void>(
          tester.element(find.byType(AppNavigation)),
          builder: (_) => const Text('a question'),
        ),
      );
      await tester.pumpAndSettle();
      await start(tester);
      await swipe(tester);
      expect(expansion(tester), 1);
      await send(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('a question'), findsNothing);
      _expectOpen(tester);
      await unmount(tester);
    }, variant: android);

    testWidgets('while the player opens it takes it from where it is, and the '
        'page under it nothing', (tester) async {
      for (final commits in [true, false]) {
        await _pump(tester);
        await _pushLongPage(tester);
        await tester.tap(find.text('Song 1'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final from = expansion(tester);
        expect(from, inExclusiveRange(0, 0.5));
        final top = _field(tester).top;
        await start(tester);
        await tester.pump();
        expect(_field(tester).top, closeTo(top, 0.01), reason: 'no jump');
        await swipe(tester, to: 0.5);
        expect(expansion(tester), lessThan(from));
        await send(tester, commits ? 'commitBackGesture' : 'cancelBackGesture');
        await tester.pumpAndSettle();
        commits ? _expectClosed(tester) : _expectOpen(tester);
        expect(pageStays(), isTrue);
        await unmount(tester);
      }
    }, variant: android);

    testWidgets('something else that moves the player ends it', (tester) async {
      await open(tester);
      await start(tester);
      await swipe(tester, to: 0.5);
      await tester.tap(find.byTooltip('Close player'));
      await tester.pumpAndSettle();
      _expectClosed(tester);
      await send(tester, 'updateBackGestureProgress', at(1));
      await send(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      _expectClosed(tester);
      expect(pageStays(), isTrue);
      await unmount(tester);
    }, variant: android);

    testWidgets('a press on the back button is a plain back', (tester) async {
      await open(tester, on: PlayerView.lyrics);
      for (final closed in [false, true]) {
        await send(tester, 'startBackGesture', {
          'touchOffset': null,
          'progress': 0.0,
          'swipeEdge': 0,
        });
        await send(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        closed ? _expectClosed(tester) : _expectOpen(tester);
      }
      expect(pageStays(), isTrue);
      await unmount(tester);
    }, variant: android);

    testWidgets('the system is told that back is ours, page or player', (
      tester,
    ) async {
      final told = <bool>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
            told.add(call.arguments as bool);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _pump(tester);
      await tester.tap(find.text('Song 1'));
      await tester.pump();
      await tester.pump();
      expect(told.last, isTrue, reason: 'nothing to pop, and it opens');
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(told.last, isFalse, reason: 'the first page: the app is left');

      await _pushLongPage(tester);
      expect(told.last, isTrue);
      await tester.tap(find.text('Song 1'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(told.last, isTrue, reason: 'the page can still go back');

      // The page goes from under the open player.
      await tester.tap(find.text('Song 1'));
      await tester.pumpAndSettle();
      branchNavigatorKeys[0].currentState!.popUntil((r) => r.isFirst);
      await tester.pumpAndSettle();
      expect(told.last, isTrue, reason: 'the player can');
      await unmount(tester);
    }, variant: android);
  });

  for (final (name, back) in <(String, Future<void> Function(WidgetTester))>[
    ('Esc', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
    ("the system's back", (t) => t.binding.handlePopRoute()),
  ]) {
    testWidgets('$name lowers the sheet before the player, and closes a menu '
        'before both', (tester) async {
      await _pump(tester);
      requestPlayerView(PlayerView.info);
      await tester.pumpAndSettle();
      await back(tester);
      await tester.pumpAndSettle();
      expect(tester.widget<OpenPlayer>(_openPlayer).view, PlayerView.cover);
      _expectOpen(tester);
      await tester.tap(find.byType(PlayingMenu).hitTestable().first);
      await tester.pumpAndSettle();
      await back(tester);
      await tester.pumpAndSettle();
      expect(AppMenu.isOpen, isFalse);
      _expectOpen(tester);
      await back(tester);
      await tester.pumpAndSettle();
      _expectClosed(tester);
      await unmount(tester);
    });
  }

  group('the keyboard', () {
    testWidgets('opened with Enter, the focus goes in and comes back', (
      tester,
    ) async {
      await _pump(tester);
      final strip = find.descendant(
        of: find.byType(PlayerStrip),
        matching: find.text('Song 1'),
      );
      FocusNode focusOfStrip() =>
          FocusManager.instance.rootScope.descendants.firstWhere(
            (n) =>
                n.canRequestFocus &&
                !n.skipTraversal &&
                n.context != null &&
                n.context!.findAncestorWidgetOfExactType<PlayerStrip>() !=
                    null &&
                n.rect.contains(tester.getCenter(strip)),
          );
      focusOfStrip().requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      _expectOpen(tester);
      expect(_focusIsIn(_openPlayer), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      _expectClosed(tester);
      expect(focusOfStrip().hasPrimaryFocus, isTrue);
      await unmount(tester);
    });

    testWidgets('Tab stays in the open player', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('Song 1'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      for (var i = 0; i < 25; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_focusIsIn(_openPlayer), isTrue, reason: 'Tab $i');
      }
      await unmount(tester);
    });

    testWidgets('Space plays and pauses', (tester) async {
      final h = await _pump(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      h.player.publish(playing);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(h.player.calls, ['play', 'pause']);
      await unmount(tester);
    });

    for (final size in [_wide, _narrow]) {
      testWidgets('Shift+arrows seek ten seconds, never past the ends, '
          '${size.width.round()} wide', (tester) async {
        final h = await _pump(tester, size: size);
        Future<void> seek(LogicalKeyboardKey key, int from) async {
          h.position.value = Duration(seconds: from);
          await tester.pump();
          await tester.pump();
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(key);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        }

        await seek(LogicalKeyboardKey.arrowRight, 50);
        await seek(LogicalKeyboardKey.arrowLeft, 50);
        await seek(LogicalKeyboardKey.arrowLeft, 4);
        await seek(LogicalKeyboardKey.arrowRight, 195);
        expect(h.player.calls, ['seek 60', 'seek 40', 'seek 0', 'seek 200']);
        await unmount(tester);
      });
    }
  });

  testWidgets('a screen reader reaches only what is in front', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    expect(find.semantics.byLabel('page 0'), findsOne);
    await tester.tap(find.text('Song 1'));
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('page 0'), findsNothing);
    expect(find.semantics.byLabel('Library'), findsNothing);
    await tester.tap(find.byTooltip('Close player'));
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('page 0'), findsOne);
    handle.dispose();
    await unmount(tester);
  });

  testWidgets('it opens and closes by coming to rest, never past its place', (
    tester,
  ) async {
    await _pump(tester);
    final docked = _field(tester).top;
    const frame = Duration(milliseconds: 4);
    for (final opens in [true, false]) {
      await tester.tap(
        opens ? find.text('Song 1') : find.byTooltip('Close player'),
      );
      await tester.pump();
      double left() => (_field(tester).top - (opens ? 0 : docked)).abs();
      var last = left();
      final way = last;
      var speed = 0.0;
      double? most;
      var ms = 0;
      while (tester.hasRunningAnimations && ms < 1200) {
        await tester.pump(frame);
        ms += 4;
        final now = left();
        expect(now, lessThanOrEqualTo(last + 0.01), reason: 'no bounce');
        if (now > 0) speed = (last - now) / 0.004;
        if (now < way * 0.1) most ??= ms / 1000;
        last = now;
        if (now == 0) break;
      }
      expect(most, inInclusiveRange(0.2, 0.25));
      expect(speed, lessThan(30), reason: 'pixels a second as it arrives');
      await tester.pumpAndSettle();
    }
    _expectClosed(tester);
    await unmount(tester);
  });

  testWidgets('on its way open it answers, and turns round at its speed', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Song 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(_field(tester).top, greaterThan(1), reason: 'not there yet');
    final close = find.byTooltip('Close player');
    expect(close.hitTestable(), findsOneWidget);
    await expectKeepsItsSpeed(
      tester,
      () => _field(tester).top,
      () => tester.tap(close),
    );
    await tester.pumpAndSettle();
    _expectClosed(tester);
    await unmount(tester);
  });

  testWidgets('a pull brought back leaves it as it was', (tester) async {
    await _pump(tester);
    final g = await tester.startGesture(tester.getCenter(find.text('Song 1')));
    for (final dy in [-60.0, -60.0, -60.0, 30.0, 30.0]) {
      await g.moveBy(Offset(0, dy));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await g.up();
    await tester.pumpAndSettle();
    _expectClosed(tester);
    await unmount(tester);
  });

  for (final reduce in [false, true]) {
    testWidgets('a column called back while it folds '
        '${reduce ? 'is there at once' : 'keeps its speed'}', (tester) async {
      await _pump(tester, size: _wide, reduceMotion: reduce);
      double page() =>
          MediaQuery.sizeOf(tester.element(find.text('page 0'))).width;
      final open = page();
      final size = tester
          .widget<PaneEdge>(find.byKey(const ValueKey('player edge')))
          .size;
      void toggle() => size.toggle(tester.element(find.byType(AppNavigation)));
      toggle();
      await tester.pump();
      if (reduce) {
        final folded = page();
        expect(folded, greaterThan(open));
        toggle();
        await tester.pump();
        expect(page(), open);
      } else {
        await tester.pump(const Duration(milliseconds: 60));
        await expectKeepsItsSpeed(tester, page, () async => toggle());
        while (size.fold > 0) {
          await tester.pump(const Duration(milliseconds: 8));
          expect(page(), greaterThanOrEqualTo(open), reason: 'no bounce');
        }
      }
      await tester.pumpAndSettle();
      expect(page(), open);
      await unmount(tester);
    });
  }

  testWidgets('under reduce motion it opens in one short step', (tester) async {
    await _pump(tester, reduceMotion: true);
    await tester.tap(find.text('Song 1'));
    await tester.pump();
    await tester.pump(FlumaelMotion.micro);
    await tester.pump();
    _expectOpen(tester);
    await unmount(tester);
  });
}
