// "Erase all data": asked twice, everything of the app's own goes and nothing
// else, and the app starts again as new.

import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/storage/device_space.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/main.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/home_widget.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/local_data.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/settings/pages/storage/storage_page.dart';
import 'package:flumael/views/settings/pages/storage/widgets/erase_all_card.dart';
import 'package:flumael/views/welcome/welcome_gate.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../friends/friend_fakes.dart';
import 'server_fakes.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.root);
  final String root;

  @override
  Future<String?> getApplicationSupportPath() async => '$root/support';
  @override
  Future<String?> getApplicationCachePath() async => '$root/cache';
  @override
  Future<String?> getApplicationDocumentsPath() async => '$root/documents';
}

class _Session implements AppSession {
  _Session(this.name, this.log, {this.fails = false});
  final String name;
  final List<String> log;
  final bool fails;
  final done = Completer<bool>();

  @override
  Widget get app => MaterialApp(home: Text(name));

  @override
  Future<bool> closeAndErase() {
    log.add('erase $name, on screen: ${find.text(name).evaluate().isNotEmpty}');
    if (fails) throw StateError('stuck');
    return done.future;
  }
}

class _Playback implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('what is erased', () {
    late Directory root;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      root = await Directory.systemTemp.createTemp('erase_all');
      PathProviderPlatform.instance = _Paths(root.path);
      ServerStoragePaths.resetRootsForTesting();
    });
    tearDown(() => root.delete(recursive: true));

    Future<File> write(String path) async {
      final f = File('${root.path}/$path');
      await f.create(recursive: true);
      return f;
    }

    test('files, secrets and settings of the app, and only those', () async {
      final own = [
        await write('support/s1/ab/abc.flac'),
        await write('support/s1/queue_state.json'),
        await write('support/local_music.sqlite'),
        await write('support/local_music.sqlite-wal'),
        await write('support/flumael.log'),
        await write('support/friends.json'),
        await write('cache/s1/ab/abc.jpg'),
        await write('documents/local_music.sqlite'),
      ];
      final music = await write('music/song.flac');
      final letter = await write('documents/letter.txt');
      await Link('${root.path}/support/linked').create('${root.path}/music');
      FlutterSecureStorage.setMockInitialValues({
        'flumael_server_s1_password': 'p',
        'flumael_server_s1_token': 't',
        'flumael_room_identity_seed': 'k',
        'flumael_discord_account': 'd',
        'another_app': 'theirs',
      });
      SharedPreferences.setMockInitialValues({
        WelcomeGate.prefKey: true,
        'music_service_config': '{"servers":[{"id":"s1"}]}',
        'theme': 'dark',
      });
      final prefs = await SharedPreferences.getInstance();

      expect(await LocalData.erase(prefs, serverIds: ['s1']), isTrue);

      for (final f in own) {
        expect(f.existsSync(), isFalse, reason: f.path);
      }
      expect(music.existsSync(), isTrue, reason: 'through the link');
      expect(letter.existsSync(), isTrue);
      expect(Directory('${root.path}/support').listSync(), isEmpty);
      expect(await const FlutterSecureStorage().readAll(), {
        'another_app': 'theirs',
      });
      expect(prefs.getKeys(), isEmpty);

      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);
      expect(c.read(welcomeGateProvider), isTrue, reason: 'as new');
      // And what is written next finds its folders.
      final path = await ServerStoragePaths.songPath('s1', 'abc', 'flac');
      await File(path).writeAsString('x');
    });

    test("the home screen's widget forgets its song", () async {
      const channel = MethodChannel('flumael/home_widget');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      HomeWidget.debugSupported = true;
      addTearDown(() {
        HomeWidget.debugSupported = null;
        messenger.setMockMethodCallHandler(channel, null);
      });
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      MethodCall? told;
      messenger.setMockMethodCallHandler(channel, (call) async {
        told = call;
        return null;
      });
      expect(await LocalData.erase(prefs, serverIds: const []), isTrue);
      expect(told?.method, 'forget');
      expect(told?.arguments, isNull);

      messenger.setMockMethodCallHandler(
        channel,
        (_) => throw PlatformException(code: 'home_widget'),
      );
      expect(await LocalData.erase(prefs, serverIds: const []), isFalse);
    });

    test('with nothing there it is all gone too', () async {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(await LocalData.erase(prefs, serverIds: const []), isTrue);
    });
  });

  group('the button', () {
    Future<List<int>> pump(WidgetTester tester) async {
      final erased = <int>[];
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            musicServiceControllerProvider.overrideWith(
              () => FakeServers(const []),
            ),
            ownServerIdProvider.overrideWithValue(null),
            playbackServiceProvider.overrideWithValue(_Playback()),
            friendsControllerProvider.overrideWith(FakeFriends.new),
            listensHereProvider.overrideWith((_) async => 0),
            storageUsageProvider.overrideWith((_) => const StorageUsage()),
            deviceSpaceReaderProvider.overrideWithValue(() async => null),
            eraseLocalDataProvider.overrideWithValue(() async => erased.add(1)),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: const StoragePage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Erase all data'));
      await tester.pumpAndSettle();
      return erased;
    }

    testWidgets('erases after the second yes only', (tester) async {
      final erased = await pump(tester);
      expect(find.text("Erase all of Flumael's data?"), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Erase everything?'), findsOneWidget);
      expect(erased, isEmpty);
      await tester.tap(find.text('Erase everything'));
      await tester.pumpAndSettle();
      expect(erased, hasLength(1));
    });

    testWidgets('a no at either question leaves all as it is', (tester) async {
      final erased = await pump(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Erase all data'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Erase everything?'), findsNothing);
      expect(erased, isEmpty);
    });
  });

  group('the app', () {
    testWidgets('closes its pages, erases, and opens as new', (tester) async {
      final log = <String>[];
      final old = _Session('old', log);
      final key = GlobalKey<FlumaelRootState>();
      await tester.pumpWidget(
        FlumaelRoot(
          key: key,
          first: old,
          reopen: () async {
            log.add('open');
            return _Session('new', log);
          },
        ),
      );
      final erasing = key.currentState!.erase();
      // Asked twice at once: done once.
      unawaited(key.currentState!.erase());
      await tester.pump();
      await tester.pump();
      expect(log, ['erase old, on screen: false']);
      expect(tester.takeException(), isNull);
      old.done.complete(true);
      await tester.pump();
      await erasing;
      await tester.pump();
      expect(log.last, 'open');
      expect(find.text('new'), findsOneWidget);
    });

    testWidgets('opens again even when closing failed', (tester) async {
      final key = GlobalKey<FlumaelRootState>();
      await tester.pumpWidget(
        FlumaelRoot(
          key: key,
          first: _Session('old', [], fails: true),
          reopen: () async => _Session('new', []),
        ),
      );
      final erasing = key.currentState!.erase();
      await tester.pump();
      await tester.pump();
      await erasing;
      await tester.pump();
      expect(find.text('new'), findsOneWidget);
    });
  });
}
