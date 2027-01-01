// Settings → Sharing: who this device is to others, and what friends and
// Discord see, each in a card with a picture of it.

import 'dart:math' as math;

import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/sharing_rules.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/discord/discord_presence_service.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/flumael/look_cards.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/people/fingerprint.dart';
import 'package:flumael/shared/widgets/people/qr_square.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/sharing/seen_pictures.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';

class _LinkFriends extends FakeFriends {
  @override
  Future<String?> myLink() async => 'flumael://friend?h=192.168.1.20&p=47322';
}

late RoomIdentity _me;

const _green = Color(0xFF2E7D32);
const _bothOn = <String, Object>{
  DiscordPresenceService.enabledPrefKey: true,
  DiscordPresenceService.agePrefKey: true,
};
const _track = PlayableTrack(
  track: MediaEntity(
    id: 't',
    name: 'Paper Ladles',
    type: MediaItemType.song,
    artist: 'Meridian',
  ),
  mediaId: 'http://srv/t',
  playSessionId: 's',
  playbackSource: 'Streaming',
);

class _Player extends PlayerController {
  _Player(this.on);
  final bool on;

  @override
  Stream<PlaybackSnapshot> build() =>
      Stream.value(PlaybackSnapshot(playing: on, playWhenReady: on));
}

Future<(ProviderContainer, FakeFriends)> _pump(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  double width = 390,
  double textScale = 1,
  bool discord = true,
  PlayableTrack? track,
  bool playing = true,
  FakeFriends? friends,
}) async {
  SharedPreferences.setMockInitialValues({...friendsOnPrefs, ...prefs});
  final stored = await SharedPreferences.getInstance();
  tester.view.physicalSize = Size(width, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  friends ??= _LinkFriends();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(stored),
      friendsControllerProvider.overrideWith(() => friends!),
      roomIdentityProvider.overrideWith((ref) async => _me),
      currentTrackProvider.overrideWith((ref) => Stream.value(track)),
      currentServerIdProvider.overrideWithValue('srv'),
      playerControllerProvider.overrideWith(() => _Player(playing)),
      coverColorProvider.overrideWith((ref, _) async => _green),
      artworkBytesProvider.overrideWith((ref, _) async => null),
      roomHostProvider.overrideWith(FakeRoomHost.new),
      roomGuestProvider.overrideWith(FakeRoomGuest.new),
      discordPresenceServiceProvider.overrideWithValue(
        DiscordPresenceService(
          account: DiscordAccount(stored),
          supported: true,
          needsAccount: false,
        ),
      ),
    ],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: child!,
        ),
        home: SharingPage(withDiscord: discord),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (c, friends);
}

Finder _switch(String label) => find.byWidgetPredicate(
  (w) => w is FlumaelSwitch && w.semanticLabel == label,
);

