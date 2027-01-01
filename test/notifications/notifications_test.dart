// The notification system: the rules of AppNotifications
// (main switch, a switch per group, never in the foreground), the events
// of friends and rooms turned into notifications, the answers from their
// buttons, their part of Settings → Sharing, and the one ask for the permission. The system side is a fake that
// records what it is asked to show.

import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/shared/providers/app_notifications.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/notifications/app_notification.dart';
import 'package:flumael/shared/services/notifications/notification_backend.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/notifications/notification_events.dart';
import 'package:flumael/views/settings/pages/notifications/notifications_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';

class FakeBackend implements NotificationBackend {
  final shown = <AppNotification>[];
  final cancelled = <AppNotification>[];
  NotificationPermission granted = NotificationPermission.granted;
  int permissionRequests = 0;
  Map<NotificationKind, List<NotificationAction>> buttons = {};
  void Function(NotificationResponse)? respond;

  @override
  Future<void> init({
    required void Function(NotificationResponse) onResponse,
    required String Function(NotificationGroup) channelName,
    required Map<NotificationKind, List<NotificationAction>> buttons,
  }) async {
    respond = onResponse;
    this.buttons = buttons;
  }

  @override
  Future<void> show(AppNotification n) async => shown.add(n);

  @override
  Future<void> cancel(AppNotification n) async => cancelled.add(n);

  @override
  Future<NotificationPermission> permission() async => granted;

  @override
  Future<NotificationPermission> requestPermission() async {
    permissionRequests++;
    granted = NotificationPermission.granted;
    return granted;
  }
}

/// Records the host's answers instead of answering a socket.
class DecidingHost extends FakeRoomHost {
  DecidingHost([super.initial]);
  final decisions = <String>[];

  @override
  void decide(
    String requestId, {
    required bool admit,
    RoomPermissions permissions = RoomPermissions.listenOnly,
    bool remember = false,
  }) {
    decisions.add('$requestId ${admit ? 'in' : 'out'}');
    final st = state;
    if (st == null) return;
    state = st.copyWith(
      requests: [
        for (final r in st.requests)
          if (r.id != requestId) r,
      ],
    );
  }
}

RoomJoinRequest _request(String id, String name) => RoomJoinRequest(
  id: id,
  publicKey: friendKey(id.hashCode),
  name: name,
  color: 1,
  device: 'Galaxy',
);

FriendRequest _friendRequest(int seed, String name) => FriendRequest(
  publicKey: friendKey(seed),
  name: name,
  color: 2,
  device: 'Pixel',
  atMs: 0,
);

