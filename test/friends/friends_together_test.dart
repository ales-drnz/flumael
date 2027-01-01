// Friends and the room this device is in: friends listening *with* me are
// not offered anything (Home, the Activity tab, the profile, the album
// page), and friends in one room are one card — the same lobby — with one
// way in, through the host when the host is a friend.

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/friends_together.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/friends/friend_entries.dart';
import 'package:flumael/views/friends/friend_home_cards.dart';
import 'package:flumael/views/friends/friend_profile_page.dart';
import 'package:flumael/views/friends/friends_screen.dart';
import 'package:flumael/views/friends/listening_friends.dart';
import 'package:flumael/views/home/friends_section.dart';
import 'package:flumael/views/home/home_section_state.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friend_fakes.dart';

final _filip = friend(10, 'Filip');
final _matteo = friend(11, 'Matteo');
final _giulia = friend(
  12,
  'Giulia',
  history: [
    FriendPlay(
      title: 'Settembre',
      artist: 'Neon Harbour',
      album: 'Il lungo inverno',
      atMs: DateTime.now()
          .subtract(const Duration(hours: 3))
          .millisecondsSinceEpoch,
    ),
  ],
);

const _roomName = 'Stanza di Filip';
const _sans = FriendNowPlaying(
  title: 'Sans.',
  artist: 'Pavel Rook',
  album: 'Underpass',
  coverKey: 'c',
);

/// Filip hosts his room and plays Sans.; Matteo is a guest in it.
FriendsState _filipsRoom({bool withGiulia = false}) => FriendsState(
  loaded: true,
  data: FriendData(friends: [_filip, _matteo, if (withGiulia) _giulia]),
  online: {
    _filip.id: const FriendStatus(
      name: 'Filip',
      nowPlaying: _sans,
      room: FriendRoom(name: _roomName, port: 4000, count: 3),
    ),
    _matteo.id: FriendStatus(
      name: 'Matteo',
      nowPlaying: _sans,
      inRoom: FriendInRoom(hostId: _filip.id, name: _roomName),
    ),
  },
);

/// This device as a guest of Filip's room, with Matteo.
RoomGuestState _meInFilips() => guestIn(_roomName, [
  member(_filip.id, 'Filip', host: true),
  member(_matteo.id, 'Matteo'),
  member('me', 'Alex'),
]);