void main() {
  setUpAll(() async => _me = await RoomIdentity.ephemeral());

  testWidgets('Friends is turned on once the rules are accepted', (
    tester,
  ) async {
    final (c, friends) = await _pump(
      tester,
      prefs: {SharingRules.prefKey: false},
      friends: FakeFriends(const FriendsState(loaded: true)),
    );
    final l10n = AppLocalizations.of(tester.element(find.byType(SharingPage)));
    Future<void> press(Finder what) async {
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    await press(_switch(l10n.friendsEnabled));
    expect(find.text(l10n.rulesContentBody), findsOneWidget);
    await press(find.text(l10n.commonCancel));
    expect(friends.calls, isEmpty);
    expect(c.read(sharingRulesProvider), isFalse);

    await press(_switch(l10n.friendsEnabled));
    await press(find.text(l10n.rulesAccept));
    expect(c.read(friendsControllerProvider).settings.enabled, isTrue);

    await press(_switch(l10n.friendsEnabled));
    await press(_switch(l10n.friendsEnabled));
    expect(find.text(l10n.rulesContentBody), findsNothing);
    expect(c.read(friendsControllerProvider).settings.enabled, isTrue);
  });

  testWidgets('who is blocked has a page, and can be let back', (tester) async {
    const ada = BlockedPerson(
      id: 'ada',
      name: 'Ada',
      color: 2,
      device: 'Pixel',
      atMs: 1000,
    );
    final (_, friends) = await _pump(
      tester,
      friends: FakeFriends(
        const FriendsState(
          loaded: true,
          settings: friendsOn,
          data: FriendData(blocked: [ada]),
        ),
      ),
    );
    final l10n = AppLocalizations.of(tester.element(find.byType(SharingPage)));
    await tester.tap(find.text(l10n.blockedPeople));
    await tester.pumpAndSettle();
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text(l10n.blockedPeopleHelp), findsOneWidget);

    // Who was let back stays there, for a slip.
    await tester.tap(find.text(l10n.blockUndo));
    await tester.pumpAndSettle();
    expect(friends.calls, ['unblock ada']);
    expect(find.text(l10n.blockedNoLonger), findsOneWidget);
    await tester.tap(find.text(l10n.blockPerson));
    await tester.pumpAndSettle();
    expect(friends.calls, ['unblock ada', 'block ada']);
    expect(find.text(l10n.blockUndo), findsOneWidget);
  });

  testWidgets('the link is copied', (tester) async {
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
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(tester);
    final button = find.byKey(const ValueKey('sharing_send_link'));
    final width = tester.getSize(button).width;
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(copied, startsWith('flumael://friend?'));
    // Said where it was pressed, and for two seconds.
    Finder says(String word) =>
        find.descendant(of: button, matching: find.text(word));
    expect(says('Copied'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.getSize(button).width, width);
    await tester.pump(const Duration(seconds: 2));
    expect(says('Copied'), findsNothing);
    expect(tester.getSize(button).width, width);
    debugDefaultTargetPlatformOverride = null;
  });

  for (final (width, scale) in [(360.0, 1.0), (360.0, 2.0), (1100.0, 1.0)]) {
    testWidgets(
      'its code unfolds under who one is (${width.round()}, $scale)',
      (tester) async {
        await _pump(tester, width: width, textScale: scale);
        expect(find.byType(QrSquare), findsNothing);
        await tester.tap(find.byTooltip('Show the QR code'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.widget<QrSquare>(find.byType(QrSquare)).text,
          startsWith('flumael://friend?'),
        );
      },
    );
  }

  testWidgets('a private session is one switch', (tester) async {
    final (_, fake) = await _pump(tester);
    await tester.ensureVisible(_switch('Private session'));
    await tester.tap(_switch('Private session'));
    await tester.pumpAndSettle();
    expect(fake.state.settings.privateSession, isTrue);
  });

  /// What stands in the card of [key].
  Finder inCard(String key, Finder f) =>
      find.descendant(of: find.byKey(ValueKey('sharing_$key')), matching: f);

  /// The fill of the picture in the card of [key].
  Color fill(WidgetTester tester, String key) =>
      (tester
                  .widget<AnimatedContainer>(
                    inCard(key, find.byType(AnimatedContainer)).first,
                  )
                  .decoration!
              as BoxDecoration)
          .color!;

  testWidgets('friends off greys what they would see; the switch stays live', (
    tester,
  ) async {
    final (_, fake) = await _pump(tester, track: _track);
    final friends = inCard('friends', _switch('Friends'));
    expect(inCard('friends', find.text('Listening now')), findsOneWidget);
    final coloured = fill(tester, 'friends');
    await tester.tap(friends);
    await tester.pumpAndSettle();
    expect(fake.state.settings.enabled, isFalse);
    bool live(String label) =>
        tester.widget<FlumaelSwitch>(_switch(label)).onChanged != null;
    expect(live('Be found on this network'), isFalse);
    // Discord is off as well: there is nothing to hide.
    expect(live('Private session'), isFalse);
    expect(
      inCard('friends', find.text('Off, nobody sees you')),
      findsOneWidget,
    );
    expect(fill(tester, 'friends'), isNot(coloured));
    expect(_switch('Friends'), findsOneWidget);
    // Back on from the same switch.
    await tester.tap(friends);
    await tester.pumpAndSettle();
    expect(fake.state.settings.enabled, isTrue);
    expect(fill(tester, 'friends'), coloured);
  });

  testWidgets('both cards show the song, in its colour', (tester) async {
    await _pump(tester, prefs: _bothOn, track: _track);
    for (final (card, state) in [
      ('friends', 'Listening now'),
      ('discord', 'Listening to Flumael'),
    ]) {
      expect(inCard(card, find.text('Paper Ladles')), findsOneWidget);
      expect(inCard(card, find.text('Meridian')), findsOneWidget);
      expect(inCard(card, find.text(state)), findsOneWidget);
      expect(
        fill(tester, card),
        FlumaelTokens.cover(_green, Brightness.light).onContainer.ground,
      );
    }
  });

  testWidgets('paused, each says what the others see', (tester) async {
    await _pump(tester, prefs: _bothOn, track: _track, playing: false);
    expect(inCard('friends', find.text('Paused')), findsOneWidget);
    // Discord shows nothing meanwhile: its picture is grey.
    expect(
      fill(tester, 'discord'),
      FlumaelTokens.light.surfaceContainerHighest,
    );
    expect(
      fill(tester, 'friends'),
      isNot(FlumaelTokens.light.surfaceContainerHighest),
    );
    expect(
      inCard('discord', find.text('Shown only while it plays')),
      findsOneWidget,
    );
  });

  testWidgets('with nothing playing the song is an invented one', (
    tester,
  ) async {
    await _pump(tester, prefs: _bothOn);
    expect(find.text('Song title'), findsNWidgets(2));
    expect(inCard('friends', find.byType(ExampleCover)), findsOneWidget);
  });

  testWidgets('a private session greys both, and says so', (tester) async {
    await _pump(tester, prefs: _bothOn, track: _track);
    await tester.tap(_switch('Private session'));
    await tester.pumpAndSettle();
    for (final card in ['friends', 'discord']) {
      expect(
        inCard(card, find.text('Hidden, the session is private')),
        findsOneWidget,
      );
      expect(
        fill(tester, card),
        FlumaelTokens.light.surfaceContainerHighest,
        reason: card,
      );
    }
  });

  testWidgets('side by side the cards are as tall as each other; one under '
      'the other where narrow', (tester) async {
    Rect card(String key) =>
        tester.getRect(find.byKey(ValueKey('sharing_$key')));
    await _pump(tester, prefs: _bothOn, width: 900);
    expect(card('friends').top, card('discord').top);
    expect(card('friends').height, card('discord').height);
    expect(card('friends').width, card('discord').width);
    Size picture(String key) =>
        tester.getSize(inCard(key, find.byType(SeenPicture)));
    expect(picture('friends'), picture('discord'));
    // Private session over both, from end to end.
    final over = card('private_session');
    expect(over.bottom, lessThan(card('friends').top));
    expect(over.left, card('friends').left);
    expect(over.right, card('discord').right);
    // Their one more choice at one height.
    expect(
      tester.getCenter(_switch('Be found on this network')).dy,
      tester.getCenter(_switch('Show the names of who is in the room')).dy,
    );

    await _pump(tester, prefs: _bothOn);
    expect(card('discord').top, greaterThan(card('friends').bottom));
    expect(card('discord').left, card('friends').left);
  });

  // Wide enough for the choices to take one line each.
  testWidgets('what a card holds is 16 from its edges', (tester) async {
    await _pump(tester, prefs: _bothOn, width: 1600, track: _track);
    for (final (key, choice) in [
      ('friends', 'Be found on this network'),
      ('discord', 'Show the names of who is in the room'),
    ]) {
      final card = tester.getRect(find.byKey(ValueKey('sharing_$key')));
      final mark = tester.getRect(inCard(key, find.byType(IconMark)));
      expect(mark.top - card.top, 16);
      expect(mark.left - card.left, 16);
      final last = tester.getRect(_switch(choice));
      // Its words may take two lines, and are then the taller.
      final words = tester.getRect(inCard(key, find.text(choice)));
      final foot = math.max(
        last.center.dy + FlumaelSwitch.height / 2,
        words.bottom,
      );
      expect(card.bottom - foot, moreOrLessEquals(16));
      expect(card.right - last.right, 16);
    }
  });

  testWidgets('a build without Discord has the friends alone, all wide', (
    tester,
  ) async {
    await _pump(tester, prefs: _bothOn, width: 900, discord: false);
    expect(find.text('Discord'), findsNothing);
    expect(find.text('Discord account'), findsNothing);
    final friends = tester.getRect(
      find.byKey(const ValueKey('sharing_friends')),
    );
    final over = tester.getRect(
      find.byKey(const ValueKey('sharing_private_session')),
    );
    expect(friends.left, over.left);
    expect(friends.right, over.right);
  });

  testWidgets('the remembered devices are not here', (tester) async {
    final (c, _) = await _pump(tester);
    await c
        .read(roomSettingsControllerProvider.notifier)
        .remember(
          const RememberedDevice(
            id: 'giulia',
            name: 'Giulia',
            color: 2,
            permissions: RoomPermissions.canAdd,
          ),
        );
    await tester.pumpAndSettle();
    expect(find.text('Giulia'), findsNothing);
  });

  for (final width in [390.0, 900.0]) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('nothing overflows at ${width.round()}, text × $scale', (
        tester,
      ) async {
        await _pump(
          tester,
          prefs: _bothOn,
          track: _track,
          width: width,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(_switch('Private session'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the fingerprint is compact, and nothing overflows at 390', (
    tester,
  ) async {
    await _pump(tester);
    expect(tester.takeException(), isNull);
    final shapes = find.descendant(
      of: find.byType(FingerprintSymbols),
      matching: find.byType(CustomPaint),
    );
    expect(shapes, findsNWidgets(8));
    expect(
      tester.getRect(shapes.at(3)).right - tester.getRect(shapes.at(0)).left,
      4 * 22 + 3 * 6,
    );
  });
}
