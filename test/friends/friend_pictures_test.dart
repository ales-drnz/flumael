// What a friend looks like and plays: covers on every card and row (a listen of
// days ago and a friend offline included, read back from disk), the pause glyph
// and the still bars in the status, and the profile picture picked in Friends →
// Your profile.

import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/friends/friend_entries.dart';
import 'package:flumael/views/friends/friend_home_cards.dart';
import 'package:flumael/views/friends/friend_profile_page.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/friends/my_avatar_editor.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/real_fonts.dart';
import 'friend_fakes.dart';

const _oldCover = '0123456789abcdef';
const _nowCover = 'fedcba9876543210';
final _hour = DateTime.now().millisecondsSinceEpoch - 6 * 3600000;

/// Dante, offline, last seen six hours ago with a listen whose cover is on
/// disk, and what he was playing then.
Friend _dante() => Friend(
  publicKey: friendKey(3),
  name: 'Dante',
  lastSeenMs: _hour,
  history: [
    FriendPlay(
      title: 'Numb Bears',
      artist: 'Of Monsters and Men',
      atMs: _hour,
      coverKey: _oldCover,
    ),
    FriendPlay(title: 'Older', atMs: _hour - 1000),
  ],
  lastNowPlaying: const FriendNowPlaying(
    title: 'Numb Bears',
    artist: 'Of Monsters and Men',
    coverKey: _oldCover,
  ),
);

/// Home's tile for [f].
Widget _card(Friend f, {bool live = false}) => Center(
  child: FriendEntryTile(entry: FriendSolo(f, live: live)),
);

late RoomIdentity _me;

Future<FakeFriends> _pump(
  WidgetTester tester,
  Widget child, {
  required FriendsState state,
  double width = 390,
  double height = 1400,
  double density = 1,
  Map<String, Uint8List> covers = const {},
  Map<String, Uint8List> avatars = const {},
}) async {
  tester.view.physicalSize = Size(width, height) * density;
  tester.view.devicePixelRatio = density;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final friends = FakeFriends(state)
    ..coversOnDisk.addAll(covers)
    ..avatarsOnDisk.addAll(avatars);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      friendsControllerProvider.overrideWith(() => friends),
      roomIdentityProvider.overrideWith((ref) async => _me),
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
        home: Scaffold(body: child),
      ),
    ),
  );
  // Disk reads are async: let them land.
  await tester.pump();
  await tester.pump();
  return friends;
}

Finder _coverImage(Finder within) => find.descendant(
  of: within,
  matching: find.byKey(const ValueKey('friend_cover_image')),
);

