// Adding a source: what goes wrong is written under the field it is about,
// a server with several music libraries asks which, and the page ends on
// Home.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_ping_provider.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/infrastructure/servers/nearby_servers.dart';
import 'package:flumael/infrastructure/servers/samba/samba_folders.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/servers/add_server_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_permissions.dart';
import '../welcome/welcome_fakes.dart'
    show SetupLibrary, SetupPlexServer, SetupServers;
import 'server_fakes.dart';

class _Picker extends FilePickerPlatform {
  _Picker(this.answer, {this.fails = false});

  String? answer;
  final bool fails;

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    Object? androidOptions,
    Object? linuxOptions,
    Object? webOptions,
    Object? windowsOptions,
  }) async => fails ? throw StateError('no window') : answer;
}

class _Folders implements SambaFolders {
  final asked = <String>[];
  final refused = <String>{};
  bool closed = false;

  @override
  Future<SambaContent> read(SambaPath path) async {
    asked.add(path.joined);
    if (refused.contains(path.joined)) throw const SocketException('refused');
    return switch (path.joined) {
      '' => (folders: ['Backup', 'Media'], songs: 0),
      'Media' => (folders: ['Music', 'Photos'], songs: 0),
      'Media/Music' => (folders: ['Folk', 'Jazz'], songs: 3),
      _ => (folders: const <String>[], songs: 0),
    };
  }

  @override
  Future<void> close() async => closed = true;
}

