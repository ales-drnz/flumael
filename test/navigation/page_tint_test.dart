// What a change of the album's colour costs the pages nobody sees, in the
// real AppNavigation and branch container over trivial pages.

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/app_navigation.dart';
import 'package:flumael/navigation/router.dart' show branchNavigatorKeys;
import 'package:flumael/navigation/transitions/flumael_page_route.dart';
import 'package:flumael/navigation/widgets/animated_branch_container.dart';
import 'package:flumael/navigation/widgets/player_frame.dart';
import 'package:flumael/navigation/widgets/sidebar.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/album_tint_provider.dart';
import 'package:flumael/player/widgets/album_tint_scope.dart';
import 'package:flumael/player/widgets/player/player_column.dart';
import 'package:flumael/shared/providers/app_notifications.dart'
    show notificationBackendProvider;
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../friends/friend_fakes.dart' show FakeFriends;
import '../helpers/memory_database.dart';
import '../helpers/rebuilds.dart';
import '../notifications/notifications_test.dart' show FakeBackend;
import '../player/player_harness.dart';

const _teal = Color(0xFF39B8B0);
const _red = Color(0xFFD21F26);

class _Servers extends MusicServiceController {
  @override
  Future<MusicServiceControllerState> build() async =>
      const MusicServiceControllerState();
  @override
  MusicService? get service => null;
}

class _Tint extends AlbumTint {
  @override
  Color? build() => _teal;

  void turn(Color? color) => state = color;
}

/// How often a page was built for its colours, and what it had last.
class _Seen {
  int tokens = 0;
  int theme = 0;
  late Color ground;
  late Color scaffold;
}

class _Page extends StatelessWidget {
  final _Seen seen;

  const _Page(this.seen);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Builder(
        builder: (context) {
          seen.tokens++;
          seen.ground = FlumaelTokens.of(context).ground;
          return const SizedBox();
        },
      ),
      Builder(
        builder: (context) {
          seen.theme++;
          seen.scaffold = Theme.of(context).scaffoldBackgroundColor;
          return const SizedBox();
        },
      ),
    ],
  );
}

void main() {
  late _Tint tint;
  late List<_Seen> pages;
  late GoRouter router;

  Future<void> pump(WidgetTester tester, Size size) async {
    setWindow(tester, size);
    tint = _Tint();
    pages = [for (final _ in branchNavigatorKeys) _Seen()];
    final queue = [track('1'), track('2')];
    final h = await playerContainer(
      tester,
      current: queue[0],
      queue: queue,
      overrides: [
        albumTintProvider.overrideWith(() => tint),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        notificationBackendProvider.overrideWithValue(FakeBackend()),
        friendsControllerProvider.overrideWith(FakeFriends.new),
        musicServiceControllerProvider.overrideWith(_Servers.new),
        isAuthenticatedProvider.overrideWithValue(false),
      ],
    );
    router = GoRouter(
      initialLocation: '/0',
      routes: [
        StatefulShellRoute(
          builder: (_, _, shell) => AppNavigation(navigationShell: shell),
          navigatorContainerBuilder: (_, shell, children) =>
              AnimatedBranchContainer(
                currentIndex: shell.currentIndex,
                children: children,
              ),
          branches: [
            for (final (i, key) in branchNavigatorKeys.indexed)
              StatefulShellBranch(
                navigatorKey: key,
                routes: [
                  GoRoute(
                    path: '/$i',
                    pageBuilder: (_, state) => FlumaelPage<void>(
                      key: state.pageKey,
                      child: _Page(pages[i]),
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
          builder: (context, child) => AlbumTintScope(child: child!),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<Map<Type, int>> turn(WidgetTester tester) => rebuildsDuring(() async {
    tint.turn(_red);
    await tester.pump();
    await tester.pump(AlbumTintScope.rest);
    await pumpFrames(tester, AlbumTintScope.turn * 1.5);
  });

  final red = AlbumTones.of(_red, Brightness.light).$1;

  for (final (name, size, ground) in [
    ('on a phone', const Size(390, 844), red.onPhone.ground),
    ('beside the sidebar', const Size(1280, 800), red.ground),
  ]) {
    testWidgets('$name a page out of sight takes only the last step', (
      tester,
    ) async {
      await pump(tester, size);
      router.go('/1');
      await tester.pumpAndSettle();
      final over = _Seen();
      branchNavigatorKeys[1].currentState!.push(
        FlumaelPageRoute<void>.page(_Page(over)),
      );
      await tester.pumpAndSettle();
      final otherSection = pages[0];
      final covered = pages[1];
      for (final seen in [otherSection, covered, over]) {
        seen.tokens = seen.theme = 0;
      }

      final builds = await turn(tester);

      for (final seen in [otherSection, covered]) {
        expect(seen.tokens, 1);
        expect(seen.theme, 1);
      }
      expect(over.tokens, inInclusiveRange(8, AlbumTintScope.steps));
      for (final seen in [otherSection, covered, over]) {
        expect(seen.ground, ground);
        expect(seen.scaffold, ground);
      }
      // The shell and the player keep out of it.
      expect(builds[AppNavigation], isNull);
      expect(builds[PlayerFrame], isNull);
    });
  }

  testWidgets('a page uncovered during a turn joins it', (tester) async {
    await pump(tester, const Size(390, 844));
    branchNavigatorKeys[0].currentState!.push(
      FlumaelPageRoute<void>.page(_Page(_Seen())),
    );
    await tester.pumpAndSettle();
    tint.turn(_red);
    await tester.pump();
    await tester.pump(AlbumTintScope.rest);
    // The first step.
    await pumpFrames(tester, const Duration(milliseconds: 180));
    expect(pages[0].ground, red.onPhone.ground);
    branchNavigatorKeys[0].currentState!.pop();
    // It joins at the next step.
    await pumpFrames(tester, const Duration(milliseconds: 130));
    expect(pages[0].ground, isNot(red.onPhone.ground));
    await tester.pumpAndSettle();
    expect(pages[0].ground, red.onPhone.ground);
  });

  testWidgets('a pane that moves builds what is in the columns no more', (
    tester,
  ) async {
    await pump(tester, const Size(1400, 800));
    for (final (edge, by) in [('sidebar edge', 8.0), ('player edge', -8.0)]) {
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey(edge))),
      );
      await finger.moveBy(Offset(by * 3, 0));
      await tester.pump();
      final width = tester.getSize(find.byType(PlayerColumn)).width;
      final bar = tester.getSize(find.byType(Sidebar)).width;
      final builds = await rebuildsDuring(() async {
        await finger.moveBy(Offset(by, 0));
        await tester.pump();
      });
      expect(
        (tester.getSize(find.byType(PlayerColumn)).width - width).abs() +
            (tester.getSize(find.byType(Sidebar)).width - bar).abs(),
        greaterThan(4),
      );
      expect(builds[Sidebar], isNull);
      expect(builds[PlayerColumn], isNull);
      await finger.up();
      await tester.pumpAndSettle();
    }
  });
}