Future<FakeFriends> _pump(
  WidgetTester tester,
  Widget child, {
  required FriendsState state,
  RoomGuestState? guest,
  RoomHostState? host,
  double width = 390,
  bool scroll = true,
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final fake = FakeFriends(state);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        friendsControllerProvider.overrideWith(() => fake),
        roomGuestProvider.overrideWith(() => FakeRoomGuest(guest)),
        roomHostProvider.overrideWith(() => FakeRoomHost(host)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: scroll ? SingleChildScrollView(child: child) : child,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

/// Home's card of a friend on their own, and of a room.
final _soloCard = find.byWidgetPredicate(
  (w) => w is FriendEntryTile && w.entry is FriendSolo,
);
final _roomCard = find.byWidgetPredicate(
  (w) => w is FriendEntryTile && w.entry is FriendRoomGroup,
);

void main() {
  group('who is with me', () {
    test('the provider follows the rooms, not their sync beats', () async {
      final guest = FakeRoomGuest();
      final host = FakeRoomHost();
      final c = ProviderContainer(
        overrides: [
          roomGuestProvider.overrideWith(() => guest),
          roomHostProvider.overrideWith(() => host),
        ],
      );
      addTearDown(c.dispose);
      var notified = 0;
      c.listen(friendsTogetherProvider, (_, _) => notified++);
      expect(c.read(friendsTogetherProvider), isEmpty);

      guest.value = _meInFilips();
      expect(c.read(friendsTogetherProvider), {_filip.id, _matteo.id, 'me'});
      expect(notified, 1);
      // A sync report changes the guest state, not who is in the room.
      guest.value = _meInFilips().copyWith(sync: RoomSyncState.aligning);
      c.read(friendsTogetherProvider);
      expect(notified, 1);

      guest.value = null;
      host.value = hosting(_roomName, [
        member('me', 'Alex', host: true),
        member(_matteo.id, 'Matteo'),
      ]);
      expect(c.read(friendsTogetherProvider), {'me', _matteo.id});
    });
  });

  group('the protocol', () {
    test('a guest\'s room travels as host id and names, nothing more', () {
      final st = FriendStatus(
        name: 'Matteo',
        inRoom: FriendInRoom(
          hostId: _filip.id,
          name: _roomName,
          hostName: 'Filip',
        ),
      );
      final json = st.toJson();
      expect(json['in'], {'h': _filip.id, 'n': _roomName, 'hn': 'Filip'});
      expect(FriendStatus.fromJson(json), st);
      expect(FriendStatus.fromJson(json).hashCode, st.hashCode);
      expect(st, isNot(const FriendStatus(name: 'Matteo')));
    });

    test('a malformed room is no room', () {
      for (final bad in <Object?>[
        'x',
        3,
        {'n': 'Nameless'},
        {'h': ''},
      ]) {
        expect(
          FriendStatus.fromJson({'n': 'M', 'in': bad}).inRoom,
          isNull,
          reason: '$bad',
        );
      }
      expect(const FriendStatus(name: 'M').toJson().containsKey('in'), false);
    });
  });

  group('cards', () {
    test('friends in one room are one entry, host first', () {
      final e = friendEntries(_filipsRoom(withGiulia: true), const {});
      expect(e, hasLength(2));
      final room = e.first as FriendRoomGroup;
      expect(room.name, _roomName);
      expect(room.friends, [_filip, _matteo]);
      expect(room.host, _filip);
      expect(room.now, _sans);
      expect((e.last as FriendSolo).friend, _giulia);
    });

    test('friends with me are no entry at all', () {
      final s = _filipsRoom(withGiulia: true);
      final together = {_filip.id, _matteo.id, 'me'};
      final e = friendEntries(s, together);
      expect(e, hasLength(1));
      expect((e.single as FriendSolo).friend, _giulia);
      expect(friendsWithMe(s, together), [_filip, _matteo]);
    });
  });

  group('Home row', () {
    testWidgets('as Filip\'s guest: neither Filip nor Matteo', (tester) async {
      await _pump(
        tester,
        const FriendsSection(),
        state: _filipsRoom(withGiulia: true),
        guest: _meInFilips(),
        width: 900,
      );
      expect(find.text('Filip'), findsNothing);
      expect(find.text('Matteo'), findsNothing);
      expect(find.text(_roomName), findsNothing);
      expect(find.text('Join'), findsNothing);
      expect(_soloCard, findsOneWidget);
      expect(find.textContaining('Giulia'), findsOneWidget);
    });

    testWidgets('only friends with me: no section, no empty row', (
      tester,
    ) async {
      HomeSectionStatus? status;
      final probe = Consumer(
        builder: (context, ref, _) {
          status = homeSectionState(ref, HomeSection.friends).status;
          return const SizedBox();
        },
      );
      await _pump(tester, probe, state: _filipsRoom(), guest: _meInFilips());
      // Home leaves an empty section out, title and all.
      expect(status, HomeSectionStatus.empty);
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, probe, state: _filipsRoom());
      expect(status, HomeSectionStatus.shown);
    });

    testWidgets('as the host, my guests are not offered either', (
      tester,
    ) async {
      final s = FriendsState(
        loaded: true,
        data: FriendData(friends: [_matteo, _giulia]),
        online: {_matteo.id: playing('Matteo')},
      );
      await _pump(
        tester,
        const FriendsSection(),
        state: s,
        host: hosting('Stanza di Alex', [
          member('me', 'Alex', host: true),
          member(_matteo.id, 'Matteo'),
        ]),
      );
      expect(find.text('Matteo'), findsNothing);
      expect(find.text('Join'), findsNothing);
      expect(find.text('Giulia'), findsOneWidget);
    });

    testWidgets('from outside: one card for the room, one Join', (
      tester,
    ) async {
      await _pump(
        tester,
        const FriendsSection(),
        state: _filipsRoom(),
        width: 900,
      );
      expect(_roomCard, findsOneWidget);
      expect(_soloCard, findsNothing);
      expect(find.text('$_roomName, 3 people'), findsOneWidget);
      expect(find.text('Sans.'), findsOneWidget);
      expect(find.text('Join'), findsOneWidget);
    });

    testWidgets('a room whose host is not a friend: no way in, whose it is', (
      tester,
    ) async {
      final s = FriendsState(
        loaded: true,
        data: FriendData(friends: [_matteo]),
        online: {
          _matteo.id: const FriendStatus(
            name: 'Matteo',
            nowPlaying: _sans,
            inRoom: FriendInRoom(
              hostId: 'anna',
              name: 'Stanza di Anna',
              hostName: 'Anna',
            ),
          ),
        },
      );
      await _pump(tester, const FriendsSection(), state: s, width: 900);
      expect(_roomCard, findsOneWidget);
      expect(find.textContaining('Stanza di Anna, '), findsOneWidget);
      expect(find.text('In a room hosted by Anna'), findsOneWidget);
      expect(
        find.descendant(of: _roomCard, matching: find.byType(FlumaelButton)),
        findsNothing,
      );
    });

    testWidgets('a room card is exactly as tall as a friend card', (
      tester,
    ) async {
      Future<double> heightOf(FriendsState s, Finder card) async {
        // A fresh scope each time (a ProviderScope keeps its first overrides).
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, const FriendsSection(), state: s, width: 900);
        return tester.getSize(card).height;
      }

      // With a button: a room, and a live friend.
      final room = await heightOf(_filipsRoom(), _roomCard);
      final solo = await heightOf(
        FriendsState(
          loaded: true,
          data: FriendData(friends: [_giulia]),
          online: {_giulia.id: playing('Giulia', artist: 'Neon Harbour')},
        ),
        _soloCard,
      );
      expect(room, solo);
      // A room with no way in says whose it is in the button's place: it may
      // stand beside one that has it.
      final closed = await heightOf(
        FriendsState(
          loaded: true,
          data: FriendData(friends: [_matteo]),
          online: {
            _matteo.id: const FriendStatus(
              name: 'Matteo',
              nowPlaying: _sans,
              inRoom: FriendInRoom(hostId: 'anna', name: 'Stanza di Anna'),
            ),
          },
        ),
        _roomCard,
      );
      expect(closed, solo);
      expect(closed, room);
    });
  });

  group('Friends page', () {
    testWidgets('the ones in my room say so, and are offered nothing', (
      tester,
    ) async {
      await _pump(
        tester,
        const FriendsScreen(),
        state: _filipsRoom(withGiulia: true),
        guest: _meInFilips(),
        scroll: false,
      );
      expect(find.text('With you'), findsOneWidget);
      expect(find.byTooltip('Join'), findsNothing);
      // Under who is listening; Giulia under the others.
      final others = tester.getTopLeft(find.text('Others')).dy;
      final mine = tester.getTopLeft(find.text('Filip, Matteo')).dy;
      expect(mine, lessThan(others));
      expect(tester.getTopLeft(find.text('Giulia')).dy, greaterThan(others));
    });

    testWidgets('friends in one room are one card, which joins the host and '
        'opens whichever is chosen', (tester) async {
      await _pump(
        tester,
        const FriendsScreen(),
        state: _filipsRoom(),
        scroll: false,
      );
      expect(find.text('Sans.'), findsOneWidget);
      expect(find.text('$_roomName, 3 people'), findsOneWidget);
      expect(find.byTooltip('Join'), findsOneWidget);
      await tester.tap(find.text('Filip, Matteo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Matteo'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FriendProfilePage>(find.byType(FriendProfilePage))
            .friendId,
        _matteo.id,
      );
    });

    testWidgets('with room: the list, and the first one beside it', (
      tester,
    ) async {
      await _pump(
        tester,
        const FriendsScreen(),
        state: _filipsRoom(withGiulia: true),
        width: 900,
        scroll: false,
      );
      FriendView shown() => tester.widget(find.byType(FriendView));
      expect(shown().friendId, _filip.id);
      expect(find.text('Join'), findsOneWidget);
      await tester.tap(find.text('Giulia'));
      await tester.pumpAndSettle();
      expect(shown().friendId, _giulia.id);
    });

    testWidgets('profile of a friend with me: no way to join, says so', (
      tester,
    ) async {
      await _pump(
        tester,
        FriendProfilePage(friendId: _matteo.id),
        state: _filipsRoom(),
        guest: _meInFilips(),
        scroll: false,
      );
      expect(find.text('With you'), findsOneWidget);
      expect(find.text('Join'), findsNothing);
      expect(find.text('Listen with Matteo'), findsNothing);
    });

    testWidgets('profile of a guest elsewhere: Join, through the host', (
      tester,
    ) async {
      await _pump(
        tester,
        FriendProfilePage(friendId: _matteo.id),
        state: _filipsRoom(),
        scroll: false,
      );
      expect(find.text('With you'), findsNothing);
      expect(find.text('Join'), findsOneWidget);
      expect(find.text('Listen with Matteo'), findsNothing);
    });
  });

  group('album page', () {
    final s = _filipsRoom();
    final together = {_filip.id, _matteo.id, 'me'};

    test('friends with me are not "listening now"', () {
      final out = albumFriendMatches(
        s,
        artist: 'Pavel Rook',
        album: 'Underpass',
      );
      expect(out.now, [_filip, _matteo]);
      final m = albumFriendMatches(
        s,
        artist: 'Pavel Rook',
        album: 'Underpass',
        together: together,
      );
      expect(m.isEmpty, isTrue);
      expect(
        artistFriendMatches(
          s,
          artist: 'Pavel Rook',
          together: together,
        ).isEmpty,
        isTrue,
      );
    });

    test('nor marked on its tracks', () {
      final out = albumTrackFriendMarks(
        s,
        artist: 'Pavel Rook',
        album: 'Underpass',
      );
      expect(out['Sans.']?.live, isTrue);
      final marks = albumTrackFriendMarks(
        s,
        artist: 'Pavel Rook',
        album: 'Underpass',
        together: together,
      );
      expect(marks.isEmpty, isTrue);
    });

    testWidgets('the line under the header says nothing about them', (
      tester,
    ) async {
      final m = albumFriendMatches(
        s,
        artist: 'Pavel Rook',
        album: 'Underpass',
        together: {_filip.id},
      );
      await _pump(tester, ListeningFriends(matches: m), state: s);
      expect(find.textContaining('Filip'), findsNothing);
      expect(find.textContaining('Matteo'), findsOneWidget);
    });
  });
}