Future<ProviderContainer> _container(
  FakeBackend backend, {
  Map<String, Object> prefs = const {},
  FakeFriends? friends,
  FakeRoomHost? host,
  FakeRoomGuest? guest,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      notificationBackendProvider.overrideWithValue(backend),
      friendsControllerProvider.overrideWith(() => friends ?? FakeFriends()),
      roomHostProvider.overrideWith(() => host ?? FakeRoomHost()),
      roomGuestProvider.overrideWith(() => guest ?? FakeRoomGuest()),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

const _n = AppNotification(
  kind: NotificationKind.friendRequest,
  tag: 'a',
  title: 'Giulia ti chiede l\'amicizia',
  body: 'Pixel',
);

void main() {
  group('launch details', () {
    test('not asked where the platform has none (Linux)', () async {
      var asked = 0;
      final r = await notificationLaunchDetails<int>(() async {
        asked++;
        return 1;
      }, supported: false);
      expect(r, isNull);
      expect(asked, 0);
    });

    test('UnimplementedError reads as no launch details', () async {
      final r = await notificationLaunchDetails<int>(
        () => throw UnimplementedError('not here'),
        supported: true,
      );
      expect(r, isNull);
    });

    test('other errors still reach the caller', () async {
      expect(
        notificationLaunchDetails<int>(
          () => throw StateError('boom'),
          supported: true,
        ),
        throwsStateError,
      );
    });

    test('answers pass through', () async {
      expect(
        await notificationLaunchDetails<int>(() async => 7, supported: true),
        7,
      );
    });
  });

  group('the rules', () {
    test('a payload comes back as its kind and data', () {
      const n = AppNotification(
        kind: NotificationKind.roomJoinRequest,
        tag: 'r1',
        title: 't',
        body: 'b',
        data: 'r1',
      );
      expect(AppNotification.parsePayload(n.payload), (
        NotificationKind.roomJoinRequest,
        'r1',
      ));
      expect(AppNotification.parsePayload('garbage'), isNull);
      expect(
        n.id,
        const AppNotification(
          kind: NotificationKind.roomJoinRequest,
          tag: 'r1',
          title: 'other',
          body: 'other',
        ).id,
        reason: 'the same kind and tag replace each other',
      );
    });

    test('the old switches: a group is on if any of its kinds was', () async {
      Future<NotificationsState> read(Map<String, Object> prefs) async =>
          (await _container(
            FakeBackend(),
            prefs: prefs,
          )).read(appNotificationsProvider);
      var s = await read({});
      expect(NotificationGroup.values.every(s.isOn), isTrue);

      s = await read({
        'notify_friendRequest': false,
        'notify_friendJoinAsk': false,
        'notify_roomJoinRequest': false,
        'notify_roomMemberLeft': true,
        'notify_guestAnswer': false,
      });
      expect(s.isOn(NotificationGroup.friends), isFalse);
      expect(s.isOn(NotificationGroup.hostRoom), isTrue);
      expect(s.isOn(NotificationGroup.guest), isTrue);

      // What is chosen since counts alone.
      s = await read({
        'notify_friendRequest': false,
        'notify_friendJoinAsk': false,
        'notify_group_friends': true,
        'notify_group_guest': false,
      });
      expect(s.isOn(NotificationGroup.friends), isTrue);
      expect(s.isOn(NotificationGroup.guest), isFalse);
    });

    test('the permission is asked for once, where it is missing', () async {
      final b = FakeBackend();
      final c = await _container(b);
      final n = c.read(appNotificationsProvider.notifier);
      expect(await n.takeFirstAsk(), isFalse, reason: 'granted already');
      b.granted = NotificationPermission.unknown;
      expect(await n.takeFirstAsk(), isFalse, reason: 'nobody can say');
      b.granted = NotificationPermission.denied;
      await n.setEnabled(false);
      expect(await n.takeFirstAsk(), isFalse, reason: 'not wanted');
      await (await SharedPreferences.getInstance()).setBool(
        AppNotifications.enabledPrefKey,
        true,
      );
      c.invalidate(appNotificationsProvider);
      final again = c.read(appNotificationsProvider.notifier);
      expect(await Future.wait([again.takeFirstAsk(), again.takeFirstAsk()]), [
        true,
        false,
      ]);
      expect(await again.takeFirstAsk(), isFalse);
    });

    test('never while Flumael is in the foreground', () async {
      final b = FakeBackend();
      final c = await _container(b);
      final n = c.read(appNotificationsProvider.notifier);
      n.setForeground(true);
      expect(n.notify(_n), isFalse);
      n.setForeground(false);
      expect(n.notify(_n), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(b.shown, hasLength(1));
    });

    test(
      'the main switch and the group\'s switch both have to be on',
      () async {
        final b = FakeBackend();
        final c = await _container(b);
        final n = c.read(appNotificationsProvider.notifier)
          ..setForeground(false);
        await n.setGroup(NotificationGroup.friends, false);
        expect(n.notify(_n), isFalse);
        await n.setGroup(NotificationGroup.friends, true);
        await n.setEnabled(false);
        expect(n.notify(_n), isFalse);
        await n.setEnabled(true);
        expect(n.notify(_n), isTrue);
      },
    );

    test('the switches are kept across launches', () async {
      final b = FakeBackend();
      var c = await _container(b);
      await c
          .read(appNotificationsProvider.notifier)
          .setGroup(NotificationGroup.guest, false);
      await c.read(appNotificationsProvider.notifier).setEnabled(false);
      final prefs = await SharedPreferences.getInstance();
      c = await _container(
        b,
        prefs: {for (final k in prefs.getKeys()) k: prefs.get(k)!},
      );
      final s = c.read(appNotificationsProvider);
      expect(s.enabled, isFalse);
      expect(s.isOn(NotificationGroup.guest), isFalse);
      expect(s.isOn(NotificationGroup.hostRoom), isTrue);
    });

    test(
      'switching on asks the system when it has not allowed it yet',
      () async {
        final b = FakeBackend()..granted = NotificationPermission.denied;
        final c = await _container(b, prefs: {'notify_enabled': false});
        final n = c.read(appNotificationsProvider.notifier);
        await n.refreshPermission();
        await n.setEnabled(true);
        expect(b.permissionRequests, 1);
        expect(
          c.read(appNotificationsProvider).permission,
          NotificationPermission.granted,
        );
      },
    );

    test('the test notification shows even in the foreground', () async {
      final b = FakeBackend();
      final c = await _container(b);
      c.read(appNotificationsProvider.notifier)
        ..setForeground(true)
        ..sendTest(_n);
      await Future<void>.delayed(Duration.zero);
      expect(b.shown, hasLength(1));
    });

    test('a guest\'s room notices map to their kinds', () {
      final l10n = lookupAppLocalizations(const Locale('it'));
      RoomNotice notice(RoomNoticeKind k) =>
          RoomNotice(k, roomName: 'Stanza di Giulia');
      expect(
        roomNoticeNotification(l10n, notice(RoomNoticeKind.ended))!.kind,
        NotificationKind.guestRoomEnded,
      );
      expect(
        roomNoticeNotification(l10n, notice(RoomNoticeKind.removed))!.kind,
        NotificationKind.guestRemoved,
      );
      expect(
        roomNoticeNotification(l10n, notice(RoomNoticeKind.dropped))!.kind,
        NotificationKind.guestDropped,
      );
      expect(
        roomNoticeNotification(l10n, notice(RoomNoticeKind.refused))!.kind,
        NotificationKind.guestAnswer,
      );
      expect(
        roomNoticeNotification(l10n, notice(RoomNoticeKind.addedToRoom)),
        isNull,
      );
    });
  });

  group('events become notifications', () {
    late FakeBackend backend;
    late ProviderContainer c;
    late FakeFriends friends;
    late DecidingHost host;
    late FakeRoomGuest guest;

    Future<void> pump(WidgetTester tester) async {
      backend = FakeBackend();
      friends = FakeFriends();
      host = DecidingHost();
      guest = FakeRoomGuest();
      c = await _container(backend, friends: friends, host: host, guest: guest);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale('it'),
            home: NotificationEvents(child: SizedBox()),
          ),
        ),
      );
      await tester.pump();
      // Flumael in the background from here on.
      c.read(appNotificationsProvider.notifier).setForeground(false);
    }

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump();
    }

    testWidgets('the buttons are declared at start, localized', (tester) async {
      await pump(tester);
      expect(
        backend.buttons[NotificationKind.roomJoinRequest]!.map((a) => a.label),
        ['Fai entrare', 'Rifiuta'],
      );
      expect(backend.buttons[NotificationKind.friendJoinAsk], hasLength(2));
    });

    testWidgets('a friend request notifies; once answered it is taken back', (
      tester,
    ) async {
      await pump(tester);
      final r = _friendRequest(3, 'Giulia');
      friends.value = friends.state.copyWith(data: FriendData(incoming: [r]));
      await settle(tester);
      expect(backend.shown.single.kind, NotificationKind.friendRequest);
      expect(backend.shown.single.title, contains('Giulia'));
      friends.value = friends.state.copyWith(data: const FriendData());
      await settle(tester);
      expect(backend.cancelled.single.tag, r.id);
    });

    testWidgets('"wants to listen with you": its buttons answer it', (
      tester,
    ) async {
      await pump(tester);
      friends.value = friends.state.copyWith(
        joinAsks: const [FriendJoinAsk('f1', 'Marco', 1)],
      );
      await settle(tester);
      final n = backend.shown.single;
      expect(n.kind, NotificationKind.friendJoinAsk);
      expect(n.actions.map((a) => a.id), [
        NotificationButtons.accept,
        NotificationButtons.decline,
      ]);
      backend.respond!(
        NotificationResponse(n.kind, n.data, NotificationButtons.accept),
      );
      await settle(tester);
      expect(friends.calls, contains('accept f1'));
      backend.respond!(
        NotificationResponse(n.kind, n.data, NotificationButtons.decline),
      );
      await settle(tester);
      expect(friends.calls, contains('decline f1'));
    });

    testWidgets('someone at the door: Let in and Decline answer the host', (
      tester,
    ) async {
      await pump(tester);
      host.value = hosting('Stanza di Alex', [
        member('a', 'Alex', host: true),
      ]).copyWith(requests: [_request('r1', 'Sara'), _request('r2', 'Luca')]);
      await settle(tester);
      expect(backend.shown.map((n) => n.kind), [
        NotificationKind.roomJoinRequest,
        NotificationKind.roomJoinRequest,
      ]);
      backend.respond!(
        const NotificationResponse(
          NotificationKind.roomJoinRequest,
          'r1',
          NotificationButtons.accept,
        ),
      );
      backend.respond!(
        const NotificationResponse(
          NotificationKind.roomJoinRequest,
          'r2',
          NotificationButtons.decline,
        ),
      );
      await settle(tester);
      expect(host.decisions, ['r1 in', 'r2 out']);
      // Answered: both notifications are taken back.
      expect(backend.cancelled.map((n) => n.tag), containsAll(['r1', 'r2']));
    });

    testWidgets('guests coming and going are not notifications', (
      tester,
    ) async {
      await pump(tester);
      host.value = hosting('Stanza di Alex', [member('a', 'Alex', host: true)]);
      await settle(tester);
      host.value = hosting('Stanza di Alex', [
        member('a', 'Alex', host: true),
        member('m', 'Marco'),
      ]);
      await settle(tester);
      expect(backend.shown, isEmpty);
    });

    testWidgets('the permission is asked with a reason, once', (tester) async {
      await pump(tester);
      final l10n = lookupAppLocalizations(const Locale('it'));
      backend.granted = NotificationPermission.denied;
      host.value = hosting('Stanza di Alex', [member('a', 'Alex', host: true)]);
      await tester.pumpAndSettle();
      expect(find.text(l10n.notifyAskTitle), findsOneWidget);
      expect(backend.permissionRequests, 0);
      await tester.tap(find.text(l10n.settingsAddContinue));
      await tester.pumpAndSettle();
      expect(backend.permissionRequests, 1);

      backend.granted = NotificationPermission.denied;
      host.value = null;
      await tester.pumpAndSettle();
      host.value = hosting('Stanza di Alex', [member('a', 'Alex', host: true)]);
      await tester.pumpAndSettle();
      expect(find.text(l10n.notifyAskTitle), findsNothing);
    });

    testWidgets('turning Friends on asks too; Not now leaves it', (
      tester,
    ) async {
      await pump(tester);
      final l10n = lookupAppLocalizations(const Locale('it'));
      friends.value = friends.state.copyWith(settings: const FriendsSettings());
      await tester.pumpAndSettle();
      backend.granted = NotificationPermission.denied;
      friends.value = friends.state.copyWith(settings: friendsOn);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.notifyAskLater));
      await tester.pumpAndSettle();
      expect(find.text(l10n.notifyAskTitle), findsNothing);
      expect(backend.permissionRequests, 0);
    });

    testWidgets('let in after waiting: "You are in"', (tester) async {
      await pump(tester);
      guest.value = const RoomGuestState(
        phase: RoomGuestPhase.waiting,
        address: RoomAddress('127.0.0.1', 1),
      );
      await settle(tester);
      guest.value = guestIn('Stanza di Giulia', [
        member('g', 'Giulia', host: true),
        member('me', 'Alex'),
      ]);
      await settle(tester);
      expect(backend.shown.single.kind, NotificationKind.guestAnswer);
      expect(backend.shown.single.title, 'Sei in Stanza di Giulia');
    });

    testWidgets('nothing at all while Flumael is in the foreground', (
      tester,
    ) async {
      await pump(tester);
      c.read(appNotificationsProvider.notifier).setForeground(true);
      friends.value = friends.state.copyWith(
        joinAsks: const [FriendJoinAsk('f1', 'Marco', 1)],
        data: FriendData(incoming: [_friendRequest(3, 'Giulia')]),
      );
      await settle(tester);
      expect(backend.shown, isEmpty);
    });
  });

  group('Settings → Sharing', () {
    Future<(ProviderContainer, FakeBackend)> pumpPage(
      WidgetTester tester, {
      NotificationPermission permission = NotificationPermission.granted,
      bool friends = true,
    }) async {
      final b = FakeBackend()..granted = permission;
      final c = await _container(
        b,
        friends: FakeFriends(
          FriendsState(
            loaded: true,
            settings: FriendsSettings(enabled: friends),
          ),
        ),
      );
      await c.read(appNotificationsProvider.notifier).refreshPermission();
      tester.view.physicalSize = const Size(1280, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Consumer(
                  builder: (context, ref, _) => Column(
                    children: NotificationsSettings.parts(context, ref),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return (c, b);
    }

    Finder row(NotificationGroup g) => find.byKey(ValueKey(g.prefKey));

    testWidgets('three switches; without Friends, theirs is not there', (
      tester,
    ) async {
      await pumpPage(tester);
      expect(find.text('Friends'), findsOneWidget);
      expect(find.text('Your room'), findsOneWidget);
      expect(find.text('When you are a guest'), findsOneWidget);
      expect(find.byType(FlumaelSwitch), findsNWidgets(4));
      // Allowed: nothing about the permission.
      expect(find.text('Test'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await pumpPage(tester, friends: false);
      expect(row(NotificationGroup.friends), findsNothing);
      expect(row(NotificationGroup.hostRoom), findsOneWidget);
    });

    testWidgets('a switch is saved', (tester) async {
      final (c, _) = await pumpPage(tester);
      await tester.tap(
        find.descendant(
          of: row(NotificationGroup.hostRoom),
          matching: find.byType(FlumaelSwitch),
        ),
      );
      await tester.pump();
      expect(
        c.read(appNotificationsProvider).isOn(NotificationGroup.hostRoom),
        isFalse,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(NotificationGroup.hostRoom.prefKey), isFalse);
    });

    testWidgets(
      'without the permission: its button asks for it, Test tries one',
      (tester) async {
        final (c, b) = await pumpPage(
          tester,
          permission: NotificationPermission.denied,
        );
        expect(find.text('Not granted'), findsOneWidget);
        await tester.tap(find.text('Test'));
        await tester.pump();
        expect(b.shown.single.kind, NotificationKind.general);
        await tester.tap(find.text('Turn on'));
        await tester.pump();
        expect(find.text('Turn on'), findsNothing);
        expect(b.permissionRequests, 1);
        expect(
          c.read(appNotificationsProvider).permission,
          NotificationPermission.granted,
        );
      },
    );
  });
}
