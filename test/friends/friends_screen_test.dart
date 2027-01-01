// The Friends section: the page beside the list stays the one being read, a
// link lands beside the list or over it, the feature being off is said, and
// a friend's page does not deny what it shows. Asking to listen ends however
// its sheet is closed.

import 'dart:async';

import 'package:flumael/infrastructure/friends/friend_discovery.dart';
import 'package:flumael/infrastructure/friends/friend_node.dart';
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/people/qr_square.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/friends/add_friend_sheet.dart';
import 'package:flumael/views/friends/friend_live_card.dart';
import 'package:flumael/views/friends/friend_profile_page.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/friends/friends_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friend_fakes.dart';

final _marco = friend(1, 'Marco');
final _giulia = friend(2, 'Giulia');

/// Asking to listen waits until told otherwise.
class _Waiting extends FakeFriends {
  _Waiting(super.initial);
  final _answer = Completer<FriendJoinResult>();

  @override
  Future<FriendJoinResult> join(String id) => _answer.future;

  @override
  void cancelJoin(String id) {
    calls.add('cancel $id');
    _answer.complete(FriendJoinResult.cancelled);
  }
}

class _Link implements FriendLink {
  @override
  String get peerId => 'stranger';

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Every request finds somebody.
class _Asked extends FakeFriends {
  _Asked(super.initial);

  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  FriendsState get shown => state;

