// A friend's page: who they are, what they play in its cover's colour with
// the one way to listen, the week's artists and the recent listens with the
// time at the end — measured with the app's real fonts at 390 and 900, at
// 1x and 1.3x.

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_profile_page.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/real_fonts.dart';
import 'friend_fakes.dart';

final _now = DateTime.now().millisecondsSinceEpoch;
final _marco = friend(
  1,
  'Marco',
  history: [
    FriendPlay(title: 'Vetri', artist: 'Marta Vela', atMs: _now - 60000),
    FriendPlay(
      title: 'Ultimo tram',
      artist: 'Neon Harbour',
      album: 'Porto',
      atMs: _now - 40 * 60000,
    ),
    FriendPlay(
      title: 'Fumo e ottone',
      artist: 'Luca Brandi',
      atMs: _now - 2 * 3600000,
    ),
    FriendPlay(
      title: 'Sette lune',
      artist: 'Marta Vela',
      atMs: _now - 26 * 3600000,
    ),
  ],
);

FriendsState _state({bool online = true}) => FriendsState(
  loaded: true,
  data: FriendData(friends: [_marco]),
  online: {
    if (online)
      _marco.id: const FriendStatus(
        name: 'Marco',
        nowPlaying: FriendNowPlaying(
          title: 'Vetri',
          artist: 'Marta Vela',
          album: 'Stanze chiare',
        ),
      ),
  },
);

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required double width,
  double textScale = 1,
  FriendsState? state,
}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      friendsControllerProvider.overrideWith(
        () => FakeFriends(state ?? _state()),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: FriendProfilePage(friendId: _marco.id),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(FriendProfilePage)));

/// Where a section's title stands.
Rect _section(WidgetTester tester, String title) => tester.getRect(
  find.descendant(of: find.byType(SectionHeader), matching: find.text(title)),
);

void main() {
  setUpAll(loadRealFonts);

  for (final width in [390.0, 900.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('lays out at ${width.round()} × $scale', (tester) async {
        await _pump(tester, width: width, textScale: scale);
        expect(tester.takeException(), isNull);
        final l10n = _l10n(tester);

        final avatar = find.byWidgetPredicate(
          (w) => w is RoomAvatar && w.name == 'Marco',
        );
        expect(tester.getSize(avatar), Size.square(width > 600 ? 96 : 72));

        // One way to listen.
        final listen = find.widgetWithText(
          FlumaelButton,
          l10n.friendsListenWithName('Marco'),
        );
        expect(listen, findsOneWidget);
        expect(find.byType(FlumaelButton), findsOneWidget);

        // Every section, in order, on one edge with the rows' text.
        final ora = tester.getRect(find.byType(TokenScope));
        final week = _section(tester, l10n.friendsWeekArtists);
        final recent = _section(tester, l10n.friendsRecentListens);
        expect(ora.top, lessThan(week.top));
        expect(week.top, lessThan(recent.top));
        final edge = tester.getRect(avatar).left;
        expect(week.left, edge);
        expect(recent.left, edge);

        // The week's artists, the most played first.
        final artists = [
          for (final a in ['Marta Vela', 'Neon Harbour', 'Luca Brandi'])
            tester
                .getRect(
                  find.descendant(
                    of: find.byType(Rail),
                    matching: find.text(a),
                  ),
                )
                .center
                .dx,
        ];
        expect(artists[0], lessThan(artists[1]));
        expect(artists[1], lessThan(artists[2]));

        // Recent listens: segments on the sections' edge, led by the cover,
        // the time at the end.
        final rows = find.descendant(
          of: find.byType(HoverRow),
          matching: find.text('Ultimo tram'),
        );
        expect(rows, findsOneWidget);
        final cover = find.descendant(
          of: find.ancestor(of: rows, matching: find.byType(HoverRow)),
          matching: find.byType(FriendCover),
        );
        // The segment stands on that edge, its cover as far inside it as
        // from its top.
        final box = tester.getRect(
          find.ancestor(of: rows, matching: find.byType(HoverRow)),
        );
        final inside = tester.getRect(cover);
        // Larger words make the row taller than its cover asks.
        if (scale == 1) {
          expect(inside.left - edge, closeTo(inside.top - box.top, 0.6));
        }
        expect(
          tester.getRect(rows).left,
          tester.getRect(cover).right + FlumaelTokens.controlGap,
        );
        final time = find.text(l10n.friendsMinutesAgo(40));
        expect(
          tester.getRect(time).left,
          greaterThan(tester.getRect(rows).right),
        );
        expect(
          tester.getRect(time).center.dy,
          closeTo(
            tester
                .getRect(
                  find.ancestor(of: rows, matching: find.byType(HoverRow)),
                )
                .center
                .dy,
            1,
          ),
        );
        // Nothing past the page's right edge.
        expect(tester.getRect(time).right, lessThanOrEqualTo(width));
      });
    }
  }

  testWidgets('what they play is in the inks of its own field', (tester) async {
    await _pump(tester, width: 900);
    final title = find.descendant(
      of: find.byType(TokenScope),
      matching: find.text('Vetri'),
    );
    expect(title, findsOneWidget);
    final field = tester.widget<TokenScope>(find.byType(TokenScope));
    expect(tester.widget<Text>(title).style!.color, field.tokens.ink);
    expect(find.byType(LiveMark), findsOneWidget);
    expect(tester.widget<LiveMark>(find.byType(LiveMark)).playing, isTrue);
  });

  testWidgets('offline: nothing to listen to, no button', (tester) async {
    await _pump(tester, width: 390, state: _state(online: false));
    expect(find.byType(FlumaelButton), findsNothing);
    expect(find.text(_l10n(tester).friendsOffline('Marco')), findsOneWidget);
  });

  testWidgets('an artist of the week searches for them', (tester) async {
    final container = await _pump(tester, width: 900);
    await tester.tap(
      find.descendant(
        of: find.byType(Rail),
        matching: find.text('Neon Harbour'),
      ),
    );
    await tester.pump();
    final search = container.read(globalSearchProvider);
    expect(search.open, isTrue);
    expect(search.query, 'Neon Harbour');
  });

  testWidgets('the menu decides what they may do', (tester) async {
    final container = await _pump(tester, width: 900);
    final l10n = _l10n(tester);
    await tester.tap(find.byType(MenuButton));
    await tester.pumpAndSettle();
    expect(find.text(l10n.friendsJoinWithoutAskingOn), findsOneWidget);
    expect(find.text(l10n.friendsHideActivity), findsOneWidget);
    await tester.tap(find.text(l10n.friendsRemove));
    await tester.pumpAndSettle();
    // Asked first.
    expect(find.text(l10n.friendsRemoveConfirmTitle('Marco')), findsOneWidget);
    expect(
      container.read(friendsControllerProvider).data.friends,
      hasLength(1),
    );
  });
}