const _music = MusicLibrary(
  id: 'm1',
  name: 'Music',
  type: MusicLibraryType.music,
);
const _live = MusicLibrary(
  id: 'm2',
  name: 'Concerts',
  type: MusicLibraryType.music,
);
const _films = MusicLibrary(
  id: 'f',
  name: 'Films',
  type: MusicLibraryType.movies,
);

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  late List<String> went;

  Future<void> open(
    WidgetTester tester,
    String type,
    FakeServers controller, {
    bool answers = true,
    bool byPassword = true,
    List<NearbyServer> nearby = const [],
    SambaFolders? folders,
    Size size = const Size(900, 1200),
    FakePermissions? permissions,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    went = [];
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          permissionBackendProvider.overrideWithValue(
            permissions ?? FakePermissions(),
          ),
          deviceNetworkProvider.overrideWithValue(const WifiOnly()),
          musicServiceControllerProvider.overrideWith(() => controller),
          serverPingProvider.overrideWith((ref, _) async => answers),
          nearbyServersProvider.overrideWith((ref, _) => Stream.value(nearby)),
          if (folders != null)
            sambaFoldersProvider.overrideWithValue(
              ({required host, required user, required password}) => folders,
            ),
        ],
        child: MaterialApp(
          navigatorKey: navigator,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          builder: (context, child) =>
              PageOpener(open: (_) {}, go: went.add, child: child!),
          home: Consumer(
            builder: (context, ref, _) {
              ref.watch(musicServiceControllerProvider);
              return const Scaffold();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => AddServerPage(type: type)),
    );
    await tester.pumpAndSettle();
    if (byPassword && type == 'plex') {
      await tester.tap(find.text(l10n.welcomeByPassword));
      await tester.pumpAndSettle();
    }
  }

  Finder field(String label) =>
      find.byWidgetPredicate((w) => w is FlumaelTextField && w.label == label);
  String? errorOf(WidgetTester tester, String label) =>
      tester.widget<FlumaelTextField>(field(label)).error;

  Future<void> goOn(WidgetTester tester) async {
    await tester.tap(find.text(l10n.settingsAddContinue));
    await tester.pumpAndSettle();
  }

  /// The address, on a page of its own but for Plex, and the account.
  Future<void> fill(WidgetTester tester, {String address = 'nas.lan'}) async {
    await tester.enterText(field(l10n.settingsServerAddressField), address);
    if (find.text(l10n.settingsAddContinue).evaluate().isNotEmpty) {
      await goOn(tester);
    }
    await tester.enterText(field(l10n.settingsServersUsernameField), 'alex');
    await tester.enterText(field(l10n.settingsServersPasswordField), 'test');
  }

  Future<void> connect(WidgetTester tester) async {
    await tester.tap(find.text(l10n.commonConnect));
    await tester.pumpAndSettle();
  }

  const network = {SystemPermission.localNetwork};

  testWidgets('a server at home: the system is asked before it', (
    tester,
  ) async {
    final permissions = FakePermissions(has: network);
    final c = FakeServers(const []);
    await open(tester, 'jellyfin', c, permissions: permissions);
    // The servers near here are looked for too.
    expect(find.text(l10n.permissionNetworkSearchTitle), findsOneWidget);
    expect(permissions.asked, isEmpty);
    await tester.tap(find.text(l10n.settingsAddContinue));
    await tester.pump();
    expect(permissions.asked, [true]);
    permissions.say(PermissionAnswer.blocked);
    await tester.pumpAndSettle();
    // Refused, the address can still be typed.
    expect(find.text(l10n.permissionNetworkOff), findsOneWidget);

    permissions.answer = PermissionAnswer.blocked;
    await tester.enterText(
      field(l10n.settingsServerAddressField),
      '192.168.1.9',
    );
    await goOn(tester);
    expect(find.text(l10n.permissionNetworkRefusedTitle), findsOneWidget);
    await tester.tap(find.text(l10n.permissionOtherAddress));
    await tester.pumpAndSettle();
    expect(field(l10n.settingsServerAddressField), findsOneWidget);

    await goOn(tester);
    permissions.answer = PermissionAnswer.granted;
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(field(l10n.settingsServersUsernameField), findsOneWidget);
    expect(c.logins, isEmpty);
  });

  testWidgets('a share: nothing is read of it before the answer', (
    tester,
  ) async {
    final permissions = FakePermissions(
      has: network,
      answer: PermissionAnswer.granted,
    );
    final folders = _Folders();
    await open(
      tester,
      'samba',
      FakeServers(const []),
      folders: folders,
      permissions: permissions,
    );
    expect(find.text(l10n.permissionNetworkSearchTitle), findsOneWidget);
    expect(folders.asked, isEmpty);
    await goOn(tester);
    await tester.enterText(field(l10n.settingsServerAddressField), 'nas.local');
    await goOn(tester);
    expect(folders.asked, ['']);
  });

  testWidgets('a refused sign-in is under the password, until it is typed', (
    tester,
  ) async {
    final c = FakeServers(const [])
      ..refuse = const JellyfinException('x', type: JellyfinErrorType.auth);
    await open(tester, 'jellyfin', c);
    await fill(tester);
    // Enter in the password field connects.
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(c.logins.single.url, 'http://nas.lan:8096');
    expect(c.logins.single.name, 'Jellyfin Server 1');
    expect(
      errorOf(tester, l10n.settingsServersPasswordField),
      l10n.settingsServersSmbAuthFailed,
    );

    await tester.enterText(field(l10n.settingsServersPasswordField), 'other');
    await tester.pump();
    expect(errorOf(tester, l10n.settingsServersPasswordField), isNull);
  });

  testWidgets('no answer, or not Jellyfin, is under the address', (
    tester,
  ) async {
    final c = FakeServers(const []);
    await open(tester, 'jellyfin', c);
    await fill(tester);
    for (final (error, text) in <(Object, String)>[
      (const SocketException('refused'), l10n.settingsServersSmbUnreachable),
      (
        const JellyfinException('x', type: JellyfinErrorType.notFound),
        l10n.settingsServersNotJellyfin,
      ),
    ]) {
      c.refuse = error;
      await connect(tester);
      // Back where it was typed, with the account kept for after.
      expect(errorOf(tester, l10n.settingsServerAddressField), text);
      await goOn(tester);
      expect(errorOf(tester, l10n.settingsServersPasswordField), isNull);
    }
  });

  testWidgets('an address or user that cannot be is not sent', (tester) async {
    final c = FakeServers(const []);
    await open(tester, 'jellyfin', c);
    await goOn(tester);
    expect(
      errorOf(tester, l10n.settingsServerAddressField),
      l10n.settingsServersHostRequired,
    );
    await tester.enterText(field(l10n.settingsServerAddressField), 'my nas');
    await goOn(tester);
    expect(
      errorOf(tester, l10n.settingsServerAddressField),
      l10n.settingsServersAddressInvalid,
    );
    await tester.enterText(field(l10n.settingsServerAddressField), 'nas.lan');
    await goOn(tester);
    await connect(tester);
    expect(
      errorOf(tester, l10n.settingsServersUsernameField),
      l10n.settingsServersUserRequired,
    );
    expect(c.logins, isEmpty);
  });

  testWidgets('Plex: the server is asked before the account', (tester) async {
    final c = FakeServers(const []);
    await open(tester, 'plex', c, answers: false);
    await fill(tester);
    await connect(tester);
    expect(
      errorOf(tester, l10n.settingsServerAddressField),
      l10n.settingsServersSmbUnreachable,
    );
    expect(c.logins, isEmpty);
  });

  testWidgets('Plex: plex.tv not answering is no field\'s error', (
    tester,
  ) async {
    final c = FakeServers(const [])..refuse = const SocketException('refused');
    await open(tester, 'plex', c);
    await fill(tester);
    await connect(tester);
    expect(errorOf(tester, l10n.settingsServerAddressField), isNull);
    expect(find.text(l10n.settingsServersPlexTvUnreachable), findsOneWidget);
  });

  testWidgets('one music library: straight to Home', (tester) async {
    final c = FakeServers(const [], libraries: const [_films, _music]);
    await open(tester, 'jellyfin', c);
    await fill(tester);
    await connect(tester);
    expect(went, ['/']);
    expect(find.byType(AddServerPage), findsNothing);
    expect(c.chosen, isEmpty);
  });

  testWidgets('several: it asks which, music only', (tester) async {
    final c = FakeServers(const [], libraries: const [_music, _films, _live]);
    await open(tester, 'jellyfin', c);
    await fill(tester);
    await connect(tester);
    expect(went, isEmpty);
    expect(find.text('Films'), findsNothing);
    await tester.tap(find.text('Concerts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.commonDone));
    await tester.pumpAndSettle();
    expect(c.chosen, ['m2']);
    expect(went, ['/']);
  });

  testWidgets('nothing answers there: it is said before the account is asked', (
    tester,
  ) async {
    final c = FakeServers(const []);
    await open(tester, 'jellyfin', c, answers: false);
    await tester.enterText(field(l10n.settingsServerAddressField), 'nas.lan');
    await goOn(tester);
    expect(
      errorOf(tester, l10n.settingsServerAddressField),
      l10n.settingsServersSmbUnreachable,
    );
    expect(field(l10n.settingsServersPasswordField), findsNothing);
  });

  testWidgets('one found on the network gives its address and its name', (
    tester,
  ) async {
    final c = FakeServers(const []);
    await open(
      tester,
      'jellyfin',
      c,
      nearby: const [
        NearbyServer(name: 'Living room', address: 'http://10.0.0.9:8096'),
      ],
    );
    expect(find.text(l10n.settingsAddFound), findsOneWidget);
    await tester.tap(find.text('Living room'));
    await tester.pumpAndSettle();
    await goOn(tester);
    expect(find.text(l10n.settingsAddEnter('Living room')), findsOneWidget);
    await tester.enterText(field(l10n.settingsServersUsernameField), 'alex');
    await connect(tester);
    expect(c.logins.single.url, 'http://10.0.0.9:8096');
    expect(c.logins.single.name, 'Living room');
  });

  group('a folder of this device', () {
    // Through the plugin, also where the tests run on a Mac.
    setUp(() => FolderBookmarks.debugIsNeeded = false);
    tearDown(() {
      FolderBookmarks.debugIsNeeded = null;
      FilePickerPlatform.instance = _Picker(null);
    });

    testWidgets('is one page, and a duplicate is told', (tester) async {
      final c = FakeServers(const [
        MusicServer(id: 'a', name: 'A', url: '/music', type: 'local'),
      ]);
      final picker = _Picker('/music');
      FilePickerPlatform.instance = picker;
      await open(tester, 'local', c);
      Future<void> add() async {
        await tester.tap(find.text(l10n.commonAdd));
        await tester.pumpAndSettle();
      }

      // Nothing to add yet.
      await add();
      expect(c.logins, isEmpty);
      await tester.tap(find.text(l10n.settingsAddChooseFolder));
      await tester.pumpAndSettle();
      await add();
      expect(find.text(l10n.settingsServersFolderAlreadyAdded), findsOneWidget);
      expect(c.logins, isEmpty);

      picker.answer = '/other';
      await tester.tap(find.text(l10n.settingsAddChangeFolder));
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsServersFolderAlreadyAdded), findsNothing);
      await add();
      expect(c.logins.single.url, '/other');
      expect(went, ['/']);
    });

    testWidgets('is typed where the system has no window for it', (
      tester,
    ) async {
      final c = FakeServers(const []);
      FilePickerPlatform.instance = _Picker(null, fails: true);
      await open(tester, 'local', c);
      await tester.tap(find.text(l10n.settingsAddChooseFolder));
      await tester.pumpAndSettle();
      await tester.enterText(field(l10n.settingsAddLocalPathField), '/typed');
      await tester.pump();
      await tester.tap(find.text(l10n.commonAdd));
      await tester.pumpAndSettle();
      expect(c.logins.single.url, '/typed');
    });
  });

  group('a folder of the network', () {
    Future<(FakeServers, _Folders)> atFolders(
      WidgetTester tester, {
      Size size = const Size(900, 1200),
    }) async {
      final c = FakeServers(const []);
      final f = _Folders();
      await open(tester, 'samba', c, folders: f, size: size);
      await tester.enterText(field(l10n.settingsServerAddressField), 'nas.lan');
      await goOn(tester);
      return (c, f);
    }

    testWidgets('opens in its place, and the one pressed is chosen', (
      tester,
    ) async {
      final (c, f) = await atFolders(tester);
      expect(find.text(l10n.settingsAddWhere), findsOneWidget);
      // No share, nothing to add.
      await tester.tap(find.text(l10n.commonAdd));
      await tester.pumpAndSettle();
      expect(c.logins, isEmpty);
      expect(find.text(l10n.settingsAddWhere), findsOneWidget);

      await tester.tap(find.text('Media'));
      await tester.pumpAndSettle();
      expect(find.text('Photos'), findsOneWidget);
      await tester.tap(find.text('Music'));
      await tester.pumpAndSettle();
      expect(find.text('Jazz'), findsOneWidget);
      expect(find.text(l10n.settingsAddSongsHere(3)), findsOneWidget);
      expect(find.text('/Media/Music'), findsOneWidget);

      // Pressed again it closes, still the one chosen, and is not read again.
      await tester.tap(find.text('Music'));
      await tester.pumpAndSettle();
      expect(find.text('Jazz'), findsNothing);
      await tester.tap(find.text('Music'));
      await tester.pumpAndSettle();
      expect(f.asked, ['', 'Media', 'Media/Music']);

      // The second step is the last: the name is the folder's own.
      expect(find.text(l10n.settingsAddContinue), findsNothing);
      await tester.tap(find.text(l10n.commonAdd));
      await tester.pumpAndSettle();
      expect(c.logins.single.url, 'nas.lan/Media/Music');
      expect(c.logins.single.name, 'Music');
      expect(find.text(l10n.settingsAddConnected('Music')), findsNothing);
      expect(went, ['/']);
      expect(f.closed, isTrue);
    });

    testWidgets('one that cannot be opened says so, and is not chosen', (
      tester,
    ) async {
      final (_, f) = await atFolders(tester);
      f.refused.add('Media');
      await tester.tap(find.text('Media'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsServersSmbUnreachable), findsOneWidget);
      expect(find.text(l10n.settingsAddShareHint), findsOneWidget);
      // Pressed again it is tried again.
      f.refused.clear();
      await tester.tap(find.text('Media'));
      await tester.pumpAndSettle();
      expect(find.text('Music'), findsOneWidget);
    });

    testWidgets('a host that does not answer is asked again', (tester) async {
      final c = FakeServers(const []);
      final f = _Folders()..refused.add('');
      await open(tester, 'samba', c, folders: f);
      await tester.enterText(field(l10n.settingsServerAddressField), 'nas.lan');
      await goOn(tester);
      expect(find.text(l10n.settingsServersSmbUnreachable), findsOneWidget);
      f.refused.clear();
      await tester.tap(find.text(l10n.commonTryAgain));
      await tester.pumpAndSettle();
      expect(find.text('Media'), findsOneWidget);
    });

    testWidgets('the way back goes through the steps and keeps the folder', (
      tester,
    ) async {
      await atFolders(tester);
      await tester.tap(find.text('Media'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('nas.lan'), findsOneWidget);
      expect(find.byType(AddServerPage), findsOneWidget);
      await goOn(tester);
      // Open down to where it was.
      expect(find.text('/Media'), findsOneWidget);
      expect(find.text('Music'), findsOneWidget);
    });

    for (final size in const [
      Size(360, 640),
      Size(740, 360),
      Size(1280, 720),
    ]) {
      testWidgets('fits in ${size.width} by ${size.height}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        // Low, the button goes with the page: past what a list has built.
        Future<void> to(Finder what) async {
          await tester.scrollUntilVisible(
            what,
            120,
            scrollable: find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
        }

        Future<void> onwards() async {
          await to(find.text(l10n.settingsAddContinue));
          await goOn(tester);
        }

        await open(
          tester,
          'samba',
          FakeServers(const []),
          folders: _Folders(),
          size: size,
        );
        expect(tester.takeException(), isNull);
        await tester.enterText(
          field(l10n.settingsServerAddressField),
          'nas.lan',
        );
        await onwards();
        expect(tester.takeException(), isNull);
        await to(find.text('Media'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Media'));
        await tester.pumpAndSettle();
        await to(find.text(l10n.commonAdd));
        expect(tester.takeException(), isNull);
      });
    }
  });

  test('a folder is added with its own name, numbered when it is taken', () {
    MusicServer named(String name) =>
        MusicServer(id: name, name: name, url: '', type: 'local');
    String of(String path, [List<String> there = const []]) =>
        folderName(path, there.map(named).toList(), none: 'Whole');
    expect(of('/home/a/Music'), 'Music');
    expect(of('/home/a/Music/'), 'Music');
    expect(of(r'D:\Music'), 'Music');
    expect(of('share/Jazz'), 'Jazz');
    expect(of('share'), 'share');
    expect(of('/home/a/Music', ['Music']), 'Music 2');
    expect(of('/home/a/Music', ['Music', 'Music 2']), 'Music 3');
    for (final nameless in [
      '/',
      r'D:\',
      '/storage/emulated/0',
      '/storage/1A2B-3C4D',
      '/private/var/mobile/x/File Provider Storage',
    ]) {
      expect(of(nameless), 'Whole', reason: nameless);
    }
    expect(of('/storage/emulated/0/Music'), 'Music');
    expect(of('/', ['Whole']), 'Whole 2');
  });

  test('only an answer that is a server\'s is one', () {
    NearbyServer? of(Object? o) => jellyfinAnswer(utf8.encode(jsonEncode(o)));
    final good = of({'Address': 'http://10.0.0.9:8096', 'Name': 'Home'});
    expect(good?.name, 'Home');
    expect(good?.address, 'http://10.0.0.9:8096');
    expect(of({'Address': 'http://h:1', 'Name': 'x' * 500})?.name.length, 60);
    expect(of({'Address': 'http://h:1', 'Name': ' '})?.name, 'h');
    for (final bad in <Object?>[
      null,
      [],
      {'Name': 'Home'},
      {'Address': 'file:///etc/passwd', 'Name': 'a'},
      {'Address': 'javascript:1', 'Name': 'a'},
      {'Address': 'http://user:pw@host', 'Name': 'a'},
      {'Address': 'http://', 'Name': 'a'},
      {'Address': 'http://h/${'x' * 300}', 'Name': 'a'},
      {'Address': 1, 'Name': 'a'},
    ]) {
      expect(of(bad), isNull, reason: '$bad');
    }
    expect(jellyfinAnswer(const [0xff, 0xfe]), isNull);
    expect(jellyfinAnswer(List.filled(5000, 32)), isNull);
  });

  testWidgets('a folder can be left at the first step', (tester) async {
    await open(tester, 'samba', FakeServers(const []));
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(find.byType(AddServerPage), findsNothing);
  });

  group('while it connects', () {
    Future<FakeServers> waiting(WidgetTester tester) async {
      final c = FakeServers(const [])..answer = Completer<void>();
      await open(tester, 'jellyfin', c);
      await fill(tester);
      await tester.tap(find.text(l10n.commonConnect));
      await tester.pump(const Duration(milliseconds: 300));
      expect(c.logins, hasLength(1));
      return c;
    }

    String typed(WidgetTester tester, String label) => tester
        .widget<EditableText>(
          find.descendant(
            of: field(label),
            matching: find.byType(EditableText),
          ),
        )
        .controller
        .text;

    testWidgets('Cancel gives it up and keeps what was typed', (tester) async {
      final c = await waiting(tester);
      await tester.tap(find.text(l10n.commonCancel));
      await tester.pumpAndSettle();
      expect(find.byType(AddServerPage), findsOneWidget);
      expect(typed(tester, l10n.settingsServersUsernameField), 'alex');
      expect(typed(tester, l10n.settingsServersPasswordField), 'test');

      // Its answer comes too late: nothing is added, nothing is said.
      c.refuse = const SocketException('late');
      c.answer!.complete();
      await tester.pumpAndSettle();
      expect(errorOf(tester, l10n.settingsServersPasswordField), isNull);
      expect(went, isEmpty);

      // And it can be tried again.
      c
        ..refuse = null
        ..answer = null;
      await connect(tester);
      expect(went, ['/']);
    });

    testWidgets('leaving the page gives it up', (tester) async {
      final c = await waiting(tester);
      // First to the address, then out.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(typed(tester, l10n.settingsServerAddressField), 'nas.lan');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AddServerPage), findsNothing);
      c.answer!.complete();
      await tester.pumpAndSettle();
      expect(went, isEmpty);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold)),
      );
      expect(
        container.read(musicServiceControllerProvider).value!.servers,
        isEmpty,
      );
    });

    testWidgets('a failure keeps what was typed', (tester) async {
      final c = await waiting(tester);
      c.refuse = const SocketException('refused');
      c.answer!.complete();
      await tester.pumpAndSettle();
      expect(
        errorOf(tester, l10n.settingsServerAddressField),
        l10n.settingsServersSmbUnreachable,
      );
      await goOn(tester);
      expect(typed(tester, l10n.settingsServersPasswordField), 'test');
    });
  });

  group('Plex by code', () {
    // What waits turns for as long as nobody types the code.
    setUp(() {
      final platform =
          TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher;
      platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(platform.clearAccessibilityFeaturesTestValue);
    });

    // Drawn letter by letter, and read aloud so.
    void shows(String code) {
      for (final letter in code.split('')) {
        // A step beside has a number of its own.
        expect(find.text(letter), findsWidgets);
      }
      final spelt = l10n.welcomeCodeLetters(code.split('').join(' '));
      expect(find.bySemanticsLabel(spelt), findsOneWidget);
    }

    testWidgets('the code is shown, and once typed the server is added', (
      tester,
    ) async {
      final c = SetupServers(SetupLibrary());
      await open(tester, 'plex', c, byPassword: false);
      shows('K7RM');
      expect(find.text(l10n.welcomeCodeOpen('plex.tv/link')), findsOneWidget);
      c.link.typed.complete();
      await tester.pumpAndSettle();
      expect(went, ['/']);
      expect(c.service, isNotNull);
      expect(c.logins, isEmpty);
    });

    testWidgets('a code not typed in time gives way to another', (
      tester,
    ) async {
      final c = SetupServers(SetupLibrary());
      await open(tester, 'plex', c, byPassword: false);
      c.link.expire();
      await tester.pumpAndSettle();
      shows('P2XD');
    });

    testWidgets('of several servers, the one chosen', (tester) async {
      final c = SetupServers(
        SetupLibrary(),
        plex: [SetupPlexServer('Casa'), SetupPlexServer('Baita', owned: false)],
      );
      await open(tester, 'plex', c, byPassword: false);
      c.link.typed.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Baita'));
      await tester.pumpAndSettle();
      await connect(tester);
      expect(went, ['/']);
      final state = c.shown;
      expect(state?.currentServer?.name, 'Baita');
    });

    testWidgets('left, it gives the code up', (tester) async {
      final c = SetupServers(SetupLibrary());
      await open(tester, 'plex', c, byPassword: false);
      await tester.tap(find.text(l10n.commonCancel));
      await tester.pumpAndSettle();
      expect(c.link.closed, isTrue);
      expect(went, isEmpty);
    });
  });
}
