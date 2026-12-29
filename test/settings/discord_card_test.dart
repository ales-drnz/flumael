// Discord's card in Settings → Sharing: the row of the linked account in its
// three states, and the names of a room.

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/discord/discord_presence_service.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/sharing/sharing_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';

class _Service extends DiscordPresenceService {
  _Service(SharedPreferences prefs, {required bool needsAccount})
    : super(
        account: DiscordAccount(prefs),
        supported: true,
        needsAccount: needsAccount,
      );

  final asked = <String>[];

  DiscordPresenceExtras? extras;

  @override
  void setExtras(DiscordPresenceExtras extras) => this.extras = extras;

  @override
  Future<void> link() async => asked.add('link');

  @override
  Future<void> cancelLink() async => asked.add('cancel');

  @override
  Future<void> unlink() async => asked.add('unlink');
}

class _Player extends PlayerController {
  @override
  Stream<PlaybackSnapshot> build() => const Stream.empty();
}

class _Servers extends MusicServiceController {
  @override
  Future<MusicServiceControllerState> build() async =>
      const MusicServiceControllerState();
}

void main() {
  late AppLocalizations l10n;
  late RoomIdentity me;
  setUpAll(() async {
    me = await RoomIdentity.ephemeral();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Future<_Service> open(
    WidgetTester tester, {
    required bool enabled,
    bool needsAccount = false,
    RoomHostState? room,
  }) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      DiscordPresenceService.enabledPrefKey: enabled,
    });
    final prefs = await SharedPreferences.getInstance();
    final service = _Service(prefs, needsAccount: needsAccount);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          discordPresenceServiceProvider.overrideWithValue(service),
          currentTrackProvider.overrideWith((ref) => Stream.value(null)),
          playerControllerProvider.overrideWith(_Player.new),
          musicServiceControllerProvider.overrideWith(_Servers.new),
          friendsControllerProvider.overrideWith(FakeFriends.new),
          roomHostProvider.overrideWith(() => FakeRoomHost(room)),
          roomGuestProvider.overrideWith(FakeRoomGuest.new),
          roomIdentityProvider.overrideWith((ref) async => me),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: const SharingPage(withDiscord: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return service;
  }

  testWidgets('the account links, waits and unlinks from one button', (
    tester,
  ) async {
    final service = await open(tester, enabled: true);
    expect(find.text(l10n.discordAccountOptional), findsOneWidget);
    await tester.tap(find.text(l10n.discordAccountLink));

    service.account.state.value = DiscordLink.linking;
    await tester.pumpAndSettle();
    expect(find.text(l10n.discordAccountLinking), findsOneWidget);
    await tester.tap(find.text(l10n.commonCancel));

    service.account.state.value = DiscordLink.linked;
    await tester.pumpAndSettle();
    expect(find.text(l10n.discordAccountLinked), findsOneWidget);
    await tester.tap(find.text(l10n.discordAccountUnlink));
    await tester.pumpAndSettle();
    expect(service.asked, ['link', 'cancel', 'unlink']);
  });

  testWidgets('with Discord off an account '
      'can still be unlinked', (tester) async {
    final service = await open(tester, enabled: false);
    expect(find.text(l10n.discordAccountTitle), findsNothing);
    service.account.state.value = DiscordLink.linked;
    await tester.pumpAndSettle();
    expect(find.text(l10n.discordAccountUnlink), findsOneWidget);
  });

  testWidgets('the picture says who is in the room, or how many', (
    tester,
  ) async {
    await open(
      tester,
      enabled: true,
      room: hosting('Serata', [
        member('me', 'Alex', host: true),
        member('a', 'Anna'),
        member('b', 'Leo'),
      ]),
    );
    expect(find.textContaining(l10n.discordRoomCount(3)), findsOneWidget);
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is FlumaelSwitch &&
            w.semanticLabel == l10n.settingsAppearanceDiscordRoomNamesTitle,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining(l10n.discordRoomWithTwo('Anna', 'Leo')),
      findsOneWidget,
    );
  });

  testWidgets('where only the account can show it, the page says so', (
    tester,
  ) async {
    await open(tester, enabled: true, needsAccount: true);
    expect(find.text(l10n.discordAccountNeeded), findsOneWidget);
    // Nobody sees anything yet, and the picture says so.
    expect(find.text(l10n.sharingSeenNoAccount), findsOneWidget);
  });

  testWidgets("the pictures follow the app's theme, and the system's", (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final service = _Service(prefs, needsAccount: false);
    final system = tester.platformDispatcher;
    addTearDown(system.clearPlatformBrightnessTestValue);
    system.platformBrightnessTestValue = Brightness.light;
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        discordPresenceServiceProvider.overrideWithValue(service),
        friendsControllerProvider.overrideWith(FakeFriends.new),
        musicServiceControllerProvider.overrideWith(_Servers.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DiscordPresenceSync(child: SizedBox()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.extras!.dark, isFalse);

    system.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(service.extras!.dark, isTrue);

    final theme = container.read(themeControllerProvider.notifier);
    await theme.setThemeMode(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(service.extras!.dark, isFalse);

    system.platformBrightnessTestValue = Brightness.light;
    await theme.setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(service.extras!.dark, isTrue);
  });
}
