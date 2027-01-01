// A flumael:// link the system gives the app: anyone can write one, so what is
// not one of the app's own is dropped, and what is only fills a form in.

import 'dart:io';

import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/link_listener.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/app_links.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/friends/add_friend_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friends/friend_fakes.dart';

const _friend = 'flumael://friend?h=192.168.1.20&p=47322&i=abc';
const _room = 'flumael://join?h=192.168.1.20&p=47321&c=K7Q2M9';

void main() {
  group('what is a link', () {
    test('a friend and a room, with or without a slash', () {
      expect(AppLink.parse(_friend)!.kind, AppLinkKind.friend);
      expect(AppLink.parse(_room)!.kind, AppLinkKind.join);
      expect(
        AppLink.parse('flumael://friend/?h=192.168.1.20')!.text,
        'flumael://friend?h=192.168.1.20',
      );
    });

    test('nothing else', () {
      for (final bad in [
        null,
        '',
        'https://friend?h=1.2.3.4',
        'flumael://settings?h=1.2.3.4',
        'flumael://friend',
        'flumael://friend?h=',
        'flumael://friend/there?h=1.2.3.4',
        'flumael://friend?h=1.2.3.4 --flag',
        'flumael://friend?h=1.2.3.4\u202e',
        'flumael://friend?h=%ff%fe',
        'flumael://friend?h=${'1' * AppLink.maxLength}',
      ]) {
        expect(AppLink.parse(bad), isNull, reason: '$bad');
      }
    });

    test('its addresses are few, and its port a port', () {
      expect(parseFriendAddress('flumael://friend?h=%ff'), isNull);
      expect(RoomAddress.parse('flumael://join?h=%ff'), isNull);
      final many = List.generate(500, (i) => '10.0.0.$i').join(',');
      final read = RoomAddress.parse('flumael://join?h=$many&p=99999')!;
      expect(read.addresses, hasLength(16));
      expect(read.addresses.first, const RoomAddress('10.0.0.0'));
    });
  });

  group('opening one', () {
    const channel = MethodChannel('flumael/links');
    String? waiting;
    late FakeFriends friends;
    late FakeRoomGuest guest;
    late ProviderContainer c;

    Future<void> open(WidgetTester tester, {FriendsState? state}) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        final link = waiting;
        waiting = null;
        return call.method == 'take' ? link : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      friends = state == null ? FakeFriends() : FakeFriends(state);
      guest = FakeRoomGuest();
      c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          friendsControllerProvider.overrideWith(() => friends),
          roomHostProvider.overrideWith(FakeRoomHost.new),
          roomGuestProvider.overrideWith(() => guest),
        ],
      );
      addTearDown(c.dispose);
      addTearDown(() => playerViewRequests.value = null);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const LinkListener(child: Scaffold()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// One that comes while the app is open.
    Future<void> comes(WidgetTester tester, String link) async {
      waiting = link;
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('link')),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    testWidgets("a friend's that started the app fills the page in", (
      tester,
    ) async {
      waiting = _friend;
      await open(tester);
      expect(find.byType(AddFriendSheet), findsOneWidget);
      expect(find.text(_friend), findsOneWidget);
      // Nothing was asked of anyone.
      expect(friends.calls, isEmpty);
      // Another does not open a second page over it.
      await comes(tester, _friend);
      expect(find.byType(AddFriendSheet), findsOneWidget);
    });

    testWidgets('with Friends off it does not turn them on', (tester) async {
      await open(tester, state: const FriendsState(loaded: true));
      await comes(tester, _friend);
      expect(find.text('Turn on'), findsOneWidget);
      expect(friends.state.settings.enabled, isFalse);
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept and continue'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(_friend), findsOneWidget);
    });

    testWidgets("a room's opens the page that joins one, and joins none", (
      tester,
    ) async {
      await open(tester);
      await comes(tester, _room);
      expect(playerViewRequests.value, PlayerView.room);
      expect(c.read(roomLinkProvider), _room);
      expect(guest.calls, isEmpty);
    });

    testWidgets('what is not a link does nothing', (tester) async {
      await open(tester);
      await comes(tester, 'flumael://erase?h=1.2.3.4');
      expect(find.byType(AddFriendSheet), findsNothing);
      expect(playerViewRequests.value, isNull);
    });
  });

  // Checked here because no one machine builds them all.
  test('every platform sends its links to the app', () {
    String read(String path) => File(path).readAsStringSync();
    for (final p in ['ios', 'macos']) {
      expect(
        read('$p/Runner/Info.plist'),
        contains('<string>flumael</string>'),
      );
    }
    expect(
      read('ios/Runner/Info.plist'),
      matches(RegExp(r'FlutterDeepLinkingEnabled</key>\s*<false/>')),
    );
    final android = read('android/app/src/main/AndroidManifest.xml');
    expect(android, contains('android:scheme="flumael"'));
    expect(
      android,
      matches(RegExp(r'flutter_deeplinking_enabled"\s*android:value="false"')),
    );
    expect(
      read('linux/packaging/io.github.ales_drnz.flumael.desktop'),
      allOf(
        contains('MimeType=x-scheme-handler/flumael;'),
        contains('Exec=flumael %u'),
      ),
    );
    expect(read('pubspec.yaml'), contains('protocol_activation: flumael'));
    for (final runner in [
      'linux/runner/my_application.cc',
      'windows/runner/flutter_window.cpp',
      'macos/Runner/MainFlutterWindow.swift',
      'ios/Runner/AppDelegate.swift',
      'android/app/src/main/kotlin/io/github/ales_drnz/flumael/MainActivity.kt',
    ]) {
      expect(read(runner), contains('"flumael/links"'), reason: runner);
    }
  });

  test('linux: a second launch goes to the first', () {
    expect(
      File('linux/runner/my_application.cc').readAsStringSync(),
      isNot(contains('NON_UNIQUE')),
    );
  });
}