  @override
  Future<FriendLink?> sendRequest(
    RoomAddress address, {
    String? name,
    String? expectedId,
  }) async {
    calls.add('ask ${address.host}:${address.port} ${expectedId ?? ''}'.trim());
    return _Link();
  }
}

FriendsState _state({
  Set<Friend> live = const {},
  FriendsSettings settings = friendsOn,
}) => FriendsState(
  loaded: true,
  settings: settings,
  data: FriendData(friends: [_marco, _giulia]),
  online: {for (final f in live) f.id: playing(f.name, artist: 'Neon')},
);

Future<GoRouter> _pump(
  WidgetTester tester,
  FakeFriends friends, {
  double width = 900,
}) async {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: '/friends',
    routes: [
      GoRoute(
        path: '/friends',
        builder: (_, state) => FriendsScreen(
          tab: state.uri.queryParameters['tab'],
          friendId: state.uri.queryParameters['friend'],
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        friendsControllerProvider.overrideWith(() => friends),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  FriendView shown(WidgetTester tester) =>
      tester.widget(find.byType(FriendView));

  testWidgets('the page beside the list stays when the list is sorted again', (
    tester,
  ) async {
    final friends = FakeFriends(_state(live: {_marco}));
    await _pump(tester, friends);
    expect(shown(tester).friendId, _marco.id);
    friends.value = _state(live: {_giulia});
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Giulia').first).dy,
      lessThan(tester.getTopLeft(find.text('Marco').first).dy),
    );
    expect(shown(tester).friendId, _marco.id);
    // Gone: the first of the list again.
    friends.value = FriendsState(
      loaded: true,
      data: FriendData(friends: [_giulia]),
    );
    await tester.pumpAndSettle();
    expect(shown(tester).friendId, _giulia.id);
  });

  testWidgets('with room a link chooses in the list, as often as asked', (
    tester,
  ) async {
    final router = await _pump(tester, FakeFriends(_state(live: {_marco})));
    for (var i = 0; i < 2; i++) {
      router.go('/friends?friend=${_giulia.id}');
      await tester.pumpAndSettle();
      expect(find.byType(FriendProfilePage), findsNothing);
      expect(shown(tester).friendId, _giulia.id);
      await tester.tap(find.text('Marco').first);
      await tester.pumpAndSettle();
      expect(shown(tester).friendId, _marco.id);
    }
  });

  testWidgets('on a phone a link opens the page over the list', (tester) async {
    final router = await _pump(tester, FakeFriends(_state()), width: 390);
    router.go('/friends?friend=${_giulia.id}');
    await tester.pumpAndSettle();
    expect(find.byType(FriendProfilePage), findsOneWidget);
    // The requests are the list itself, whatever was open over it.
    router.go('/friends?tab=requests');
    await tester.pumpAndSettle();
    expect(find.text('Giulia'), findsOneWidget);
    expect(find.byType(FriendProfilePage, skipOffstage: false), findsNothing);
  });

  testWidgets('off: the list says so and turns it on', (tester) async {
    final friends = FakeFriends(_state(settings: const FriendsSettings()));
    await _pump(tester, friends);
    expect(find.text(l10n.friendsOffLine), findsOneWidget);
    await tester.tap(find.text(l10n.friendsTurnOn));
    await tester.pumpAndSettle();
    expect(friends.calls, isEmpty, reason: 'the rules come first');
    await tester.tap(find.text(l10n.rulesAccept));
    await tester.pumpAndSettle();
    expect(friends.calls, ['settings']);
    expect(find.text(l10n.friendsOffLine), findsNothing);
  });

  for (final width in [390.0, 900.0]) {
    testWidgets('nobody yet, $width wide: off it says so and turns on, on it '
        'is the way to add', (tester) async {
      final friends = _Asked(const FriendsState(loaded: true));
      await _pump(tester, friends, width: width);
      expect(find.text(l10n.friendsOffTitle), findsOneWidget);
      expect(find.byType(FriendWays), findsNothing);
      expect(friends.looking, 0);
      await tester.tap(find.text(l10n.friendsTurnOn));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.rulesAccept));
      await tester.pumpAndSettle();
      expect(find.text(l10n.rulesTitle), findsNothing);
      expect(friends.calls, ['settings']);

      // On: one page with every way, looking for people by itself.
      expect(find.text(l10n.friendsOffTitle), findsNothing);
      expect(find.text(l10n.friendsAddNobodyNearby), findsOneWidget);
      expect(friends.looking, 1);
      final ways = tester.getRect(find.byType(FriendWays));
      expect(ways.width, lessThanOrEqualTo(460));
      expect(ways.center.dx, width / 2);

      friends.value = friends.shown.copyWith(
        nearby: [
          NearbyPerson(
            id: _marco.id,
            name: 'Marco',
            color: 1,
            address: const RoomAddress('192.0.2.5', 47400),
          ),
        ],
      );
      await tester.pumpAndSettle();
      final row = find.ancestor(
        of: find.text('Marco'),
        matching: find.byType(PersonRow),
      );
      await tester.tap(
        find.descendant(of: row, matching: find.text(l10n.friendsAddAsk)),
      );
      await tester.pumpAndSettle();
      // The symbols to compare come at once.
      expect(find.text(l10n.friendsSentTitle), findsOneWidget);
      expect(friends.calls.last, 'ask 192.0.2.5:47400');
      await tester.tap(find.text(l10n.commonDone));
      await tester.pumpAndSettle();
      expect(find.byType(FriendWays), findsOneWidget);
    });
  }

  testWidgets('the network is searched only while the page is seen', (
    tester,
  ) async {
    final friends = FakeFriends();
    final router = await _pump(tester, friends);
    expect(friends.looking, 1);
    unawaited(
      router.routerDelegate.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      ),
    );
    await tester.pumpAndSettle();
    expect(friends.looking, 0);
    router.routerDelegate.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(friends.looking, 1);
    // A friend, and the page is theirs.
    friends.value = _state();
    await tester.pumpAndSettle();
    expect(find.byType(FriendWays), findsNothing);
    expect(friends.looking, 0);
  });