void main() {
  setUpAll(() async => _me = await RoomIdentity.ephemeral());

  group('covers', () {
    testWidgets('Home card: an offline friend shows the last listen\'s cover', (
      tester,
    ) async {
      final dante = _dante();
      await _pump(
        tester,
        _card(dante),
        state: FriendsState(loaded: true, data: FriendData(friends: [dante])),
        covers: {_oldCover: onePixelPng},
      );
      expect(find.text('Numb Bears'), findsOneWidget);
      expect(_coverImage(find.byType(FriendEntryTile)), findsOneWidget);
      expect(find.byIcon(AppIcons.music_note), findsNothing);
    });

    testWidgets('a cover is decoded for the screen it is on', (tester) async {
      for (final (density, pixels) in [(1.0, 64), (3.0, 192)]) {
        await _pump(
          tester,
          const FriendCover(coverKey: _oldCover),
          state: const FriendsState(loaded: true),
          covers: {_oldCover: onePixelPng},
          density: density,
        );
        final image = tester.widget<Image>(
          _coverImage(find.byType(FriendCover)),
        );
        expect((image.image as ResizeImage).width, pixels);
      }
    });

    testWidgets('no cover on disk: the note stands in', (tester) async {
      final dante = _dante();
      await _pump(
        tester,
        _card(dante),
        state: FriendsState(loaded: true, data: FriendData(friends: [dante])),
      );
      expect(_coverImage(find.byType(FriendEntryTile)), findsNothing);
      expect(find.byIcon(AppIcons.music_note), findsOneWidget);
    });

    testWidgets('profile, offline: "Last time" and the listens have '
        'their covers', (tester) async {
      final dante = _dante();
      await _pump(
        tester,
        FriendProfilePage(friendId: dante.id),
        state: FriendsState(loaded: true, data: FriendData(friends: [dante])),
        width: 900,
        covers: {_oldCover: onePixelPng},
      );
      await tester.pumpAndSettle();
      // The last-known track, the week's artist and the history entry with
      // a key.
      expect(_coverImage(find.byType(FriendProfilePage)), findsNWidgets(3));
      // The listen without a key keeps the note.
      expect(find.byIcon(AppIcons.music_note), findsOneWidget);
      // Offline: the last track's mark is the still one, never "paused".
      expect(find.byKey(const ValueKey('live_mark_paused')), findsNothing);
      expect(tester.widget<LiveMark>(find.byType(LiveMark)).idle, isTrue);
    });

    testWidgets('a cover arriving later replaces the note', (tester) async {
      final dante = _dante();
      final friends = await _pump(
        tester,
        _card(dante),
        state: FriendsState(loaded: true, data: FriendData(friends: [dante])),
      );
      expect(_coverImage(find.byType(FriendEntryTile)), findsNothing);
      friends.coversOnDisk[_oldCover] = onePixelPng;
      // As the controller announces a received cover.
      friends.announcePicture(_oldCover);
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }
      expect(_coverImage(find.byType(FriendEntryTile)), findsOneWidget);
    });
  });

  group('presence', () {
    FriendsState online(Friend f, {bool playing = true, bool now = true}) =>
        FriendsState(
          loaded: true,
          data: FriendData(friends: [f]),
          online: {
            f.id: FriendStatus(
              name: f.name,
              nowPlaying: now
                  ? FriendNowPlaying(
                      title: 'Vetri',
                      playing: playing,
                      coverKey: _nowCover,
                    )
                  : null,
            ),
          },
        );

    testWidgets('paused: a pause glyph in the same slot', (tester) async {
      final marco = friend(1, 'Marco');
      await _pump(
        tester,
        _card(marco, live: true),
        state: online(marco, playing: false),
        covers: {_nowCover: onePixelPng},
      );
      expect(find.byKey(const ValueKey('live_mark_paused')), findsOneWidget);
      expect(find.byKey(const ValueKey('live_mark_playing')), findsNothing);
      expect(
        tester.getSize(find.byType(LiveMark)),
        const Size(LiveMark.width, LiveMark.height),
      );
      // The live cover is shown too.
      expect(_coverImage(find.byType(FriendEntryTile)), findsOneWidget);
    });

    testWidgets('playing: the mark says so, and nothing ticks', (tester) async {
      final marco = friend(1, 'Marco');
      await _pump(
        tester,
        FriendProfilePage(friendId: marco.id),
        state: online(marco),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('live_mark_playing')), findsOneWidget);
      expect(find.byKey(const ValueKey('live_mark_paused')), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('profile picture', () {
    testWidgets('picked, stored, shown; removed, back to the initial', (
      tester,
    ) async {
      var picks = 0;
      final friends = await _pump(
        tester,
        Center(
          child: MyAvatarEditor(
            key: const ValueKey('profile_avatar'),
            name: 'Alex',
            color: 0,
            size: 72,
            pickImage: () async {
              picks++;
              return onePixelPng;
            },
          ),
        ),
        state: const FriendsState(loaded: true),
        height: 2400,
      );
      await tester.pumpAndSettle();
      RoomAvatar header() => tester.widget<RoomAvatar>(
        find.descendant(
          of: find.byKey(const ValueKey('profile_avatar')),
          matching: find.byType(RoomAvatar),
        ),
      );
      expect(header().image, isNull);
      // With none yet the pencil goes straight to the picker.
      final pencil = find.byKey(const ValueKey('profile_picture_edit'));
      await tester.tap(pencil);
      await tester.pumpAndSettle();
      expect(picks, 1);
      expect(friends.calls, contains('avatar ${onePixelPng.length}'));
      expect(header().image, onePixelPng);

      await tester.tap(pencil);
      await tester.pumpAndSettle();
      expect(picks, 1, reason: 'it asks first');
      await tester.tap(find.byKey(const ValueKey('profile_picture_change')));
      await tester.pumpAndSettle();
      expect(picks, 2);

      await tester.tap(pencil);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile_picture_remove')));
      await tester.pumpAndSettle();
      expect(friends.calls, contains('remove avatar'));
      expect(header().image, isNull);
    });

    testWidgets('a file that is too large says so', (tester) async {
      final friends = await _pump(
        tester,
        Center(
          child: MyAvatarEditor(
            name: 'Alex',
            color: 0,
            size: 72,
            pickImage: () async => throw MyAvatarEditor.tooLarge,
          ),
        ),
        state: const FriendsState(loaded: true),
        height: 2400,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile_picture_edit')));
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(MyAvatarEditor)),
      );
      expect(find.text(l10n.profilePictureTooLarge), findsOneWidget);
      expect(friends.calls.where((c) => c.startsWith('avatar')), isEmpty);
    });

    testWidgets('a friend\'s picture shows on their card', (tester) async {
      final marco = Friend(
        publicKey: friendKey(1),
        name: 'Marco',
        avatarKey: _oldCover,
      );
      await _pump(
        tester,
        _card(marco),
        state: FriendsState(loaded: true, data: FriendData(friends: [marco])),
        avatars: {_oldCover: onePixelPng},
      );
      final avatar = tester.widget<RoomAvatar>(
        find.byWidgetPredicate((w) => w is RoomAvatar && w.name == 'Marco'),
      );
      expect(avatar.image, onePixelPng);
    });
  });

  group('Sharing lays out', () {
    setUpAll(loadRealFonts);

    for (final width in [390.0, 900.0, 1280.0]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('at ${width.round()} × $scale', (tester) async {
          await _pump(
            tester,
            MediaQuery.withClampedTextScaling(
              minScaleFactor: scale,
              maxScaleFactor: scale,
              child: const SharingPage(),
            ),
            state: const FriendsState(loaded: true),
            width: width,
            height: 3000,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // The link, the private session, then what others see, one under
          // the other.
          final tops = [
            tester.getRect(find.byKey(const ValueKey('sharing_send_link'))),
            for (final key in ['sharing_private_session', 'sharing_friends'])
              tester.getRect(find.byKey(ValueKey(key))),
          ];
          for (var i = 1; i < tops.length; i++) {
            expect(tops[i].top, greaterThan(tops[i - 1].bottom));
          }
        });
      }
    }
  });
}
