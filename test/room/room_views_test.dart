// The Together page and its sheets: a join request with a long name keeps its
// answer in one place, a person's sheet applies at once and closes with them,
// the way in follows how the room is entered, a guest reads what it may do, the
// join sheet's one field.

import 'dart:async';
import 'dart:convert';

import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_discovery.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/sharing_rules.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/share_text.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/people/qr_square.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/room/room_guest_view.dart';
import 'package:flumael/views/room/room_join_view.dart';
import 'package:flumael/views/room/room_listener.dart';
import 'package:flumael/views/room/room_request_sheet.dart';
import 'package:flumael/views/room/room_settings_sheet.dart';
import 'package:flumael/views/room/room_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey, MethodCall;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';
import 'room_fakes.dart';

late RoomIdentity _me;
late RoomIdentity _other;

const _longName = 'Massimiliano Bartolomeo';

RoomJoinRequest _request(String name) => RoomJoinRequest(
  id: roomMemberId(_other.publicKey),
  publicKey: _other.publicKey,
  name: name,
  color: 1,
  device: 'Galaxy S24 Ultra',
);

String _requestName = _longName;
RoomVisibility _visibility = RoomVisibility.visible;

/// Nobody is in the host's room, nor at its door.
bool _alone = false;

/// Members kicked through the host.
final _kicked = <String>[];

class _Host extends RoomHost {
  @override
  RoomHostState? build() => RoomHostState(
    name: 'Venerdì',
    visibility: _visibility,
    code: 'K7Q2M9',
    port: 47321,
    addresses: const ['192.168.1.20'],
    askBeforeJoin: true,
    rememberedComeIn: true,
    joinPermissions: RoomPermissions.listenOnly,
    members: [
      const RoomMember(
        id: 'a',
        name: 'Alex',
        color: 0,
        device: 'PC',
        isHost: true,
        permissions: RoomPermissions.all,
      ),
      if (!_alone)
        const RoomMember(
          id: 'b',
          name: 'Giulia',
          color: 2,
          device: 'Pixel',
          sync: RoomSyncState.inSync,
        ),
    ],
    requests: [if (!_alone) _request(_requestName)],
  );

  @override
  Future<void> kick(String memberId) async => _kicked.add(memberId);

  @override
  void setPermissions(String memberId, RoomPermissions p) =>
      state = state!.copyWith(
        members: [
          for (final m in state!.members)
            m.id == memberId ? m.copyWith(permissions: p) : m,
        ],
      );

  void knocks() => state = state!.copyWith(requests: [_request('Ada')]);

  void leaves(String memberId) => state = state!.copyWith(
    members: [
      for (final m in state!.members)
        if (m.id != memberId) m,
    ],
  );
}

/// A host that only counts the rooms it was asked for.
class _Opening extends FakeRoomHost {
  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  int opened = 0;

  @override
  Future<void> start({required String name}) async => opened++;
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 390,
  double textScale = 1,
  bool hosting = true,
  bool rules = true,
  FakeFriends? friends,
  RoomHost? host,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({SharingRules.prefKey: rules});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        friendsControllerProvider.overrideWith(() => friends ?? FakeFriends()),
        roomHostProvider.overrideWith(
          () => host ?? (hosting ? _Host() : FakeRoomHost()),
        ),
        roomIdentityProvider.overrideWith((ref) async => _me),
        ...overrides,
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
}

/// A guest that never gets in: what it was asked, answered with [answer].
class _Joining extends RoomGuest {
  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  final asked = <(String, String?, String?)>[];
  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  RoomJoinOutcome answer = const RoomUnreachable();
  // ignore: riverpod_lint/avoid_public_notifier_properties -- test double
  Future<RoomJoinOutcome>? later;

  void at(RoomGuestPhase? phase) => state = phase == null
      ? null
      : fakeGuestState(
          permissions: RoomPermissions.listenOnly,
        ).copyWith(phase: phase);

  @override
  RoomGuestState? build() => null;

  @override
  Future<RoomJoinOutcome> join(
    List<RoomAddress> addresses, {
    String? code,
    String? hostId,
  }) async {
    asked.add((addresses.first.host, code, hostId));
    return later ?? answer;
  }
}

class _Browser extends RoomBrowser {
  _Browser(this.found) : super(selfId: 'me');
  final List<DiscoveredRoom> found;

  @override
  Stream<List<DiscoveredRoom>> get rooms => Stream.value(found);

  @override
  Future<void> start() async {}
}

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(Scaffold).first));