  testWidgets('one field takes a link or an address, and copies mine', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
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
    final friends = _Asked(
      const FriendsState(loaded: true, settings: friendsOn),
    );
    await _pump(tester, friends, width: 390);
    final copy = find.text(l10n.friendsCopyMyLink);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(find.text(l10n.friendsAddNoLink), findsOneWidget);
    friends.link = 'flumael://friend?h=192.0.2.9&p=1&i=me';
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(copied, friends.link);
    // The code holds what was copied.
    expect(tester.widget<QrSquare>(find.byType(QrSquare)).text, friends.link);
    expect(find.text(l10n.friendsAddNoLink), findsNothing);
    for (final (typed, asked) in [
      ('192.0.2.7', 'ask 192.0.2.7:$friendDefaultPort'),
      ('flumael://friend?h=192.0.2.8&p=5000&i=abc', 'ask 192.0.2.8:5000 abc'),
    ]) {
      await tester.enterText(find.byType(EditableText), typed);
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pumpAndSettle();
      expect(friends.calls.last, asked);
      await tester.tap(find.text(l10n.commonDone));
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        isEmpty,
      );
    }
  });

  testWidgets('the headphones of a card ask to listen, five cards at most', (
    tester,
  ) async {
    final many = [for (var i = 3; i < 10; i++) friend(i, 'Friend $i')];
    final friends = _Waiting(
      FriendsState(
        loaded: true,
        settings: friendsOn,
        data: FriendData(friends: many),
        online: {for (final f in many) f.id: playing(f.name)},
      ),
    );
    await _pump(tester, friends, width: 390);
    expect(find.byType(FriendLiveCard), findsNWidgets(5));
    // Everybody is there, as a card or as a row.
    for (final f in many) {
      expect(find.text(f.name), findsOneWidget);
    }
    await tester.tap(find.byTooltip(l10n.friendsListenWithName('Friend 4')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.friendsAskingTitle('Friend 4')), findsOneWidget);
    expect(find.byType(FriendProfilePage), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(friends.calls, ['cancel ${many[1].id}']);
    await tester.tap(find.text('Friend 4'));
    await tester.pumpAndSettle();
    expect(find.byType(FriendProfilePage), findsOneWidget);
  });

  testWidgets('who is not listening has their last song and when', (
    tester,
  ) async {
    final hourAgo = DateTime.now()
        .subtract(const Duration(minutes: 65))
        .millisecondsSinceEpoch;
    await _pump(
      tester,
      FakeFriends(
        FriendsState(
          loaded: true,
          settings: friendsOn,
          data: FriendData(
            friends: [
              _marco.copyWith(
                lastSeenMs: hourAgo,
                lastNowPlaying: const FriendNowPlaying(title: 'Undertow'),
              ),
              friend(
                4,
                'Sara',
                history: [
                  FriendPlay(title: 'Settembre', artist: 'X', atMs: hourAgo),
                ],
              ),
              _giulia.copyWith(lastSeenMs: hourAgo),
            ],
          ),
        ),
      ),
      width: 390,
    );
    final ago = l10n.friendsHoursAgo(1).toLowerCase();
    expect(find.text('Undertow, $ago'), findsOneWidget);
    expect(find.text('Settembre, $ago'), findsOneWidget);
    expect(find.text(l10n.friendsSeen(ago)), findsOneWidget);
  });

  testWidgets('"nothing shared" is not said under what they share', (
    tester,
  ) async {
    final friends = FakeFriends(_state(live: {_marco}));
    await _pump(tester, friends);
    expect(find.text(l10n.friendsRecentListens), findsNothing);
    friends.value = _state();
    await tester.pumpAndSettle();
    expect(find.text(l10n.friendsRecentListens), findsOneWidget);
  });

  for (final (how, close) in <(String, Future<void> Function(WidgetTester))>[
    ('Cancel', (t) => t.tap(find.text('Cancel'))),
    ('Esc', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
    ('a click outside', (t) => t.tapAt(const Offset(5, 5))),
  ]) {
    testWidgets('asking to listen ends with $how', (tester) async {
      final friends = _Waiting(_state(live: {_marco}));
      await _pump(tester, friends);
      await tester.tap(find.text(l10n.friendsListenWithName('Marco')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.friendsAskingTitle('Marco')), findsOneWidget);
      await close(tester);
      await tester.pumpAndSettle();
      expect(friends.calls, ['cancel ${_marco.id}']);
      expect(find.text(l10n.friendsAskingTitle('Marco')), findsNothing);
      // The section is still there: nothing else was closed with it.
      expect(find.byType(FriendsScreen), findsOneWidget);
      expect(find.byType(FriendAvatar), findsWidgets);
    });
  }
}
