import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/widgets/animated_branch_container.dart';
import 'package:flumael/navigation/widgets/bar_pill.dart';
import 'package:flumael/navigation/widgets/shell_bar.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';

const _side = FlumaelTokens.gutterNarrow;

Future<void> _pump(
  WidgetTester tester, {
  ShellSection? section = ShellSection.home,
  bool canPop = false,
  bool settings = false,
  double width = 390,
  double text = 1,
  TextDirection direction = TextDirection.ltr,
  FriendData friends = const FriendData(),
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        friendsControllerProvider.overrideWith(
          () => FakeFriends(FriendsState(loaded: true, data: friends)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Directionality(
          textDirection: direction,
          child: Scaffold(
            body: Column(
              children: [
                ShellBar(
                  section: section,
                  settings: settings,
                  profile: false,
                  canPop: canPop,
                  onBack: () {},
                  onSettings: () {},
                  onProfile: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  Rect pill(WidgetTester tester) => tester.getRect(find.byType(DockPill));
  Rect alone(WidgetTester tester) => tester.getRect(find.byType(DockAlone));

  testWidgets('the way back and the pill stand as far from the top as from '
      'their sides', (tester) async {
    await _pump(tester, canPop: true);
    expect(alone(tester), const Rect.fromLTWH(_side, _side, 56, 56));
    expect(pill(tester).topRight, const Offset(390 - _side, _side));
    expect(pill(tester).height, alone(tester).height);
    // Two circles and three equal gaps.
    expect(pill(tester).width, 2 * 44 + 3 * 6);
  });

  testWidgets('right to left it is its own mirror', (tester) async {
    await _pump(tester, canPop: true, direction: TextDirection.rtl);
    expect(alone(tester).topRight, const Offset(390 - _side, _side));
    expect(pill(tester).topLeft, const Offset(_side, _side));
  });

  testWidgets('in the settings their place is long, and nothing leaves the '
      'side', (tester) async {
    await _pump(tester);
    final before = pill(tester);
    await _pump(tester, section: null, settings: true);
    expect(pill(tester).width, greaterThan(before.width));
    expect(pill(tester).topRight, before.topRight);
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('a new friend is a circle beside the pill, $width wide with '
        'large text', (tester) async {
      // With nobody yet the page itself is the way to add the first.
      await _pump(tester, section: ShellSection.friends, width: width, text: 2);
      expect(find.byType(DockAlone), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        section: ShellSection.friends,
        width: width,
        text: 2,
        friends: FriendData(friends: [friend(1, 'Marco')]),
      );
      expect(alone(tester).size, const Size.square(DockPill.height));
      expect(pill(tester).left - alone(tester).right, 8);
      expect(tester.takeException(), isNull);
    });
  }

  group('between two sections', () {
    Finder over(Finder f) =>
        find.descendant(of: find.byType(BarPillOver), matching: f);

    Future<_PagesState> pages(
      WidgetTester tester, {
      double scrolled = 0,
    }) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            friendsControllerProvider.overrideWith(FakeFriends.new),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: _Pages(scrolled: scrolled)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.state<_PagesState>(find.byType(_Pages));
    }

    testWidgets('the pill is one, over the pages, and opens as they change', (
      tester,
    ) async {
      final state = await pages(tester);
      state.go(1);
      await tester.pump();
      var last = DockPill.lyingFor(2, chosen: false);
      var seen = 0;
      do {
        await tester.pump(const Duration(milliseconds: 16));
        if (over(find.byType(DockPill)).evaluate().isEmpty) continue;
        final now = tester.getRect(over(find.byType(DockPill)));
        expect(now.topRight, const Offset(390 - _side, _side));
        expect(now.width, greaterThanOrEqualTo(last - 0.01));
        last = now.width;
        seen++;
      } while (tester.hasRunningAnimations);
      expect(seen, greaterThan(8));
      expect(over(find.byType(DockPill)), findsNothing);
      final rest = tester.getRect(find.byType(DockPill));
      expect(rest.width, DockPill.lyingFor(2, chosen: true));
      expect(rest.topRight, const Offset(390 - _side, _side));
    });

    testWidgets('a page scrolled away has no pill to leave there', (
      tester,
    ) async {
      final state = await pages(tester, scrolled: 90);
      state.go(1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(over(find.byType(DockPill)), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

/// Two sections of a phone, each with its bar: one's own and the settings.
class _Pages extends StatefulWidget {
  final double scrolled;

  const _Pages({required this.scrolled});

  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> with TickerProviderStateMixin {
  late final BarPills pills = BarPills(vsync: this);
  int page = 0;

  void go(int to) {
    pills.leave();
    setState(() => page = to);
    pills.ride.choose(to == 1 ? 0 : null);
  }

  @override
  void dispose() {
    pills.dispose();
    super.dispose();
  }

  Widget _page(int i) => Align(
    alignment: Alignment.topCenter,
    child: Transform.translate(
      offset: Offset(0, i == 0 ? -widget.scrolled : 0),
      child: ShellBar(
        pills: pills,
        section: i == 0 ? ShellSection.home : null,
        settings: i == 1,
        profile: false,
        canPop: false,
        onBack: () {},
        onSettings: () => go(1),
        onProfile: () {},
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: AnimatedBranchContainer(
          currentIndex: page,
          children: [_page(0), _page(1)],
        ),
      ),
      Positioned.fill(child: BarPillOver(pills: pills)),
    ],
  );
}
