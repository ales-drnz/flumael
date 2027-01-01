// The way through a permission on the pages that add a source: why first, then
// the system's question, and nothing tried before its answer.

import 'package:file_picker/file_picker.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/permissions/permission_figure.dart';
import 'package:flumael/shared/widgets/permissions/permission_pass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_permissions.dart';
import '../welcome/welcome_fakes.dart';

class _Picker extends FilePickerPlatform {
  int opened = 0;

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    Object? androidOptions,
    Object? linuxOptions,
    Object? webOptions,
    Object? windowsOptions,
  }) async {
    opened++;
    return null;
  }
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  PassStage stage(WidgetTester t) =>
      t.widget<PermissionFigure>(find.byType(PermissionFigure)).stage;

  Future<Setup> plex(
    WidgetTester tester,
    FakePermissions permissions, {
    bool elsewhere = false,
    Size size = const Size(390, 844),
  }) async {
    final s = await pumpWelcome(
      tester,
      size: size,
      permissions: permissions,
      servers: SetupServers(
        SetupLibrary(),
        plex: [
          SetupPlexServer(
            'Casa',
            localAddresses: ['https://192.168.1.5:32400'],
            isElsewhere: elsewhere,
          ),
        ],
      ),
    );
    await s.tap('Plex');
    s.servers.link.typed.complete();
    await s.settle(800);
    return s;
  }

  testWidgets('Plex: why, the question, and only then the server', (
    tester,
  ) async {
    final permissions = FakePermissions(has: {SystemPermission.localNetwork});
    final s = await plex(tester, permissions);
    expect(find.text(l10n.permissionNetworkTitle), findsOneWidget);
    expect(stage(tester), PassStage.explain);
    expect(permissions.asked, isEmpty);

    await s.tap(l10n.settingsAddContinue);
    expect(permissions.asked, [true]);
    expect(stage(tester), PassStage.asking);
    await s.settle(5000);
    expect(s.servers.link.reached, isEmpty);

    permissions.say(PermissionAnswer.granted);
    await s.settle(6000);
    expect(s.servers.link.reached, [false]);
    expect(find.byType(PermissionFigure), findsNothing);
    expect(s.servers.shown?.currentServer?.name, 'Casa');
    await s.close();
  });

  testWidgets('refused: the settings, and back it connects by itself', (
    tester,
  ) async {
    final permissions = FakePermissions(
      has: {SystemPermission.localNetwork},
      answer: PermissionAnswer.blocked,
    );
    final s = await plex(tester, permissions);
    await s.tap(l10n.settingsAddContinue);
    expect(find.text(l10n.permissionNetworkRefusedTitle), findsOneWidget);
    expect(find.text(l10n.permissionFromInternet), findsNothing);
    await s.tap(l10n.permissionOpenSettings);
    expect(permissions.opened, [SystemSettingsPage.app]);
    expect(s.servers.link.reached, isEmpty);

    permissions.answer = PermissionAnswer.granted;
    await s.settle(9000);
    expect(s.servers.link.reached, [false]);
    expect(s.servers.shown?.currentServer?.name, 'Casa');
    await s.close();
  });

  testWidgets('refused: over the internet, where the server is there too', (
    tester,
  ) async {
    final permissions = FakePermissions(
      has: {SystemPermission.localNetwork},
      answer: PermissionAnswer.blocked,
    );
    final s = await plex(tester, permissions, elsewhere: true);
    await s.tap(l10n.settingsAddContinue);
    await s.tap(l10n.permissionFromInternet);
    await s.settle(4000);
    expect(s.servers.link.reached, [true]);
    await s.close();
  });

  testWidgets('nothing said by the system: it is tried all the same', (
    tester,
  ) async {
    final permissions = FakePermissions(
      has: {SystemPermission.localNetwork},
      answer: PermissionAnswer.unknown,
    );
    final s = await plex(tester, permissions);
    await s.tap(l10n.settingsAddContinue);
    await s.settle(4000);
    expect(s.servers.link.reached, [false]);
    await s.close();
  });

  testWidgets('Jellyfin: another address is one press away', (tester) async {
    final permissions = FakePermissions(
      has: {SystemPermission.localNetwork},
      answer: PermissionAnswer.blocked,
    );
    final s = await pumpWelcome(tester, permissions: permissions);
    await s.tap('Jellyfin');
    await tester.enterText(find.byType(EditableText).first, '192.168.1.9');
    await s.tap(l10n.settingsAddContinue);
    expect(find.text(l10n.permissionNetworkTitle), findsOneWidget);
    await s.tap(l10n.settingsAddContinue);
    await s.tap(l10n.permissionOtherAddress);
    expect(find.byType(PermissionFigure), findsNothing);
    expect(find.text('192.168.1.9'), findsOneWidget);
    await s.close();
  });

  testWidgets('Android: the permission before the folder', (tester) async {
    final permissions = FakePermissions(
      has: {SystemPermission.audio},
      answer: PermissionAnswer.refused,
    );
    // This computer is a Mac.
    FolderBookmarks.debugIsNeeded = false;
    addTearDown(() => FolderBookmarks.debugIsNeeded = null);
    final picker = _Picker();
    final before = FilePickerPlatform.instance;
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = before);
    final s = await pumpWelcome(tester, permissions: permissions);
    await s.tap(l10n.settingsAddLocalHint);
    expect(find.text(l10n.permissionMusicTitle), findsOneWidget);
    await s.tap(l10n.settingsAddContinue);
    expect(find.text(l10n.permissionMusicRefusedLine), findsOneWidget);

    permissions.answer = PermissionAnswer.blocked;
    await s.tap(l10n.permissionAskAgain);
    expect(permissions.asked, [true, false]);
    expect(find.text(l10n.permissionMusicBlockedLine), findsOneWidget);
    await s.tap(l10n.permissionOpenSettings);
    expect(permissions.opened, [SystemSettingsPage.app]);
    expect(picker.opened, 0);

    permissions.allowed = true;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await s.settle();
    expect(picker.opened, 1);
    await s.close();
  });

  for (final (name, size, scale) in [
    ('a phone with large words', const Size(360, 720), 2.0),
    ('a phone on its side', const Size(844, 390), 1.0),
    ('a computer', const Size(1200, 800), 1.0),
  ]) {
    testWidgets('there is room for it on $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final permissions = FakePermissions(
        has: {SystemPermission.localNetwork},
        answer: PermissionAnswer.blocked,
      );
      final s = await plex(tester, permissions, elsewhere: true, size: size);
      await s.tap(l10n.settingsAddContinue);
      expect(tester.takeException(), isNull);
      expect(find.byType(PermissionFigure), findsOneWidget);
      await s.close();
    });
  }
}
