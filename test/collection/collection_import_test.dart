// The sheet of an import: what was found, what was not, a server that does not
// answer, and a file that is not one.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/collection/collection_file.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/collection/collection_file.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_database.dart';
import 'collection_fakes.dart';

class _Files implements CollectionFiles {
  Uint8List? chosen;
  (String, Uint8List)? saved;

  @override
  Future<Uint8List?> open() async => chosen;

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    saved = (name, bytes);
    return true;
  }
}

void main() {
  late FakeServer server;
  late _Files files;
  late ProviderContainer c;
  late bool? done;

  setUp(() {
    done = null;
    files = _Files();
    server = FakeServer(
      artists: [artist('a')],
      albums: [
        album('x', name: 'Mare'),
        album('y', name: 'Alba'),
      ],
    );
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> tap(WidgetTester t, String words) async {
    await t.tap(find.text(words).last);
    await settle(t);
  }

  Future<void> pump(WidgetTester t, {List<MediaEntity> mine = const []}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    c = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        ownServerIdProvider.overrideWithValue('s'),
        currentServerIdProvider.overrideWithValue(null),
        ownMusicServiceProvider.overrideWithValue(server),
        activeRoomLibraryProvider.overrideWithValue(null),
        collectionFilesProvider.overrideWithValue(files),
      ],
    );
    addTearDown(c.dispose);
    await t.runAsync(() async {
      final controller = c.read(collectionProvider.notifier);
      await controller.whenLoaded();
      await controller.addAll(mine);
    });
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Column(
                children: [
                  TextButton(
                    onPressed: () async => done = await importCollection(
                      context,
                      ref,
                      server: 'Attic',
                    ),
                    child: const Text('in'),
                  ),
                  TextButton(
                    onPressed: () => exportCollection(context, ref),
                    child: const Text('out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Uint8List file(List<MediaEntity> pieces) =>
      CollectionFile.encode(Collection(pieces: pieces));
  List<String> pieces() => [
    for (final p in c.read(collectionProvider).pieces) p.name,
  ];

  testWidgets('what is there goes in, and what is not is named', (t) async {
    await pump(t);
    files.chosen = file([
      album('x', name: 'Mare'),
      album('n', name: 'Nowhere'),
    ]);
    await tap(t, 'in');
    expect(find.text('Found 1 of 2'), findsOneWidget);
    expect(find.text('Nowhere'), findsOneWidget);
    // Nothing until it is said.
    expect(pieces(), isEmpty);
    await tap(t, 'Import');
    expect(done, isTrue);
    expect(pieces(), ['Mare']);
    expect(c.read(collectionProvider).on, isTrue);
    await tap(t, 'Undo');
    expect(pieces(), isEmpty);
    expect(c.read(collectionProvider).on, isFalse);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('beside what is in, or in its place', (t) async {
    await pump(t, mine: [album('y', name: 'Alba')]);
    files.chosen = file([album('x', name: 'Mare')]);
    await tap(t, 'in');
    await tap(t, 'Add to mine');
    expect(pieces(), ['Alba', 'Mare']);
    files.chosen = file([artist('a')]);
    await tap(t, 'in');
    await tap(t, 'Replace');
    expect(pieces(), ['a']);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a server that does not answer is asked again', (t) async {
    await pump(t, mine: [album('y', name: 'Alba')]);
    files.chosen = file([album('x', name: 'Mare')]);
    server.away = const SocketException('gone');
    await tap(t, 'in');
    expect(
      find.text("Attic isn't responding. Try again in a while."),
      findsOneWidget,
    );
    expect(pieces(), ['Alba']);
    server.away = null;
    await tap(t, 'Try again');
    expect(find.text('Found 1 of 1'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('another kind of file is said, and changes nothing', (t) async {
    await pump(t, mine: [album('y', name: 'Alba')]);
    files.chosen = utf8.encode('{"name": "something else"}');
    await tap(t, 'in');
    expect(find.text('This file is not a Flumael Library.'), findsOneWidget);
    expect(done, isFalse);
    expect(pieces(), ['Alba']);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('an export is read back', (t) async {
    await pump(t, mine: [album('y', name: 'Alba')]);
    await tap(t, 'out');
    expect(files.saved!.$1, endsWith('.json'));
    expect(CollectionFile.decode(files.saved!.$2).single.name, 'Alba');
    await t.pumpWidget(const SizedBox());
  });
}
