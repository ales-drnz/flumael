// The friends UI where it meets the rest of the app: Home's section (and
// its place in a saved order), the album page's line, the "wants to listen
// with you" sheet and the add-friend sheet.

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/person_shape.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/add_friend_sheet.dart';
import 'package:flumael/views/friends/friend_home_cards.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/friends/friends_screen.dart';
import 'package:flumael/views/friends/listening_friends.dart';
import 'package:flumael/views/home/friends_section.dart';
import 'package:flumael/views/home/home_section_state.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flumael/views/room/room_listener.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/hidden_controls.dart';
import 'friend_fakes.dart';

final _marco = friend(1, 'Marco');
final _giulia = friend(
  2,
  'Giulia',
  history: [
    FriendPlay(
      title: 'Settembre',
      artist: 'Neon Harbour, Luca Brandi',
      album: 'Il lungo inverno',
      atMs: DateTime.now()
          .subtract(const Duration(hours: 30))
          .millisecondsSinceEpoch,
    ),
  ],
);

FriendsState _withFriends({bool marcoPlays = true}) => FriendsState(
  loaded: true,
  data: FriendData(friends: [_marco, _giulia]),
  online: {
    if (marcoPlays)
      _marco.id: playing(
        'Marco',
        artist: 'Neon Harbour',
        album: 'Il Lungo Inverno (Deluxe Edition)',
      ),
  },
);

