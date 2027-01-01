// A folder the system does not open any more is there, not away: its server
// says so, and its one button has it chosen again.

import 'dart:io';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/servers/providers/sources_provider.dart';
import 'package:flumael/views/settings/pages/servers/widgets/source_tiles.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'server_fakes.dart';

const _bookmarks = MethodChannel('com.flumael/bookmarks');

class _Folders extends FakeServers {
  _Folders(super.saved);

  final reopened = <(String, String)>[];

  @override
  Future<void> reopenFolder(String id, String path) async =>
      reopened.add((id, path));
}

Widget folderTile(MusicServer server) =>
    SourceTiles(sources: [MusicSource(server: server, inUse: false)]);

late SharedPreferences prefs;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  late Directory root;
  late String chosen;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('flumael_folder');
    FolderBookmarks.debugIsNeeded = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          _bookmarks,
          (call) async => call.method == 'pickFolder' ? {'path': chosen} : null,
        );
  });

  tearDown(() {
    FolderBookmarks.debugIsNeeded = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_bookmarks, null);
    root.deleteSync(recursive: true);
  });

  test('only a folder that is there and does not open is asked for', () async {
    final folder = Directory('${root.path}/music')..createSync();
    expect(await FolderBookmarks.needsChoosing('m', folder.path), isFalse);
    expect(
      await FolderBookmarks.needsChoosing('m', '${root.path}/gone'),
      isFalse,
      reason: 'away',
    );

    await Process.run('chmod', ['000', folder.path]);
    addTearDown(() => Process.run('chmod', ['755', folder.path]));
    expect(await FolderBookmarks.needsChoosing('m', folder.path), isTrue);

    FolderBookmarks.debugIsNeeded = false;
    expect(await FolderBookmarks.needsChoosing('m', folder.path), isFalse);
  }, skip: Platform.isWindows ? 'no permissions to take away' : false);

  test('on iOS one that is not seen is asked for, unless it is away', () async {
    FolderBookmarks.debugHidesFolders = true;
    addTearDown(() => FolderBookmarks.debugHidesFolders = null);
    final hidden = '${root.path}/hidden';
    expect(await FolderBookmarks.needsChoosing('m', hidden), isTrue);
    expect(await FolderBookmarks.needsChoosing('m', root.path), isFalse);

    // Its bookmark is kept, and finds nothing now.
    SharedPreferences.setMockInitialValues({'folder_bookmark_m': 'AQID'});
    expect(await FolderBookmarks.needsChoosing('m', hidden), isFalse);
  });

  testWidgets('a hidden folder has it chosen, not only tried again', (
    tester,
  ) async {
    final server = MusicServer(
      id: 'm',
      name: 'Music',
      url: root.path,
      type: 'local',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          musicServiceControllerProvider.overrideWith(() => _Folders([server])),
          serverPingProvider.overrideWith((ref, _) async => false),
          folderToChooseProvider.overrideWith((ref, _) async => true),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: Scaffold(body: folderTile(server)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Folder to choose again'), findsOneWidget);
    await tester.tap(find.byTooltip('More options for Music'));
    await tester.pumpAndSettle();
    expect(find.text('Choose folder'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('its tile has it chosen again, and refuses another folder', (
    tester,
  ) async {
    final server = MusicServer(
      id: 'm',
      name: 'Music',
      url: root.path,
      type: 'local',
    );
    final controller = _Folders([server]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          musicServiceControllerProvider.overrideWith(() => controller),
          serverPingProvider.overrideWith((ref, _) async => true),
          folderToChooseProvider.overrideWith((ref, _) async => true),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: Scaffold(body: folderTile(server)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Folder to choose again'), findsOneWidget);

    Future<void> choose(String path) async {
      chosen = path;
      await tester.runAsync(() async {
        await tester.tap(find.text('Music'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
    }

    await choose(Directory.systemTemp.path);
    expect(controller.reopened, isEmpty);
    expect(find.text("The folder didn't open"), findsOneWidget);
    Navigator.of(tester.element(find.text("The folder didn't open"))).pop();
    await tester.pumpAndSettle();

    await choose(root.path);
    expect(controller.reopened, [('m', root.path)]);
  });
}