Rect _button(WidgetTester tester, String label) => tester.getRect(
  find.ancestor(of: find.text(label), matching: find.byType(FlumaelButton)),
);

/// The requests' block, with the one request in it.
Rect _card(WidgetTester tester) => tester.getRect(
  find
      .ancestor(
        of: find.text(_l10n(tester).roomWantsToJoin(_requestName)),
        matching: find.byType(RowGroup),
      )
      .first,
);

void main() {
  setUpAll(() async {
    _me = await RoomIdentity.ephemeral();
    _other = await RoomIdentity.ephemeral();
  });

  tearDown(() {
    _requestName = _longName;
    _visibility = RoomVisibility.visible;
    _kicked.clear();
  });

  testWidgets('removing a member asks first', (tester) async {
    await _pump(tester, const RoomView(), width: 900);
    final l10n = _l10n(tester);
    await tester.tap(find.text('Giulia'));
    await tester.pumpAndSettle();
    Future<void> choose() async {
      await tester.tap(find.text(l10n.roomRemove).last);
      await tester.pumpAndSettle();
    }

    await choose();
    expect(find.text(l10n.roomRemoveConfirmTitle('Giulia')), findsOneWidget);
    expect(_kicked, isEmpty, reason: 'nothing happens before the yes');
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(_kicked, isEmpty);

    await choose();
    await choose();
    expect(_kicked, ['b']);
  });

  testWidgets('blocking a member asks first', (tester) async {
    final friends = FakeFriends();
    await _pump(tester, const RoomView(), width: 900, friends: friends);
    final l10n = _l10n(tester);
    await tester.tap(find.text('Giulia'));
    await tester.pumpAndSettle();
    Future<void> choose() async {
      await tester.ensureVisible(find.text(l10n.blockPerson).last);
      await tester.tap(find.text(l10n.blockPerson).last);
      await tester.pumpAndSettle();
    }

    await choose();
    expect(find.text(l10n.blockConfirmTitle('Giulia')), findsOneWidget);
    expect(find.textContaining(l10n.blockEndsRoom('Giulia')), findsOneWidget);
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(friends.calls, isEmpty);

    await choose();
    await choose();
    expect(friends.calls, ['block b']);
  });

  testWidgets('a picture is shown only of who is known', (tester) async {
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    final request = RoomJoinRequest(
      id: _other.id,
      publicKey: _other.publicKey,
      name: 'Ada',
      color: 1,
      device: 'Pixel',
      address: '192.0.2.4',
      avatar: bytes,
    );
    final friends = FakeFriends();
    await _pump(tester, RequestAvatar(request), friends: friends);
    Uint8List? shown() =>
        tester.widget<RoomAvatar>(find.byType(RoomAvatar)).image;
    expect(shown(), isNull);
    final c = ProviderScope.containerOf(
      tester.element(find.byType(RequestAvatar)),
    );
    final settings = c.read(roomSettingsControllerProvider.notifier);
    await settings.remember(
      RememberedDevice(
        id: _other.id,
        name: 'Ada',
        color: 1,
        permissions: RoomPermissions.listenOnly,
      ),
    );
    await tester.pumpAndSettle();
    expect(shown(), bytes);
    await settings.forget(_other.id);
    await tester.pumpAndSettle();
    expect(shown(), isNull);
    friends.value = friends.initial.copyWith(
      data: FriendData(
        friends: [Friend(publicKey: _other.publicKey, name: 'Ada', color: 1)],
      ),
    );
    await tester.pumpAndSettle();
    expect(shown(), bytes);
  });

  testWidgets('a room is opened only once the rules are accepted', (
    tester,
  ) async {
    final host = _Opening();
    await _pump(
      tester,
      const RoomView(),
      rules: false,
      hosting: false,
      host: host,
    );
    final l10n = _l10n(tester);
    Future<void> create() async {
      await tester.ensureVisible(find.text(l10n.roomCreate));
      await tester.tap(find.text(l10n.roomCreate));
      await tester.pumpAndSettle();
    }

    await create();
    expect(find.text(l10n.rulesTitle), findsOneWidget);
    await tester.ensureVisible(find.text(l10n.commonCancel));
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(host.opened, 0);

    await create();
    await tester.ensureVisible(find.text(l10n.rulesAccept));
    await tester.tap(find.text(l10n.rulesAccept));
    // It goes on by itself, and turns until the room is there.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(host.opened, 1);
  });

  group('join request row', () {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('a long name fits a phone at text scale $scale', (
        tester,
      ) async {
        await _pump(tester, const RoomView(), textScale: scale);
        expect(tester.takeException(), isNull);
        final l10n = _l10n(tester);
        final card = _card(tester);
        final decline = _button(tester, l10n.roomDecline);
        final letIn = _button(tester, l10n.roomLetIn);
        expect(letIn.right, lessThanOrEqualTo(card.right));
        expect(decline.left, greaterThanOrEqualTo(card.left));
        // The two decisions share one row.
        expect(decline.top, letIn.top);
        // The name is never cut off by the edge: it wraps or ellipsises.
        final text = tester.getRect(find.text(l10n.roomWantsToJoin(_longName)));
        expect(text.right, lessThanOrEqualTo(card.right));
      });
    }

    testWidgets('who is let in is not remembered unless one says so', (
      tester,
    ) async {
      await _pump(tester, const RoomView());
      final l10n = _l10n(tester);
      await tester.tap(find.byTooltip(l10n.roomRequestDetails));
      await tester.pumpAndSettle();
      final remember = tester.widget<FlumaelSwitch>(
        find.byWidgetPredicate(
          (w) =>
              w is FlumaelSwitch &&
              w.semanticLabel == l10n.roomRememberName(_requestName),
        ),
      );
      expect(remember.value, isFalse);
    });

    testWidgets('the decisions stand in the same place for any name', (
      tester,
    ) async {
      _requestName = 'Sara';
      await _pump(tester, const RoomView());
      final l10n = _l10n(tester);
      final shortCard = _card(tester);
      final shortDecline = _button(tester, l10n.roomDecline);
      final shortLetIn = _button(tester, l10n.roomLetIn);

      _requestName = _longName;
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, const RoomView());
      expect(tester.takeException(), isNull);
      final longCard = _card(tester);
      final longDecline = _button(tester, l10n.roomDecline);
      final longLetIn = _button(tester, l10n.roomLetIn);

      // Same columns, and the same distance from the card's bottom.
      expect(longDecline.left, shortDecline.left);
      expect(longLetIn.left, shortLetIn.left);
      expect(longLetIn.width, shortLetIn.width);
      expect(
        longCard.bottom - longLetIn.bottom,
        shortCard.bottom - shortLetIn.bottom,
      );
    });
  });

  group("a person's sheet", () {
    Future<_Host> open(WidgetTester tester) async {
      await _pump(tester, const RoomView());
      await tester.tap(find.text('Giulia'));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(
            tester.element(find.byType(RoomView)),
          ).read(roomHostProvider.notifier)
          as _Host;
    }

    testWidgets('its switches apply at once, and the row says it', (
      tester,
    ) async {
      final host = await open(tester);
      final l10n = _l10n(tester);
      RoomPermissions may() => ProviderScope.containerOf(
        tester.element(find.byType(RoomView)),
      ).read(roomHostProvider)!.guests.single.permissions;
      expect(find.text(l10n.roomPresetListen), findsOneWidget);
      for (final (key, want) in [
        ('room_grant_add', const RoomPermissions(add: true)),
        ('room_grant_queue', const RoomPermissions(add: true, queue: true)),
        ('room_grant_control', RoomPermissions.all),
      ]) {
        await tester.tap(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(FlumaelSwitch),
          ),
        );
        await tester.pumpAndSettle();
        expect(may(), want);
      }
      host.leaves('b');
      await tester.pumpAndSettle();
    });

    testWidgets('remembering is a switch, both ways', (tester) async {
      await open(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(RoomView)),
      );
      final remember = find.descendant(
        of: find.byKey(const ValueKey('room_person_remember')),
        matching: find.byType(FlumaelSwitch),
      );
      bool remembered() =>
          container
              .read(roomSettingsControllerProvider)
              .rememberedDevice('b') !=
          null;
      await tester.tap(remember);
      await tester.pumpAndSettle();
      expect(remembered(), isTrue);
      await tester.tap(remember);
      await tester.pumpAndSettle();
      expect(remembered(), isFalse);
    });

    testWidgets('it closes when they leave, and only it', (tester) async {
      final host = await open(tester);
      final l10n = _l10n(tester);
      expect(find.text(l10n.roomMayAdd), findsOneWidget);
      // Something else opened over it meanwhile.
      final over = showFlumaelSheet<void>(
        tester.element(find.byType(RoomView)),
        builder: (_) => const FlumaelSheetBody(title: 'over'),
      );
      await tester.pumpAndSettle();
      host.leaves('b');
      await tester.pumpAndSettle();
      expect(find.text(l10n.roomMayAdd), findsNothing);
      expect(find.text('over'), findsOneWidget);
      Navigator.of(tester.element(find.text('over'))).pop();
      await tester.pumpAndSettle();
      await over;
      expect(find.byType(RoomView), findsOneWidget);
    });
  });

  group('the way in', () {
    testWidgets('an open room shows its link, not a code', (tester) async {
      await _pump(tester, const RoomView());
      final l10n = _l10n(tester);
      expect(find.text('K7Q2M9'), findsNothing);
      expect(find.text(l10n.roomShareInvite), findsOneWidget);
      expect(find.text(l10n.roomVisibleOnNetwork), findsOneWidget);
    });

    for (final (width, scale) in [(390.0, 1.0), (390.0, 1.3), (900.0, 1.0)]) {
      testWidgets('a room with a code shows both (${width.round()}, $scale)', (
        tester,
      ) async {
        _visibility = RoomVisibility.codeOnly;
        await _pump(tester, const RoomView(), width: width, textScale: scale);
        expect(tester.takeException(), isNull);
        final l10n = _l10n(tester);
        expect(find.text('K7Q2M9'), findsOneWidget);
        expect(find.byTooltip(l10n.roomCopyCode), findsOneWidget);
        expect(find.text(l10n.roomShareInvite), findsOneWidget);
        expect(find.text(l10n.roomVisibilityThis), findsOneWidget);
      });
    }

    for (final (width, scale) in [(360.0, 1.0), (360.0, 2.0), (900.0, 1.0)]) {
      testWidgets('with people here the code for a camera unfolds in its place '
          '(${width.round()}, $scale)', (tester) async {
        await _pump(tester, const RoomView(), width: width, textScale: scale);
        final l10n = _l10n(tester);
        expect(find.byType(QrSquare), findsNothing);
        final button = find.byTooltip(l10n.inviteShowQr);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final code = find.byType(QrSquare);
        expect(
          tester.widget<QrSquare>(code).text,
          startsWith('flumael://join?'),
        );
        // Whole, by itself.
        final seen = tester.getRect(code);
        expect(seen.top, greaterThanOrEqualTo(0));
        expect(seen.bottom, lessThanOrEqualTo(844));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(code, findsNothing);
      });
    }

    group('while nobody is here', () {
      setUp(() => _alone = true);
      tearDown(() {
        _alone = false;
        debugDefaultTargetPlatformOverride = null;
      });

      for (final (width, scale) in [(390.0, 1.0), (390.0, 2.0), (900.0, 1.0)]) {
        testWidgets(
          'the code for a camera is first (${width.round()}, $scale)',
          (tester) async {
            _visibility = RoomVisibility.codeOnly;
            await _pump(
              tester,
              const RoomView(),
              width: width,
              textScale: scale,
            );
            expect(tester.takeException(), isNull);
            final l10n = _l10n(tester);
            final qr = tester.getRect(find.byType(QrSquare));
            expect(qr.size, const Size.square(QrSquare.side));
            expect(find.text(l10n.roomPeopleTitle), findsNothing);
            expect(find.text('K7Q2M9'), findsOneWidget);
            expect(
              tester.widget<QrSquare>(find.byType(QrSquare)).text,
              startsWith('flumael://join?h=192.168.1.20&p=47321&c=K7Q2M9'),
            );
            final code = tester.getRect(find.text('K7Q2M9'));
            if (width < 600) {
              expect(code.top, greaterThan(qr.bottom));
            } else {
              expect(code.left, greaterThan(qr.right));
            }
          },
        );
      }

      testWidgets('on a phone the invite is sent, elsewhere the link copied', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        await _pump(tester, const RoomView());
        final l10n = _l10n(tester);
        expect(find.text(l10n.roomShareInvite), findsNothing);
        expect(find.text(l10n.roomCopyInviteLink), findsOneWidget);
        await tester.pumpWidget(const SizedBox());

        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final sent = <MethodCall>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          ShareText.channel,
          (call) async {
            sent.add(call);
            return null;
          },
        );
        await _pump(tester, const RoomView());
        await tester.ensureVisible(find.text(l10n.roomShareInvite));
        await tester.tap(find.text(l10n.roomShareInvite));
        await tester.pumpAndSettle();
        final words = sent.single.arguments as Map<Object?, Object?>;
        expect(words['text'], startsWith('flumael://join?'));
        expect(words['from'], hasLength(4));
        expect(find.text(l10n.roomCopyLink), findsOneWidget);
        debugDefaultTargetPlatformOverride = null;
      });

      testWidgets('someone at the door leaves the code in sight', (
        tester,
      ) async {
        await _pump(tester, const RoomView());
        final l10n = _l10n(tester);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(RoomView)),
        );
        (container.read(roomHostProvider.notifier) as _Host).knocks();
        await tester.pumpAndSettle();
        expect(find.byType(QrSquare), findsOneWidget);
        expect(find.text(l10n.roomWantsToJoin('Ada')), findsOneWidget);
        expect(find.text(l10n.roomPeopleTitle), findsNothing);
      });
    });

    testWidgets('the people come before the way in and the way out', (
      tester,
    ) async {
      await _pump(tester, const RoomView());
      final l10n = _l10n(tester);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      final places = [
        top('Venerdì'),
        top(l10n.roomWantsToJoin(_requestName)),
        top(l10n.roomPeopleTitle),
        top(l10n.roomInvite),
        top(l10n.roomShareInvite),
        top(l10n.roomEnd),
      ];
      expect(places, [...places]..sort());
      final link = _button(tester, l10n.roomShareInvite);
      final code = tester.getRect(find.byTooltip(l10n.inviteShowQr));
      final card = tester.getRect(
        find.ancestor(
          of: find.text(l10n.roomShareInvite),
          matching: find.byType(RowGroup),
        ),
      );
      // As far from the card's edge above as at its sides.
      expect(link.left - card.left, 16);
      expect(card.right - code.right, 16);
      expect(link.top - card.top, 16);
      expect(code.height, link.height);
      final end = _button(tester, l10n.roomEnd);
      expect((end.left, end.right), (card.left, card.right));
    });

    testWidgets('the room is closed after asking', (tester) async {
      await _pump(tester, const RoomView());
      final l10n = _l10n(tester);
      await tester.tap(find.byTooltip(l10n.menuMoreOptionsFor('Venerdì')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.roomRename), findsOneWidget);
      expect(find.text(l10n.roomSettingsTitle), findsOneWidget);
      expect(find.text(l10n.roomEnd), findsOneWidget, reason: 'the button');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.roomEnd));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.roomEnd));
      await tester.pumpAndSettle();
      expect(find.text(l10n.roomEndConfirmTitle), findsOneWidget);
    });
  });

  group('a guest', () {
    for (final width in [390.0, 900.0]) {
      for (final add in [false, true]) {
        for (final queue in [false, true]) {
          for (final control in [false, true]) {
            testWidgets('reads what it may do ($add $queue $control '
                '${width.round()})', (tester) async {
              final p = RoomPermissions(
                add: add,
                queue: queue,
                control: control,
              );
              await _pump(
                tester,
                const RoomView(),
                width: width,
                textScale: 1.3,
                hosting: false,
                overrides: [
                  roomGuestProvider.overrideWith(
                    () => FakeRoomGuest(fakeGuestState(permissions: p)),
                  ),
                ],
              );
              expect(tester.takeException(), isNull);
              final l10n = _l10n(tester);
              expect(
                find.text(roomGuestMayWords(l10n, p, 'Filip')),
                findsOneWidget,
              );
              expect(
                find.text(l10n.roomAddTracks),
                add ? findsOneWidget : findsNothing,
              );
              expect(find.text(l10n.roomLeave), findsOneWidget);
            });
          }
        }
      }
    }

    testWidgets('the state is in words: aligning, held, reconnecting', (
      tester,
    ) async {
      final guest = FakeRoomGuest(
        fakeGuestState().copyWith(sync: RoomSyncState.inSync),
      );
      await _pump(
        tester,
        const RoomView(),
        width: 900,
        hosting: false,
        overrides: [roomGuestProvider.overrideWith(() => guest)],
      );
      final l10n = _l10n(tester);
      final people = l10n.roomPeople(2);
      expect(find.text('$people, ${l10n.roomSyncIn}'), findsOneWidget);
      guest.value = fakeGuestState().copyWith(held: true);
      await tester.pumpAndSettle();
      expect(find.text('$people, ${l10n.roomHeldHere}'), findsOneWidget);
      guest.value = fakeGuestState().copyWith(
        phase: RoomGuestPhase.reconnecting,
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.roomReconnecting), findsOneWidget);
    });
  });

  group('the ways into a room', () {
    late _Joining guest;
    late _Browser browser;

    DiscoveredRoom room(String name, String host, {bool locked = false}) =>
        DiscoveredRoom(
          RoomAddress(host),
          RoomInfo(
            name: name,
            hostName: name,
            hostColor: 1,
            hostId: host,
            count: 2,
            visibility: locked
                ? RoomVisibility.codeOnly
                : RoomVisibility.visible,
          ),
        );

    Future<void> open(
      WidgetTester tester, {
      List<DiscoveredRoom> rooms = const [],
      double textScale = 1,
    }) async {
      guest = _Joining();
      browser = _Browser(rooms);
      await _pump(
        tester,
        const RoomView(),
        textScale: textScale,
        hosting: false,
        overrides: [
          roomGuestProvider.overrideWith(() => guest),
          roomBrowserProvider.overrideWithValue((_) => browser),
        ],
      );
      await tester.pumpAndSettle();
    }

    Finder join(WidgetTester tester) => find.text(_l10n(tester).roomJoin);
    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(join(tester).last);
      await tester.pumpAndSettle();
    }

    testWidgets('an open room is joined from its row', (tester) async {
      await open(tester, rooms: [room('Filip', '10.0.0.2')], textScale: 1.3);
      expect(tester.takeException(), isNull);
      guest.answer = const RoomRefused(RoomRejection.declined);
      await tester.tap(join(tester).first);
      await tester.pumpAndSettle();
      expect(guest.asked, [('10.0.0.2', null, null)]);
      expect(find.text(_l10n(tester).roomRefusedDeclined), findsOneWidget);
    });

    testWidgets('a room with a code waits for it in the field', (tester) async {
      await open(
        tester,
        rooms: [
          room('Altra', '10.0.0.3', locked: true),
          room('Serata', '10.0.0.2', locked: true),
        ],
      );
      final l10n = _l10n(tester);
      await tester.tap(join(tester).at(1));
      await tester.pumpAndSettle();
      expect(guest.asked, isEmpty);
      expect(find.text(l10n.roomCodeFor('Serata')), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue,
      );
      // With a room picked, a word is a code, not an address.
      await type(tester, 'k7q');
      expect(guest.asked, isEmpty);
      expect(find.text(l10n.roomCodeInvalid), findsOneWidget);
      // The picked room first, then the others.
      guest.answer = const RoomRefused(RoomRejection.code);
      await type(tester, 'k7q 2m9');
      expect(guest.asked, [
        ('10.0.0.2', 'K7Q2M9', null),
        ('10.0.0.3', 'K7Q2M9', null),
      ]);
      expect(find.text(l10n.roomRefusedCode), findsOneWidget);
    });

    testWidgets('who knocks sees one page, whose words change, and comes back '
        'to the field', (tester) async {
      await open(tester);
      final l10n = _l10n(tester);
      final answer = Completer<RoomJoinOutcome>();
      guest.later = answer.future;
      await tester.enterText(find.byType(TextField), '10.0.0.5');
      await tester.testTextInput.receiveAction(TextInputAction.go);
      guest.at(RoomGuestPhase.connecting);
      // Not settled: a ring turns there.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(TextField), findsNothing);
      expect(find.text(l10n.roomConnecting), findsOneWidget);
      final cancel = tester.element(find.text(l10n.commonCancel));
      guest.at(RoomGuestPhase.waiting);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(l10n.roomConnecting), findsNothing);
      expect(find.text(l10n.roomWaitingTitle), findsOneWidget);
      expect(find.text(l10n.roomYourFingerprint), findsOneWidget);
      expect(tester.element(find.text(l10n.commonCancel)), same(cancel));
      guest.at(null);
      answer.complete(const RoomRefused(RoomRejection.declined));
      await tester.pumpAndSettle();
      expect(find.text(l10n.roomRefusedDeclined), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue,
      );
    });

    testWidgets('the field takes a link and an address', (tester) async {
      await open(tester);
      final l10n = _l10n(tester);
      await type(tester, '');
      expect(find.text(l10n.roomCodeOrLinkInvalid), findsOneWidget);
      await type(tester, 'flumael://join?h=10.0.0.5&p=47321&c=K7Q2M9&i=host');
      expect(guest.asked, [('10.0.0.5', 'K7Q2M9', 'host')]);
      expect(find.text(l10n.roomUnreachable), findsOneWidget);
      // An address whose room asks for its code: the field waits for it.
      guest.asked.clear();
      guest.answer = const RoomRefused(RoomRejection.code);
      await type(tester, '10.0.0.6');
      expect(find.text(l10n.roomCodeFor('10.0.0.6')), findsOneWidget);
      await type(tester, 'K7Q2M9');
      expect(guest.asked, [
        ('10.0.0.6', null, null),
        ('10.0.0.6', 'K7Q2M9', null),
      ]);
    });

    testWidgets('Rejoin on a lost connection knocks again', (tester) async {
      const way = RoomWayBack(
        roomName: 'Serata',
        addresses: [RoomAddress('10.0.0.2'), RoomAddress('10.0.0.9')],
        code: 'K7Q2M9',
        hostId: 'host',
      );
      guest = _Joining();
      browser = _Browser(const []);
      await _pump(
        tester,
        // The player's page, opened by the request the button makes.
        RoomListener(
          child: ValueListenableBuilder(
            valueListenable: playerViewRequests,
            builder: (_, view, _) =>
                view == PlayerView.room ? const RoomView() : const SizedBox(),
          ),
        ),
        hosting: false,
        overrides: [
          roomGuestProvider.overrideWith(() => guest),
          roomBrowserProvider.overrideWithValue((_) => browser),
        ],
      );
      addTearDown(() => playerViewRequests.value = null);
      final l10n = _l10n(tester);
      final notices = ProviderScope.containerOf(
        tester.element(find.byType(RoomListener)),
      ).read(roomNoticesProvider.notifier);
      void lost() => notices.show(
        const RoomNotice(RoomNoticeKind.dropped, roomName: 'Serata', back: way),
      );

      lost();
      await tester.pumpAndSettle();
      expect(find.text(l10n.roomNoticeDropped('Serata')), findsOneWidget);
      // Still not there: the message says so, with the button once more.
      await tester.tap(find.text(l10n.roomRejoin));
      await tester.pumpAndSettle();
      expect(guest.asked, [('10.0.0.2', 'K7Q2M9', 'host')]);
      expect(find.text(l10n.roomUnreachable), findsOneWidget);
      // The room has another code since: only then it is asked for.
      guest.answer = const RoomRefused(RoomRejection.code);
      await tester.tap(find.text(l10n.roomRejoin));
      await tester.pumpAndSettle();
      expect(guest.asked, hasLength(2));
      expect(find.text(l10n.roomRejoin), findsNothing);
      expect(find.text(l10n.roomCodeFor('Serata')), findsOneWidget);
    });

    testWidgets('a link the app was opened with waits in the field', (
      tester,
    ) async {
      await open(tester);
      final c = ProviderScope.containerOf(
        tester.element(find.byType(RoomJoinView)),
      );
      const link = 'flumael://join?h=10.0.0.5&p=47321&c=K7Q2M9&i=host';
      c.read(roomLinkProvider.notifier).ask(link);
      await tester.pumpAndSettle();
      expect(find.text(link), findsOneWidget);
      expect(guest.asked, isEmpty);
      expect(c.read(roomLinkProvider), isNull);
      await tester.tap(join(tester).last);
      await tester.pumpAndSettle();
      expect(guest.asked, [('10.0.0.5', 'K7Q2M9', 'host')]);
    });

    testWidgets('a code with no locked room, and nothing found', (
      tester,
    ) async {
      await open(tester);
      final l10n = _l10n(tester);
      expect(find.text(l10n.roomSearching), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text(l10n.roomNoneNearby), findsOneWidget);
      await type(tester, 'K7Q2M9');
      expect(find.text(l10n.roomCodeNoRooms), findsOneWidget);
      expect(guest.asked, isEmpty);
    });
  });

  group('listen together settings', () {
    Future<void> open(WidgetTester tester, {double width = 390}) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => Center(
            child: FlumaelButton(
              label: 'open',
              onTap: () => showRoomSettings(context),
            ),
          ),
        ),
        width: width,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Finder switchOf(String label) => find.byWidgetPredicate(
      (w) => w is FlumaelSwitch && w.semanticLabel == label,
    );

    RoomHostState host(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(FlumaelSwitch).first),
    ).read(roomHostProvider)!;

    testWidgets('the sheet sets the open room and what it shares', (
      tester,
    ) async {
      await open(tester);
      final l10n = _l10n(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FlumaelSwitch).first),
      );
      final defaults = container.read(roomSettingsControllerProvider);
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(switchOf(l10n.roomAskBeforeJoin));
      expect(host(tester).askBeforeJoin, isFalse);
      await tap(switchOf(l10n.roomRememberedComeIn));
      expect(host(tester).rememberedComeIn, isFalse);
      await tap(find.text(l10n.roomPresetAll));
      expect(host(tester).joinPermissions, RoomPermissions.all);
      // The library is this device's: shared or not, in any room.
      await tap(switchOf(l10n.roomShareLibrary));
      expect(
        container.read(roomSettingsControllerProvider).shareLibrary,
        !defaults.shareLibrary,
      );
      // Playlists are shared only while the library is.
      if (!container.read(roomSettingsControllerProvider).shareLibrary) {
        await tap(switchOf(l10n.roomShareLibrary));
      }
      await tap(switchOf(l10n.roomSharePlaylists));
      expect(
        container.read(roomSettingsControllerProvider).sharePlaylists,
        !defaults.sharePlaylists,
      );
    });

    testWidgets('who is remembered is there while there is someone', (
      tester,
    ) async {
      await open(tester);
      final l10n = _l10n(tester);
      expect(find.text(l10n.roomRememberedDevices), findsNothing);
      final c = ProviderScope.containerOf(
        tester.element(find.byType(FlumaelSwitch).first),
      );
      await c
          .read(roomSettingsControllerProvider.notifier)
          .remember(
            const RememberedDevice(
              id: 'marta',
              name: 'Marta',
              color: 2,
              permissions: RoomPermissions.canAdd,
            ),
          );
      await tester.pumpAndSettle();
      expect(find.text(l10n.roomRememberedDevices), findsOneWidget);
      expect(find.text('Marta'), findsOneWidget);
      final forget = find.text(l10n.roomForgetDevice);
      await tester.ensureVisible(forget);
      await tester.tap(forget);
      await tester.pumpAndSettle();
      expect(c.read(roomSettingsControllerProvider).remembered, isEmpty);
      expect(find.text(l10n.roomRememberedDevices), findsNothing);
    });

    testWidgets('it lays out in a wide window', (tester) async {
      await open(tester, width: 900);
      expect(tester.takeException(), isNull);
    });
  });

  group("a petal says whose sound is the room's", () {
    bool live(WidgetTester tester, String name) => tester
        .widget<RoomAvatar>(
          find.byWidgetPredicate((w) => w is RoomAvatar && w.name == name),
        )
        .live;
    RoomGuestState inRoom(RoomSyncState sync) =>
        fakeGuestState().copyWith(sync: sync, playing: true);

    Future<FakeRoomGuest> open(WidgetTester tester, RoomSyncState sync) async {
      final guest = FakeRoomGuest(inRoom(sync));
      await _pump(
        tester,
        const RoomView(),
        hosting: false,
        overrides: [roomGuestProvider.overrideWith(() => guest)],
      );
      return guest;
    }

    testWidgets('not before the first reading, then at once', (tester) async {
      final guest = await open(tester, RoomSyncState.unknown);
      final l10n = _l10n(tester);
      expect(live(tester, 'Filip'), isTrue);
      expect(live(tester, 'Alex'), isFalse);
      expect(find.text('Mac, ${l10n.roomSyncArriving}'), findsOneWidget);
      guest.value = inRoom(RoomSyncState.inSync);
      await tester.pumpAndSettle();
      expect(live(tester, 'Alex'), isTrue);
      expect(find.text('Mac, ${l10n.roomSyncArriving}'), findsNothing);
    });

    testWidgets('a realignment leaves it, a drift closes it', (tester) async {
      final guest = await open(tester, RoomSyncState.inSync);
      guest.value = inRoom(RoomSyncState.aligning);
      await tester.pump(const Duration(seconds: 3));
      expect(live(tester, 'Alex'), isTrue);
      guest.value = inRoom(RoomSyncState.inSync);
      await tester.pump(const Duration(seconds: 5));
      expect(live(tester, 'Alex'), isTrue);

      guest.value = inRoom(RoomSyncState.aligning);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(live(tester, 'Alex'), isFalse);
      expect(
        find.text('Mac, ${_l10n(tester).roomSyncAligning}'),
        findsOneWidget,
      );
    });

    testWidgets('none while dropped, held or paused', (tester) async {
      final guest = await open(tester, RoomSyncState.inSync);
      final on = inRoom(RoomSyncState.inSync);
      guest.value = on.copyWith(held: true);
      await tester.pump();
      expect(live(tester, 'Alex'), isFalse);
      expect(live(tester, 'Filip'), isTrue);
      guest.value = on.copyWith(playing: false);
      await tester.pump();
      expect(live(tester, 'Filip'), isFalse);
      guest.value = on.copyWith(
        phase: RoomGuestPhase.reconnecting,
        sync: RoomSyncState.unknown,
      );
      await tester.pump();
      expect(live(tester, 'Filip'), isFalse);
      // Back, and not heard from yet: nothing is left of before.
      guest.value = inRoom(RoomSyncState.unknown);
      await tester.pump();
      expect(live(tester, 'Filip'), isTrue);
      expect(live(tester, 'Alex'), isFalse);
      await tester.pumpAndSettle();
    });
  });
}
