// Room members' pictures in the Together tab: the host's view and the guest's
// draw each member's picture when it is on this device, the initial otherwise,
// in the same circle. Nothing moves when a picture arrives.

import 'dart:typed_data';

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/room/room_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';

Uint8List _picture(int n) => Uint8List.fromList([...onePixelPng, n]);

final _hostPicture = _picture(1);
final _giuliaPicture = _picture(2);
final _requestPicture = _picture(3);
final _hostKey = friendImageKeyOfBytes(_hostPicture);
final _giuliaKey = friendImageKeyOfBytes(_giuliaPicture);

RoomMember _m(String id, String name, {bool host = false, String? key}) =>
    RoomMember(
      id: id,
      name: name,
      color: 1,
      device: 'PC',
      isHost: host,
      avatarKey: key,
      permissions: host ? RoomPermissions.all : RoomPermissions.listenOnly,
    );

/// The avatar of the row that names [name]: the [RoomAvatar] in the same
/// row as its text.
Finder _avatarOf(String name) => find.descendant(
  of: find
      .ancestor(of: find.text(name), matching: find.byType(PersonRow))
      .first,
  matching: find.byType(RoomAvatar),
);

bool _drawsPicture(WidgetTester tester, Finder avatar) =>
    tester.any(find.descendant(of: avatar, matching: find.byType(Image)));

Future<FakeFriends> _pump(
  WidgetTester tester, {
  RoomHostState? host,
  RoomGuestState? guest,
  Map<String, Uint8List> onDisk = const {},
  double width = 900,
}) async {
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final friends = FakeFriends()..avatarsOnDisk.addAll(onDisk);
  final identity = await tester.runAsync(RoomIdentity.ephemeral);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        roomIdentityProvider.overrideWith((ref) async => identity!),
        // The pictures' store; never a real friends node.
        friendsControllerProvider.overrideWith(() => friends),
        roomHostProvider.overrideWith(() => FakeRoomHost(host)),
        roomGuestProvider.overrideWith(() => FakeRoomGuest(guest)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: RoomView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return friends;
}

void main() {
  late RoomIdentity other;
  setUpAll(() async => other = await RoomIdentity.ephemeral());

  RoomHostState hostState() =>
      hosting('Venerdì', [
        _m('a', 'Alex', host: true, key: _hostKey),
        _m('b', 'Giulia', key: _giuliaKey),
        _m('c', 'Sara'),
      ]).copyWith(
        requests: [
          RoomJoinRequest(
            id: roomMemberId(other.publicKey),
            publicKey: other.publicKey,
            name: 'Marco',
            color: 2,
            device: 'Mac',
            avatarKey: friendImageKeyOfBytes(_requestPicture),
            avatar: _requestPicture,
          ),
        ],
      );

  testWidgets(
    'the host sees the pictures of its members, not of a stranger who asks',
    (tester) async {
      await _pump(
        tester,
        host: hostState(),
        onDisk: {_hostKey: _hostPicture, _giuliaKey: _giuliaPicture},
      );
      expect(tester.takeException(), isNull);
      final l10n = AppLocalizations.of(tester.element(find.byType(Scaffold)));
      expect(_drawsPicture(tester, _avatarOf('Giulia')), isTrue);
      expect(_drawsPicture(tester, _avatarOf(l10n.roomYou('Alex'))), isTrue);
      // No picture announced: the initial.
      expect(_drawsPicture(tester, _avatarOf('Sara')), isFalse);
      expect(find.text(l10n.roomWantsToJoin('Marco')), findsOneWidget);
      // The request carries its picture, which waits until they are let in.
      expect(
        _drawsPicture(
          tester,
          find.byWidgetPredicate((w) => w is RoomAvatar && w.name == 'Marco'),
        ),
        isFalse,
      );
    },
  );

  testWidgets('a picture arriving takes the initial\'s place, same circle', (
    tester,
  ) async {
    final friends = await _pump(tester, host: hostState());
    final avatar = _avatarOf('Giulia');
    expect(_drawsPicture(tester, avatar), isFalse);
    final before = tester.getRect(avatar);

    friends.avatarsOnDisk[_giuliaKey] = _giuliaPicture;
    friends.announcePicture(_giuliaKey);
    await tester.pumpAndSettle();
    expect(_drawsPicture(tester, avatar), isTrue);
    expect(tester.getRect(avatar), before);
  });

  testWidgets('a guest sees the host\'s and the others\' pictures', (
    tester,
  ) async {
    await _pump(
      tester,
      guest: guestIn('Stanza di Filip', [
        _m('h', 'Filip', host: true, key: _hostKey),
        _m('me', 'Alex'),
        _m('g', 'Giulia', key: _giuliaKey),
      ]),
      onDisk: {_hostKey: _hostPicture, _giuliaKey: _giuliaPicture},
    );
    expect(tester.takeException(), isNull);
    final l10n = AppLocalizations.of(tester.element(find.byType(Scaffold)));
    expect(_drawsPicture(tester, _avatarOf('Filip')), isTrue);
    expect(_drawsPicture(tester, _avatarOf(l10n.roomYou('Alex'))), isFalse);
    expect(_drawsPicture(tester, _avatarOf('Giulia')), isTrue);
  });
}
