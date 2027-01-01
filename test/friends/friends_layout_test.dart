// The friends screens, measured: a friend pausing does not move the title
// beside the live mark; the fingerprint in a request is compact; the
// add-friend sheet's fields stand on the sheet's edge; an avatar's initial
// does not follow the text scale.

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/fingerprint.dart';
import 'package:flumael/shared/widgets/people/invite.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/add_friend_sheet.dart';
import 'package:flumael/views/friends/friend_entries.dart';
import 'package:flumael/views/friends/friend_home_cards.dart';
import 'package:flumael/views/friends/friend_profile_page.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/friends/friends_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friend_fakes.dart';

final _marco = friend(1, 'Marco');
const _title = 'Paper Ladles';

FriendsState _state({required bool playing}) => FriendsState(
  loaded: true,
  data: FriendData(friends: [_marco]),
  online: {
    _marco.id: FriendStatus(
      name: 'Marco',
      nowPlaying: FriendNowPlaying(
        title: _title,
        artist: 'Neon Harbour',
        playing: playing,
      ),
    ),
  },
);

Future<FakeFriends> _pump(
  WidgetTester tester,
  Widget child, {
  FriendsState state = const FriendsState(loaded: true, settings: friendsOn),
  double width = 390,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(friendsOnPrefs);
  final prefs = await SharedPreferences.getInstance();
  final fake = FakeFriends(state);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        friendsControllerProvider.overrideWith(() => fake),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(Scaffold).first));

void main() {
  group('live mark', () {
    Future<void> titleStaysPut(
      WidgetTester tester,
      Widget page, {
      double width = 390,
    }) async {
      final fake = await _pump(
        tester,
        page,
        state: _state(playing: true),
        width: width,
      );
      final playingTitle = tester.getRect(find.text(_title).first);
      final artist = tester.getRect(find.textContaining('Neon Harbour').first);
      fake.value = _state(playing: false);
      await tester.pumpAndSettle();
      final pausedTitle = tester.getRect(find.text(_title).first);
      expect(pausedTitle.left, playingTitle.left);
      expect(pausedTitle.width, playingTitle.width);
      // The artist line does not move either.
      expect(
        tester.getRect(find.textContaining('Neon Harbour').first).left,
        artist.left,
      );
    }

    testWidgets('Home, a phone: the song does not jump when a friend pauses', (
      tester,
    ) async {
      await titleStaysPut(tester, const SizedBox(width: 340, child: _Card()));
    });

    testWidgets('Friends, wide: the same', (tester) async {
      await titleStaysPut(tester, const FriendsScreen(), width: 1280);
    });

    testWidgets('profile: the title does not jump when a friend pauses', (
      tester,
    ) async {
      await titleStaysPut(tester, FriendProfilePage(friendId: _marco.id));
    });

    testWidgets('profile, offline: the last track is not marked as playing', (
      tester,
    ) async {
      // The stored last track was received while playing; offline that
      // flag is stale, and the mark must not read as live.
      final offline = _marco.copyWith(
        lastNowPlaying: const FriendNowPlaying(
          title: _title,
          artist: 'Neon Harbour',
        ),
      );
      await _pump(
        tester,
        FriendProfilePage(friendId: offline.id),
        state: FriendsState(loaded: true, data: FriendData(friends: [offline])),
      );
      expect(find.text(_title), findsOneWidget);
      expect(tester.widget<LiveMark>(find.byType(LiveMark)).playing, isFalse);
    });

    testWidgets('paused, the mark keeps its size and says so', (tester) async {
      final fake = await _pump(
        tester,
        FriendProfilePage(friendId: _marco.id),
        state: _state(playing: true),
      );
      final playing = tester.getSize(find.byType(LiveMark));
      expect(find.byKey(const ValueKey('live_mark_playing')), findsOneWidget);
      fake.value = _state(playing: false);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(LiveMark)), playing);
      expect(playing.width, LiveMark.width);
      expect(find.byKey(const ValueKey('live_mark_paused')), findsOneWidget);
    });
  });

  testWidgets('a request\'s fingerprint is compact', (tester) async {
    final fake = await _pump(
      tester,
      const FriendsScreen(),
      state: FriendsState(
        loaded: true,
        data: FriendData(
          incoming: [
            FriendRequest(
              publicKey: friendKey(9),
              name: 'Sara',
              color: 2,
              device: 'Pixel',
              atMs: DateTime.now().millisecondsSinceEpoch,
            ),
          ],
        ),
      ),
    );
    expect(fake, isNotNull);
    final shapes = find.descendant(
      of: find.byType(FingerprintSymbols),
      matching: find.byType(CustomPaint),
    );
    expect(shapes, findsNWidgets(8));
    expect(
      tester.getRect(shapes.at(3)).right - tester.getRect(shapes.at(0)).left,
      4 * 28 + 3 * FlumaelTokens.inlineGap,
    );
  });

  testWidgets('add a friend: one page, the button as tall as the field', (
    tester,
  ) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => Center(
          child: FlumaelButton(
            label: 'open',
            onTap: () => showAddFriendSheet(context),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final l10n = _l10n(tester);
    Finder button(String label) => find.widgetWithText(FlumaelButton, label);
    final box = tester.getRect(find.byType(FlumaelTextField));
    final send = tester.getRect(button(l10n.friendsAddAsk));
    expect(send.top, box.top);
    expect(send.height, box.height);
    expect(send.right, box.right);
    // My link comes first, and copying it is the second way on a phone.
    expect(tester.getRect(find.byType(InviteCard)).bottom, lessThan(box.top));
    FlumaelButtonStyle style(String label) =>
        tester.widget<FlumaelButton>(button(label)).style;
    expect(style(l10n.friendsAddAsk), FlumaelButtonStyle.primary);
    expect(style(l10n.friendsShare), FlumaelButtonStyle.primary);
    expect(style(l10n.friendsCopyMyLink), FlumaelButtonStyle.soft);
  });

  testWidgets('nobody yet and off is the shared empty state', (tester) async {
    await _pump(
      tester,
      const FriendsScreen(),
      state: const FriendsState(loaded: true),
    );
    expect(find.byType(PageMessage), findsOneWidget);
    expect(find.text(_l10n(tester).friendsOffTitle), findsOneWidget);
  });

  group('avatar', () {
    testWidgets('the initial does not follow the text scale', (tester) async {
      Future<Size> initialAt(double scale) async {
        await _pump(
          tester,
          const Center(child: RoomAvatar(name: 'Marco', color: 0, size: 24)),
          textScale: scale,
        );
        return tester.getSize(find.text('M'));
      }

      final one = await initialAt(1);
      final two = await initialAt(2);
      expect(two, one);
      expect(two.height, lessThanOrEqualTo(24));
    });

    testWidgets('an address gets a network glyph, not its first digit', (
      tester,
    ) async {
      await _pump(
        tester,
        const Center(child: RoomAvatar(name: '100.64.0.9', color: 0)),
      );
      expect(find.text('1'), findsNothing);
      expect(find.byIcon(AppIcons.lan), findsOneWidget);
      expect(roomNameIsAddress('flumael://friend?h=1'), isTrue);
      expect(roomNameIsAddress('[fd00::1]:47322'), isTrue);
      expect(roomNameIsAddress('Marco'), isFalse);
      expect(roomNameIsAddress('Ada'), isFalse);
    });
  });
}

/// Home's card for Marco.
class _Card extends StatelessWidget {
  const _Card();

  @override
  Widget build(BuildContext context) =>
      FriendEntryTile(entry: FriendSolo(_marco, live: true));
}
