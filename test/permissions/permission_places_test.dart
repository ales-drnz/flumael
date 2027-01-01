// Where a refused permission is said: the settings, and a page whose server
// is on the local network.

import 'dart:io';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/app_notifications.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/services/notifications/app_notification.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/permissions/permissions_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_permissions.dart';
import '../notifications/notifications_test.dart' show FakeBackend;
import '../settings/server_fakes.dart';

class _Using extends FakeServers {
  _Using(this.server) : super([server]);

  final MusicServer server;

  @override
  Future<MusicServiceControllerState> build() async =>
      MusicServiceControllerState(servers: [server], currentServer: server);
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Future<(FakePermissions, FakeBackend)> pump(
    WidgetTester tester,
    Widget page, {
    required FakePermissions permissions,
    String url = 'http://192.168.1.9:8096',
    Map<String, Object> saved = const {},
  }) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final notifications = FakeBackend()
      ..granted = NotificationPermission.denied;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          permissionBackendProvider.overrideWithValue(permissions),
          deviceNetworkProvider.overrideWithValue(const WifiOnly()),
          notificationBackendProvider.overrideWithValue(notifications),
          musicServiceControllerProvider.overrideWith(
            () => _Using(
              MusicServer(id: 's', name: 'Casa', url: url, type: 'jellyfin'),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: page,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (permissions, notifications);
  }

  const home = Scaffold(
    body: PageMessage(
      icon: AppIcons.cloud_off,
      title: 'Failed',
      error: SocketException('no route'),
    ),
  );
  const refused = {'permission_localNetwork': 'blocked'};

  testWidgets('a page says that the network is refused, and the way', (
    tester,
  ) async {
    final (permissions, _) = await pump(
      tester,
      home,
      saved: refused,
      permissions: FakePermissions(
        has: {SystemPermission.localNetwork},
        answer: PermissionAnswer.blocked,
      ),
    );
    expect(find.text(l10n.permissionNetworkOff), findsOneWidget);
    expect(find.text(l10n.permissionNetworkOffServer('Casa')), findsOneWidget);
    await tester.tap(find.text(l10n.permissionOpenSettings));
    expect(permissions.opened, [SystemSettingsPage.app]);
  });

  testWidgets('not of a server that is elsewhere', (tester) async {
    await pump(
      tester,
      home,
      saved: refused,
      url: 'https://8.8.8.8',
      permissions: FakePermissions(
        has: {SystemPermission.localNetwork},
        answer: PermissionAnswer.blocked,
      ),
    );
    expect(find.text(l10n.noConnection), findsOneWidget);
  });

  testWidgets('the Permissions page: asked once, then the settings', (
    tester,
  ) async {
    final (permissions, notifications) = await pump(
      tester,
      const PermissionsPage(),
      permissions: FakePermissions(
        has: {SystemPermission.localNetwork},
        answer: PermissionAnswer.blocked,
      ),
    );
    await tester.tap(find.text(l10n.permissionGive).first);
    await tester.pumpAndSettle();
    expect(permissions.asked, [true]);
    await tester.tap(find.text(l10n.permissionOpenSettings));
    expect(permissions.opened, [SystemSettingsPage.app]);
    await tester.tap(find.text(l10n.permissionGive));
    await tester.pumpAndSettle();
    expect(notifications.permissionRequests, 1);
    expect(find.byIcon(AppIcons.check_circle), findsOneWidget);
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));
}