Future<FakeFriends> _pump(
  WidgetTester tester,
  Widget child, {
  FriendsState state = const FriendsState(loaded: true, settings: friendsOn),
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = FakeFriends(state);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [friendsControllerProvider.overrideWith(() => fake)],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

final _askTitle = find.textContaining(
  RegExp('marco wants to listen with you', caseSensitive: false),
);

void main() {
  group('Home order', () {
    Future<List<HomeSection>> sectionsFrom(List<String> saved) async {
      SharedPreferences.setMockInitialValues({'home_order': saved});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);
      return c.read(homeSettingsControllerProvider).sections;
    }

    test('a section the saved order does not have yet goes last', () async {
      expect(await sectionsFrom(['artists', 'friends', 'gone']), [
        HomeSection.artists,
        HomeSection.friends,
        HomeSection.forYou,
        HomeSection.shortcuts,
        HomeSection.because,
        HomeSection.recentlyAdded,
      ]);
    });

    test('with nothing saved it is the order they come in', () async {
      expect(await sectionsFrom([]), HomeSection.own);
    });
  });

  group('Home section', () {
    testWidgets('hidden without friends', (tester) async {
      HomeSectionStatus? status;
      await _pump(
        tester,
        Consumer(
          builder: (context, ref, _) {
            status = homeSectionState(ref, HomeSection.friends).status;
            return const SizedBox();
          },
        ),
      );
      // Home leaves an empty section out, title and all.
      expect(status, HomeSectionStatus.empty);
    });

    testWidgets('with room, the ones listening now, each with a way in', (
      tester,
    ) async {
      final sara = friend(3, 'Sara');
      final base = _withFriends();
      final state = base.copyWith(
        data: FriendData(friends: [sara, ...base.friends]),
        online: {
          ...base.online,
          sara.id: const FriendStatus(name: 'Sara'),
        },
      );
      await _pump(tester, const FriendsSection(), state: state, width: 900);
      expect(find.byType(FriendEntryTile), findsOneWidget);
      expect(find.text('Marco'), findsOneWidget);
      expect(find.text('Paper Ladles'), findsOneWidget);
      expect(find.text('Listen together'), findsOneWidget);
      expect(find.text('Friends listening'), findsOneWidget);
    });

    testWidgets('with room and nobody listening, who was heard of last', (
      tester,
    ) async {
      await _pump(
        tester,
        const FriendsSection(),
        state: _withFriends(marcoPlays: false),
        width: 900,
      );
      expect(find.byType(FriendEntryTile), findsNWidgets(2));
      expect(find.text('Friends listening'), findsNothing);
      expect(find.text('Settembre'), findsOneWidget);
      expect(find.text('Listen together'), findsNothing);
    });

    testWidgets("a card's cover is as far from its edge on every side", (
      tester,
    ) async {
      await _pump(
        tester,
        const FriendsSection(),
        state: _withFriends(),
        width: 900,
      );
      final tile = find.byType(FriendEntryTile).first;
      final card = tester.getRect(tile);
      final cover = tester.getRect(
        find.descendant(of: tile, matching: find.byType(FriendCover)),
      );
      expect(cover.size, const Size.square(60));
      expect(cover.left - card.left, FlumaelTokens.controlGap);
      expect(cover.top - card.top, FlumaelTokens.controlGap);
      // The card's own surface answers the tap, and is painted by it.
      final surface = tester.widget<Pressable>(
        find.descendant(of: tile, matching: find.byType(Pressable)).first,
      );
      expect(
        surface.fill,
        FlumaelTokens.of(
          tester.element(
            find.descendant(of: tile, matching: find.byType(FriendCover)),
          ),
        ).ground,
      );
      // The way in is as wide as the card.
      final join = tester.getRect(
        find.descendant(of: tile, matching: find.byType(FlumaelButton)),
      );
      expect(join.left, cover.left);
      expect(card.right - join.right, FlumaelTokens.controlGap);
      final badge = tester.getRect(
        find.descendant(of: tile, matching: find.byType(FriendAvatar)),
      );
      // The friend hangs out of the corner, as much on either side.
      expect(badge.right - cover.right, badge.bottom - cover.bottom);
      expect(badge.right, greaterThan(cover.right));
    });

    testWidgets('a friend is a petal while listening, a circle while paused', (
      tester,
    ) async {
      final fake = await _pump(
        tester,
        const FriendsSection(),
        state: _withFriends(),
        width: 900,
      );
      bool petal() => tester
          .widget<PersonShape>(
            find.descendant(
              of: find.byType(FriendEntryTile),
              matching: find.byType(PersonShape),
            ),
          )
          .listening;
      expect(petal(), isTrue);
      fake.value = fake.state.copyWith(
        online: {
          _marco.id: const FriendStatus(
            name: 'Marco',
            nowPlaying: FriendNowPlaying(title: 'Paper Ladles', playing: false),
          ),
        },
      );
      await tester.pumpAndSettle();
      expect(petal(), isFalse);
      expect(find.byKey(const ValueKey('live_mark_paused')), findsOneWidget);
    });

    testWidgets('on a phone everyone, the ones listening first', (
      tester,
    ) async {
      await _pump(tester, const FriendsSection(), state: _withFriends());
      expect(find.byType(FriendBubble), findsNWidgets(2));
      expect(find.byType(FriendEntryTile), findsNothing);
      final marco = tester.getTopLeft(find.text('Marco'));
      final giulia = tester.getTopLeft(find.text('Giulia'));
      expect(marco.dx, lessThan(giulia.dx));
      expect(find.text('Paper Ladles'), findsOneWidget);
    });

    testWidgets(
      'a card reads what the friend plays, and the way in is a button',
      (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(
          tester,
          const FriendsSection(),
          state: _withFriends(),
          width: 900,
        );
        // The card says more than the friend's name: the track, "now", and a
        // way in.
        final marco = find.semantics.byLabel(RegExp('^Marco'));
        expect(marco, findsOne);
        expect(marco.evaluate().single.label, contains('Paper Ladles'));
        final join = find.semantics.byLabel('Listen together');
        expect(join, findsOne);
        expect(
          join.evaluate().single.getSemanticsData().hasAction(
            SemanticsAction.tap,
          ),
          isTrue,
        );
        expect(labelledPressablesHidingControls(tester), isEmpty);
        handle.dispose();
      },
    );

    testWidgets('the Friends page rows read more than a name', (tester) async {
      final handle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final fake = FakeFriends(_withFriends());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [friendsControllerProvider.overrideWith(() => fake)],
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: FriendsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Activity: Marco live (with his join button), Giulia's last listen.
      final marco = find.semantics.byLabel(RegExp('^Marco'));
      expect(marco, findsOne);
      expect(marco.evaluate().single.label, contains('Paper Ladles'));
      final giulia = find.semantics.byLabel(RegExp('^Giulia'));
      expect(giulia, findsOne);
      expect(giulia.evaluate().single.label, contains('Settembre'));
      expect(labelledPressablesHidingControls(tester), isEmpty);
      handle.dispose();
    });
  });

  group('album matching', () {
    test('edition notes and a featured artist still match', () {
      final m = albumFriendMatches(
        _withFriends(),
        artist: 'Neon Harbour',
        album: 'Il lungo inverno',
      );
      expect(m.now.map((f) => f.name), ['Marco']);
      expect(m.past.map((p) => p.$1.name), ['Giulia']);
    });

    test('another album, or another artist, does not', () {
      expect(
        albumFriendMatches(
          _withFriends(),
          artist: 'Neon Harbour',
          album: 'Glass',
        ).isEmpty,
        isTrue,
      );
      expect(
        albumFriendMatches(
          _withFriends(),
          artist: 'Marta Ferrante',
          album: 'Il lungo inverno',
        ).isEmpty,
        isTrue,
      );
    });

    test('sameAlbumKey', () {
      expect(sameAlbumKey('neonharbour|x', 'neonharbourlucabrandi|x'), isTrue);
      expect(sameAlbumKey('|x', 'anyone|x'), isTrue);
      expect(sameAlbumKey('a|x', 'b|x'), isFalse);
      expect(sameAlbumKey('a|x', 'a|y'), isFalse);
    });

    testWidgets('the line says who and offers to listen with them', (
      tester,
    ) async {
      final s = _withFriends();
      await _pump(
        tester,
        ListeningFriends(
          matches: albumFriendMatches(
            s,
            artist: 'Neon Harbour',
            album: 'Il lungo inverno',
          ),
        ),
        state: s,
        width: 900,
      );
      expect(find.text('Marco is listening now'), findsOneWidget);
      expect(find.text('Giulia played it yesterday'), findsOneWidget);
      expect(find.text('Listen with Marco'), findsOneWidget);
    });

    testWidgets('narrow, the offer is a round button named for the friend', (
      tester,
    ) async {
      final s = _withFriends();
      await _pump(
        tester,
        ListeningFriends(
          matches: albumFriendMatches(
            s,
            artist: 'Neon Harbour',
            album: 'Il lungo inverno',
          ),
        ),
        state: s,
      );
      expect(find.text('Listen with Marco'), findsNothing);
      expect(find.byTooltip('Listen with Marco'), findsOneWidget);
    });

    testWidgets('only past listens: no button', (tester) async {
      final s = _withFriends(marcoPlays: false);
      await _pump(
        tester,
        ListeningFriends(
          matches: albumFriendMatches(
            s,
            artist: 'Neon Harbour',
            album: 'Il lungo inverno',
          ),
        ),
        state: s,
      );
      expect(find.text('Giulia played it yesterday'), findsOneWidget);
      expect(find.textContaining('Listen with'), findsNothing);
      // One line alone stands on the middle of the picture.
      expect(
        tester.getCenter(find.text('Giulia played it yesterday')).dy,
        closeTo(tester.getCenter(find.byType(FriendAvatar)).dy, 0.6),
      );
    });
  });

  group('artist and track matching', () {
    FriendPlay play(String title, String artist, String album, int hoursAgo) =>
        FriendPlay(
          title: title,
          artist: artist,
          album: album,
          atMs: DateTime.now()
              .subtract(Duration(hours: hoursAgo))
              .millisecondsSinceEpoch,
        );

    test('an artist is found in a shared credit, not inside a word', () {
      final s = FriendsState(
        data: FriendData(
          friends: [
            friend(1, 'Marco', history: [play('A', 'Fairground', 'X', 1)]),
            friend(
              2,
              'Giulia',
              history: [play('B', 'Neon Harbour feat. Air', 'Y', 2)],
            ),
          ],
        ),
      );
      final m = artistFriendMatches(s, artist: 'Air');
      expect(m.past.map((p) => p.$1.name), ['Giulia']);
      expect(artistFriendMatches(s, artist: 'Neon Harbour').isEmpty, isFalse);
      expect(artistFriendMatches(s, artist: 'Harbour').isEmpty, isTrue);
    });

    test('a track mark: playing now beats a later listen, else the latest', () {
      final s = FriendsState(
        data: FriendData(
          friends: [
            _marco,
            friend(
              3,
              'Sara',
              history: [
                play('Paper Ladles', 'Neon Harbour', 'Il lungo inverno', 1),
                play('Settembre', 'Neon Harbour', 'Il lungo inverno', 2),
              ],
            ),
            _giulia, // Settembre, 30 h ago.
          ],
        ),
        online: _withFriends().online, // Marco: Paper Ladles, now.
      );
      final marks = albumTrackFriendMarks(
        s,
        artist: 'Neon Harbour',
        album: 'Il lungo inverno',
      );
      expect(marks['Paper Ladles']!.friend.name, 'Marco');
      expect(marks['Paper Ladles']!.live, isTrue);
      expect(marks['Settembre']!.friend.name, 'Sara');
      expect(marks['Miraggi'], isNull);
    });

    testWidgets('the mark reads "Marco, now" where there is room', (
      tester,
    ) async {
      await _pump(
        tester,
        TrackFriendMarkView(mark: TrackFriendMark(_marco, live: true)),
        width: 1280,
      );
      expect(find.text('Marco, now'), findsOneWidget);
    });
  });

  group('a friend asks to listen', () {
    Future<FakeFriends> ask(WidgetTester tester) async {
      final fake = await _pump(
        tester,
        const RoomListener(child: SizedBox(height: 400)),
        state: _withFriends(),
      );
      fake.value = fake.state.copyWith(
        joinAsks: [FriendJoinAsk(_marco.id, 'Marco', 4)],
      );
      await tester.pumpAndSettle();
      expect(_askTitle, findsOneWidget);
      return fake;
    }

    testWidgets('Open the room accepts', (tester) async {
      final fake = await ask(tester);
      await tester.tap(find.text('Open room'));
      await tester.pumpAndSettle();
      expect(fake.calls, ['accept ${_marco.id}']);
    });

    testWidgets('Decline declines', (tester) async {
      final fake = await ask(tester);
      await tester.tap(find.text('Decline'));
      await tester.pumpAndSettle();
      expect(fake.calls, ['decline ${_marco.id}']);
    });

    testWidgets('dismissing the sheet is a no, not silence', (tester) async {
      final fake = await ask(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(_askTitle, findsNothing);
      expect(fake.calls, ['decline ${_marco.id}']);
    });
  });

  group('sheets', () {
    testWidgets('add: a bad address and an address nobody answers at', (
      tester,
    ) async {
      await _pump(tester, const AddFriendSheet());
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text("Enter a friend's address or link."), findsOneWidget);
      await tester.enterText(find.byType(EditableText), '192.168.1.5');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('No answer from that address.'), findsOneWidget);
    });

    test('friend links and addresses', () {
      final link = parseFriendAddress(
        'flumael://friend?h=192.168.1.5,100.64.0.2&p=47400',
      )!;
      expect(link.map((a) => '${a.host}:${a.port}'), [
        '192.168.1.5:47400',
        '100.64.0.2:47400',
      ]);
      expect(parseFriendAddress('192.168.1.5')!.single.port, friendDefaultPort);
      expect(parseFriendAddress('192.168.1.5:5000')!.single.port, 5000);
      expect(parseFriendAddress(''), isNull);
      expect(friendLinkId('flumael://friend?h=1.2.3.4&p=1&i=abc'), 'abc');
      expect(friendLinkId('flumael://friend?h=1.2.3.4&p=1'), isNull);
      expect(friendLinkId('192.168.1.5'), isNull);
    });
  });
}
