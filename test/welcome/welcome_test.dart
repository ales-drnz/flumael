// The first run: shown once and only to who is new, every step passable,
// nothing added by what was left.

import 'dart:async';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/collection/collection_file.dart';
import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/sheets/cover_wall.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/shared/widgets/wall/wall_covers.dart';
import 'package:flumael/shared/widgets/wall/wall_view.dart';
import 'package:flumael/views/settings/pages/servers/widgets/samba_tree.dart';
import 'package:flumael/views/welcome/taste/artist_wall.dart';
import 'package:flumael/views/welcome/taste/genre_wall.dart';
import 'package:flumael/views/welcome/welcome_gate.dart';
import 'package:flumael/views/welcome/welcome_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/real_fonts.dart';
import 'welcome_fakes.dart';

class _Picker extends FilePickerPlatform {
  _Picker(this.path);

  final String? path;

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    Object? androidOptions,
    Object? linuxOptions,
    Object? webOptions,
    Object? windowsOptions,
  }) async => path;
}

void main() {
  // Folders through the plugin, also where the tests run on a Mac.
  setUp(() => FolderBookmarks.debugIsNeeded = false);
  tearDown(() => FolderBookmarks.debugIsNeeded = null);

  setUpAll(loadRealFonts);

  group('who sees it', () {
    Future<bool> pending(Map<String, Object> prefs) async {
      SharedPreferences.setMockInitialValues(prefs);
      final saved = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(saved)],
      );
      addTearDown(c.dispose);
      return c.read(welcomeGateProvider);
    }

    test('who is new, once', () async {
      expect(await pending({}), isTrue);
      expect(await pending({'welcome_done': true}), isFalse);
    });

    test('not who had a server before it existed', () async {
      expect(
        await pending({'music_service_config': '{"servers":[{"id":"a"}]}'}),
        isFalse,
      );
      expect(await pending({'music_service_config': '{"servers":[]}'}), isTrue);
      expect(await pending({'music_service_config': 'broken'}), isFalse);
    });
  });

  LocalIndexingNotifier indexing(Setup s) =>
      s.container.read(localIndexingProvider.notifier);

  group('Plex', () {
    testWidgets('from the first frame to Home, everything kept', (t) async {
      final s = await pumpWelcome(t);
      expect(find.text('Where is your music?'), findsOneWidget);
      await s.tap('Plex');
      expect(find.text('K'), findsOneWidget);
      expect(find.bySemanticsLabel('Code: K 7 R M'), findsOneWidget);
      await s.tap('Open plex.tv/link');
      expect(find.text('Waiting for the code'), findsOneWidget);
      s.servers.link.typed.complete();
      await s.settle(6000);

      expect(find.byType(GenreWall), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      await s.press('Jazz');
      expect(find.text('Continue'), findsOneWidget);
      await s.tap('Continue');

      expect(find.byType(ArtistWall), findsOneWidget);
      final artist = t.widget<ArtistWall>(find.byType(ArtistWall)).places;
      await s.press(artist.all.first.name);
      await s.tap('Continue');

      expect(find.byType(CoverChoice), findsWidgets);
      final album = t.widget<CoverChoice>(find.byType(CoverChoice).first);
      // The artist's own come first.
      expect(album.entity.artistId, artist.all.first.id);
      await s.press(album.entity.name);
      await s.tap('Continue');

      expect(find.text('What to show'), findsOneWidget);
      await s.tap('Continue');

      expect(s.isHome, isTrue);
      // Everything, unless one says otherwise.
      expect(s.collection.on, isFalse);
      expect(s.collection.pieces, isEmpty);
      expect(s.container.read(welcomeGateProvider), isFalse);
      final (server, answers) = s.kept.single;
      expect(server, 'new');
      expect(answers.genres.values, ['Jazz']);
      expect(answers.artists.single.id, artist.all.first.id);
      expect(answers.albums.single.id, album.entity.id);
      await s.close();
    });

    testWidgets('a code nobody typed gives way to another', (t) async {
      final s = await pumpWelcome(t);
      await s.tap('Plex');
      s.servers.link.expire();
      await s.settle();
      expect(find.bySemanticsLabel('Code: P 2 X D'), findsOneWidget);
      expect(find.text('Open plex.tv/link'), findsOneWidget);
      await s.close();
    });

    testWidgets('plex.tv not answering is said, and asked again', (t) async {
      final s = await pumpWelcome(t);
      s.servers.link.refuse = const SocketException('refused');
      await s.tap('Plex');
      expect(find.text('Try again'), findsOneWidget);
      s.servers.link.refuse = null;
      await s.tap('Try again');
      expect(find.bySemanticsLabel('Code: K 7 R M'), findsOneWidget);
      await s.close();
    });

    testWidgets('two servers are chosen between', (t) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(
          SetupLibrary(),
          plex: [
            SetupPlexServer('Casa'),
            SetupPlexServer('Mare', owned: false),
          ],
        ),
      );
      await s.tap('Plex');
      s.servers.link.typed.complete();
      await s.settle();
      expect(find.text('Choose the server'), findsOneWidget);
      expect(find.text('Shared with you'), findsOneWidget);
      await s.tap('Mare');
      await s.settle(6000);
      expect(find.byType(GenreWall), findsOneWidget);
      await s.close();
    });

    testWidgets('an account without servers says so', (t) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(SetupLibrary(), plex: []),
      );
      await s.tap('Plex');
      s.servers.link.typed.complete();
      await s.settle();
      expect(find.text('This account has no server.'), findsOneWidget);
      expect(find.text('Use address and password'), findsOneWidget);
      await s.close();
    });

    testWidgets('address, user and password still sign in', (t) async {
      final s = await pumpWelcome(t);
      await s.tap('Plex');
      await s.tap('Use address and password');
      expect(s.servers.link.closed, isTrue);
      await t.enterText(find.byType(TextField).at(0), '10.0.0.2');
      await t.enterText(find.byType(TextField).at(1), 'robin');
      await t.enterText(find.byType(TextField).at(2), 'test');
      await s.tap('Connect');
      await s.settle(6000);
      expect(s.servers.logins.single.url, 'http://10.0.0.2:32400');
      expect(find.byType(GenreWall), findsOneWidget);
      await s.close();
    });
  });

  group('Jellyfin', () {
    testWidgets('a wrong address is said under it', (t) async {
      final s = await pumpWelcome(t, reachable: false);
      await s.tap('Jellyfin');
      await s.tap('Continue');
      expect(find.byType(TextField), findsOneWidget);
      await t.enterText(find.byType(TextField), 'nas.lan');
      await s.tap('Continue');
      final f = t.widget<FlumaelTextField>(find.byType(FlumaelTextField));
      expect(f.error, isNotNull);
      expect(s.servers.logins, isEmpty);
      await s.close();
    });

    Future<Setup> account(WidgetTester t, {SetupLibrary? library}) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(library ?? SetupLibrary()),
      );
      await s.tap('Jellyfin');
      // The field has the keyboard already.
      t.testTextInput.enterText('nas.lan:8096');
      await s.tap('Continue');
      await t.enterText(find.byType(TextField).at(0), 'robin');
      await t.enterText(find.byType(TextField).at(1), 'test');
      return s;
    }

    testWidgets('a wrong password is said under it, and mended', (t) async {
      final s = await account(t);
      s.servers.refuse = const JellyfinException(
        'no',
        type: JellyfinErrorType.auth,
      );
      await s.tap('Connect');
      expect(
        t.widget<FlumaelTextField>(find.byType(FlumaelTextField).at(1)).error,
        isNotNull,
      );
      s.servers.refuse = null;
      await s.tap('Connect');
      await s.settle(6000);
      expect(find.byType(GenreWall), findsOneWidget);
      await s.close();
    });

    testWidgets('leaving while it signs in adds nothing', (t) async {
      final s = await account(t);
      s.servers.answer = Completer();
      await s.tap('Connect');
      expect(find.text('Connecting…'), findsOneWidget);
      await s.back();
      expect(find.byType(TextField), findsOneWidget);
      s.servers.answer!.complete();
      await s.settle();
      expect(s.servers.state.value!.servers, isEmpty);
      expect(find.text('nas.lan:8096'), findsOneWidget);
      await s.close();
    });

    testWidgets('the library is chosen where there are several', (t) async {
      final s = await account(
        t,
        library: SetupLibrary(
          libraries: const [
            MusicLibrary(id: '1', name: 'Vinyl', type: MusicLibraryType.music),
            MusicLibrary(id: '2', name: 'Live', type: MusicLibraryType.music),
          ],
        ),
      );
      await s.tap('Connect');
      expect(find.text('Choose the library'), findsOneWidget);
      await s.tap('Live');
      await s.settle(6000);
      expect(s.servers.chosen, ['2']);
      expect(find.byType(GenreWall), findsOneWidget);
      await s.close();
    });

    testWidgets('back from the libraries takes the server away', (t) async {
      final s = await account(
        t,
        library: SetupLibrary(
          libraries: const [
            MusicLibrary(id: '1', name: 'Vinyl', type: MusicLibraryType.music),
            MusicLibrary(id: '2', name: 'Live', type: MusicLibraryType.music),
          ],
        ),
      );
      await s.tap('Connect');
      await s.back();
      expect(s.servers.removed, ['new']);
      expect(find.text('Where is your music?'), findsOneWidget);
      await s.close();
    });
  });

  group('a folder', () {
    testWidgets('of this device, as it is read', (t) async {
      FilePickerPlatform.instance = _Picker('/home/robin/Music');
      final library = SetupLibrary(artistCount: 0);
      final s = await pumpWelcome(t, servers: SetupServers(library));
      await s.tap('On this device');
      expect(find.text('Music'), findsOneWidget);
      expect(find.text('Looking for songs…'), findsOneWidget);
      indexing(s)
        ..startIndexing('new')
        ..updateProgress(scanned: 0, total: 1200);
      await s.settle(200);
      expect(find.text('1,200 songs found'), findsOneWidget);
      expect(find.text('Continue').hitTestable(), findsNothing);
      // Some of them are there: nobody has to wait for the rest.
      library.artistCount = 30;
      await s.settle(2000);
      expect(find.text('Continue').hitTestable(), findsOneWidget);
      library.artistCount = 60;
      indexing(s).finishIndexing('new');
      await s.settle(6500);
      expect(find.byType(GenreWall), findsOneWidget);
      await s.close();
    });

    testWidgets('with nothing in it leads back', (t) async {
      FilePickerPlatform.instance = _Picker('/home/robin/Empty');
      final s = await pumpWelcome(
        t,
        servers: SetupServers(SetupLibrary(artistCount: 0)),
      );
      await s.tap('On this device');
      indexing(s)
        ..startIndexing('new')
        ..finishIndexing('new');
      await s.settle();
      expect(find.text('There are no songs in this folder.'), findsOneWidget);
      await s.tap('Choose another');
      expect(s.servers.removed, ['new']);
      expect(find.text('Where is your music?'), findsOneWidget);
      await s.close();
    });

    testWidgets('not chosen after all changes nothing', (t) async {
      FilePickerPlatform.instance = _Picker(null);
      final s = await pumpWelcome(t);
      await s.tap('On this device');
      expect(find.text('Where is your music?'), findsOneWidget);
      expect(s.servers.logins, isEmpty);
      await s.close();
    });

    testWidgets('of the network: its host, its place, its songs', (t) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(SetupLibrary(artistCount: 0)),
      );
      await s.tap('Network folder');
      await t.enterText(find.byType(TextField).first, 'nas.invalid');
      await s.tap('Continue');
      final browser = t.widget<SambaTree>(find.byType(SambaTree));
      expect(browser.host, 'nas.invalid');
      expect(find.text('Use this folder').hitTestable(), findsNothing);
      browser.onChanged(const SambaPath(share: 'media', folders: ['Music']));
      await s.settle(400);
      await s.tap('Use this folder');
      expect(s.servers.logins.single.url, 'nas.invalid/media/Music');
      expect(find.text('Looking for songs…'), findsOneWidget);
      // A slow share holds nobody.
      await s.tap('Later');
      expect(s.isHome, isTrue);
      expect(s.servers.removed, isEmpty);
      await s.close();
    });
  });

  group('passing over', () {
    testWidgets('all of it from the start', (t) async {
      final s = await pumpWelcome(t);
      await s.tap('Later');
      expect(s.isHome, isTrue);
      expect(s.kept, isEmpty);
      await s.close();
    });

    testWidgets('each question', (t) async {
      final s = await pumpWelcome(t);
      await s.connect();
      for (var i = 0; i < 3; i++) {
        await s.tap('Skip');
      }
      await s.tap('Continue');
      expect(s.isHome, isTrue);
      expect(s.kept, isEmpty);
      // Told once where they are, and they open from there.
      await s.settle(1000);
      expect(find.textContaining('in the Home settings'), findsOneWidget);
      await s.tap('Choose');
      await s.settle(1000);
      expect(find.byType(GenreWall), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      await s.close();
    });

    testWidgets('the rest keeps what was picked', (t) async {
      final s = await pumpWelcome(t);
      await s.connect();
      await s.press('Folk');
      await s.tap('Later');
      expect(s.isHome, isTrue);
      expect(s.kept.single.$2.genres.values, ['Folk']);
      await s.settle(1000);
      expect(find.textContaining('in the Home settings'), findsNothing);
      final asked = s.library.asked.length, covers = s.covers.length;
      await s.settle(5000);
      expect(s.library.asked.length, asked);
      expect(s.covers.length, covers);
      await s.close();
    });
  });

  group('asked again', () {
    const server = MusicServer(
      id: 'mine',
      name: 'Casa',
      url: 'http://example.invalid',
      type: 'plex',
    );
    const before = TasteAnswers(
      genres: {'folk': 'Folk', 'fado': 'Fado'},
      artists: [
        MediaEntity(
          id: 'artist-6',
          name: 'Artist 6',
          type: MediaItemType.artist,
        ),
      ],
    );
    SetupServers servers([SetupLibrary? library]) =>
        SetupServers(library ?? SetupLibrary(), using: server);

    testWidgets('begins from what was said, and takes its place', (t) async {
      final s = await pumpWelcome(
        t,
        servers: servers(),
        before: before,
        again: true,
      );
      await s.settle();
      expect(find.byType(GenreWall), findsOneWidget);
      // Neither the sources nor the first run's own way out.
      expect(find.text('Later'), findsNothing);
      expect(find.text('Plex'), findsNothing);
      // One the wall would not have can still be let go.
      await s.press('Fado');
      await s.press('Jazz');
      await s.tap('Continue');
      expect(find.byType(ArtistWall), findsOneWidget);
      await s.tap('Continue');
      expect(find.byType(CoverChoice), findsWidgets);
      final asked = DateTime.now();
      await s.tap('Done');
      expect(find.text('What to show'), findsNothing);
      expect(s.isHome, isTrue);
      final (id, now) = s.kept.single;
      expect(id, 'mine');
      expect(now.genres.values, ['Folk', 'Jazz']);
      expect(now.artists.single.id, 'artist-6');
      expect(now.since!.isBefore(asked), isFalse);
      // The taste alone: the Library is as it was.
      expect(s.collection.on, isFalse);
      expect(s.collection.pieces, isEmpty);
      await s.settle(1000);
      expect(
        find.text('Your mixes will follow the new choices'),
        findsOneWidget,
      );
      await s.close();
    });

    for (final way in ['Cancel', 'back', 'Esc']) {
      testWidgets('$way changes nothing', (t) async {
        final s = await pumpWelcome(
          t,
          servers: servers(),
          before: before,
          again: true,
        );
        await s.settle();
        await s.press('Jazz');
        await s.tap('Continue');
        expect(find.byType(ArtistWall), findsOneWidget);
        switch (way) {
          case 'Cancel':
            await s.tap('Cancel');
          case 'back':
            await s.back();
            expect(find.byType(GenreWall), findsOneWidget);
            await s.back();
          default:
            await t.sendKeyEvent(LogicalKeyboardKey.escape);
            await s.settle(800);
            await t.sendKeyEvent(LogicalKeyboardKey.escape);
            await s.settle(800);
        }
        expect(find.byType(WelcomePage), findsNothing);
        expect(s.isHome, isTrue);
        expect(s.kept, isEmpty);
        await s.close();
      });
    }

    testWidgets('a server that is away says so, and is asked again', (t) async {
      final library = SetupLibrary()..dead = true;
      final s = await pumpWelcome(t, servers: servers(library), again: true);
      await s.settle();
      expect(find.byType(PageMessage), findsOneWidget);
      library.dead = false;
      await s.tap('Try again');
      await s.settle();
      expect(find.byType(GenreWall), findsOneWidget);
      await s.close();
    });

    testWidgets('a small library says there is nothing to choose', (t) async {
      final s = await pumpWelcome(
        t,
        servers: servers(SetupLibrary(artistCount: 3, each: 1)),
        again: true,
      );
      await s.settle();
      expect(find.text('Nothing to choose from'), findsOneWidget);
      await s.tap('Cancel');
      expect(s.kept, isEmpty);
      await s.close();
    });
  });

  group('what the library says', () {
    testWidgets('a small one is not asked about', (t) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(SetupLibrary(artistCount: 3, each: 1)),
      );
      await s.connect();
      expect(s.isHome, isTrue);
      await s.close();
    });

    testWidgets('one that knows the listener asks all the same', (t) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(SetupLibrary()..heard = true),
      );
      await s.connect();
      expect(find.byType(GenreWall), findsOneWidget);
      await s.tap('Skip');
      expect(find.byType(ArtistWall), findsOneWidget);
      await s.tap('Skip');
      expect(find.byType(CoverChoice), findsWidgets);
      await s.tap('Skip');
      expect(find.text('What to show'), findsOneWidget);
      await s.close();
    });

    testWidgets('one without genres begins with the artists', (t) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(SetupLibrary(genreNames: const [])),
      );
      await s.connect();
      expect(find.byType(ArtistWall), findsOneWidget);
      // Nothing is before it.
      await s.back();
      expect(find.byType(ArtistWall), findsOneWidget);
      await s.close();
    });

    testWidgets('a server that answers nothing leads to Home', (t) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(SetupLibrary()..dead = true),
      );
      await s.connect();
      expect(s.isHome, isTrue);
      await s.close();
    });

    testWidgets('a slow one is never waited for without a way out', (t) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(
          SetupLibrary()..delay = const Duration(seconds: 5),
        ),
      );
      await s.connect();
      await s.settle(5000);
      await s.settle(4000);
      expect(
        find.text('Skip').hitTestable().evaluate().isNotEmpty || s.isHome,
        isTrue,
      );
      if (!s.isHome) await s.tap('Skip');
      await s.close();
    });

    testWidgets('covers that never come hold nobody', (t) async {
      final s = await pumpWelcome(
        t,
        cover: (_) => Completer<Uint8List>().future,
      );
      await s.tap('Plex');
      s.servers.link.typed.complete();
      await s.settle(6500);
      expect(find.byType(GenreWall), findsOneWidget);
      await s.close();
    });

    testWidgets('few covers are asked for at once', (t) async {
      var now = 0, most = 0;
      final s = await pumpWelcome(
        t,
        size: const Size(1440, 900),
        cover: (_) async {
          if (++now > most) most = now;
          await Future<void>.delayed(const Duration(milliseconds: 100));
          now--;
          return null;
        },
      );
      await s.tap('Plex');
      s.servers.link.typed.complete();
      await s.settle(2000);
      expect(most, lessThanOrEqualTo(WallCovers.atOnce));
      expect(most, greaterThan(1));
      await s.settle(6000);
      await s.close();
    });
  });

  group('the artists', () {
    Future<Setup> there(WidgetTester t, {SetupLibrary? library}) async {
      final s = await pumpWelcome(
        t,
        servers: SetupServers(library ?? SetupLibrary()),
      );
      await s.connect();
      await s.tap('Skip');
      return s;
    }

    testWidgets('one found by name stands with the others', (t) async {
      final s = await there(t);
      await s.tap('Find an artist');
      t.testTextInput.enterText('Artist 59');
      await s.settle(600);
      await s.press('Artist 59');
      await s.settle();
      expect(find.byType(TextField), findsNothing);
      final wall = t.widget<ArtistWall>(find.byType(ArtistWall));
      expect(wall.places.all.map((a) => a.id), contains('artist-59'));
      await s.close();
    });

    testWidgets('nobody is not the same as no answer', (t) async {
      final s = await there(t);
      await s.tap('Find an artist');
      await t.enterText(find.byType(TextField), 'nobody');
      await s.settle(600);
      expect(find.text('No artist with this name.'), findsOneWidget);
      s.library.deaf = true;
      await t.enterText(find.byType(TextField), 'nobody at all');
      await s.settle(600);
      expect(find.text('No artist with this name.'), findsNothing);
      expect(
        find.text(
          "The server isn't responding. Check the address and the network.",
        ),
        findsOneWidget,
      );
      await s.close();
    });
  });

  group('what to show', () {
    Future<Setup> there(WidgetTester t, {FakeCollectionFiles? files}) async {
      final s = await pumpWelcome(t, files: files);
      await s.connect();
      await s.press('Folk');
      await s.tap('Continue');
      final wall = t.widget<ArtistWall>(find.byType(ArtistWall));
      await s.press(wall.places.all.first.name);
      await s.tap('Continue');
      final album = t.widget<CoverChoice>(find.byType(CoverChoice).at(3));
      await s.press(album.entity.name);
      await s.tap('Continue');
      return s;
    }

    testWidgets('only what was picked is where the Library begins', (t) async {
      final s = await there(t);
      final picked = s.container.read(collectionProvider);
      expect(picked.pieces, isEmpty);
      await s.tap('Only what I choose');
      await s.back();
      expect(find.byType(CoverChoice), findsWidgets);
      await s.tap('Continue');
      await s.tap('Continue');
      await s.settle(2000);
      expect(s.isHome, isTrue);
      final (_, answers) = s.kept.single;
      expect(s.collection.on, isTrue);
      expect(s.collection.pieces.map((p) => p.id), [
        answers.artists.single.id,
        // One of the artist's own is in with them.
        if (answers.albums.single.artistId != answers.artists.single.id)
          answers.albums.single.id,
      ]);
      await s.close();
    });

    testWidgets('a Library from a file is all there is to say', (t) async {
      final files = FakeCollectionFiles();
      final s = await there(t, files: files);
      // Cancelled: nothing has moved.
      await s.tap('From a file');
      expect(find.text('What to show'), findsOneWidget);
      files.chosen = CollectionFile.encode(
        Collection(pieces: [(await s.library.getAlbums()).first]),
      );
      await s.tap('From a file');
      await s.settle(1000);
      expect(find.text('Found 1 of 1'), findsOneWidget);
      await s.tap('Import');
      await s.settle(2000);
      expect(s.isHome, isTrue);
      expect(s.collection.on, isTrue);
      expect(s.collection.pieces, hasLength(1));
      await s.close();
    });
  });

  testWidgets('back between the questions', (t) async {
    final s = await pumpWelcome(t);
    await s.connect();
    await s.press('Folk');
    await s.tap('Continue');
    await s.tap('Skip');
    expect(find.byType(CoverChoice), findsWidgets);
    await s.back();
    expect(find.byType(ArtistWall), findsOneWidget);
    await s.back();
    expect(find.byType(GenreWall), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    await s.tap('Later');
    expect(s.kept.single.$2.genres.values, ['Folk']);
    await s.close();
  });

  testWidgets('a step on its way out is not built again', (t) async {
    // What flies would lose the places it left.
    final s = await pumpWelcome(t);
    await s.connect();
    await s.press('Folk');
    final genres = t.element(find.byType(GenreWall));
    await t.tap(find.text('Continue').hitTestable());
    for (var i = 0; i < 40 && find.byType(ArtistWall).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 10));
    }
    expect(find.byType(ArtistWall), findsOneWidget);
    expect(t.element(find.byType(GenreWall)), same(genres));
    await s.settle();
    await s.close();
  });

  testWidgets('the keyboard alone', (t) async {
    final s = await pumpWelcome(t, size: const Size(1280, 800));
    Future<void> key(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      await s.settle(700);
    }

    await key(LogicalKeyboardKey.tab);
    // The language, *Later*, then the sources.
    for (var i = 0; i < 3; i++) {
      await key(LogicalKeyboardKey.tab);
    }
    await key(LogicalKeyboardKey.enter);
    expect(find.text('Server address'), findsOneWidget);
    await key(LogicalKeyboardKey.escape);
    expect(find.text('Where is your music?'), findsOneWidget);
    await s.close();
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('the language is the page\'s own, at once', (t) async {
    final s = await pumpWelcome(t);
    await t.tap(find.byTooltip('Language'));
    await s.settle(600);
    await t.tap(find.text('Italiano').last);
    await s.settle(600);
    expect(find.text("Dov'è la tua musica?"), findsOneWidget);
    await s.close();
  });

  testWidgets('a keyboard covers neither the field nor all else', (t) async {
    for (final size in const [Size(320, 568), Size(740, 360), Size(390, 844)]) {
      final s = await pumpWelcome(t, size: size, language: 'it');
      await s.tap('Cartella di rete');
      final keys = size.height > 400 ? 280.0 : 180.0;
      t.view.viewInsets = FakeViewPadding(bottom: keys);
      await s.settle(600);
      await t.showKeyboard(find.byType(TextField).last);
      await s.settle(600);
      final field = t.getRect(find.byType(TextField).last);
      final button = find.text('Continua').hitTestable();
      final end = button.evaluate().isEmpty
          ? size.height - keys
          : t.getRect(button).top;
      expect(field.bottom, lessThanOrEqualTo(end), reason: '$size');
      expect(field.top, greaterThan(0), reason: '$size');
      t.view.resetViewInsets();
      await s.close();
    }
  });

  group('the sources and the window', () {
    List<Rect> tiles(WidgetTester t) => [
      for (final name in [
        'Plex',
        'Jellyfin',
        'Network folder',
        'On this device',
      ])
        t.getRect(
          find.ancestor(of: find.text(name), matching: find.byType(Pressable)),
        ),
    ];

    testWidgets('stay on the squares while it is drawn wider', (t) async {
      final s = await pumpWelcome(t, size: const Size(1100, 1000));
      for (var w = 1100.0; w < 1500; w += 37) {
        t.view.physicalSize = Size(w, 1000);
        await t.pump(const Duration(milliseconds: 16));
        final grid = t.widget<WallView>(find.byType(WallView)).grid;
        for (final tile in tiles(t)) {
          final on = grid.cells
              .map(grid.rect)
              .any((r) => (r.topLeft - tile.topLeft).distance < 0.5);
          expect(on, isTrue, reason: 'at $w: $tile');
        }
      }
      await s.close();
    });

    testWidgets('are whole in any window of a computer', (t) async {
      for (final size in const [
        Size(957, 753),
        Size(957, 620),
        Size(740, 700),
        Size(800, 1000),
        Size(1000, 560),
        Size(1280, 640),
        Size(1440, 900),
      ]) {
        final s = await pumpWelcome(t, size: size);
        for (final tile in tiles(t)) {
          expect(tile.bottom, lessThanOrEqualTo(size.height), reason: '$size');
          expect(tile.left, greaterThanOrEqualTo(0), reason: '$size');
        }
        await s.close();
      }
    });

    testWidgets('and what one asks is clear of the button', (t) async {
      for (final size in const [
        Size(957, 753),
        Size(957, 640),
        Size(1280, 640),
      ]) {
        final s = await pumpWelcome(t, size: size);
        await s.tap('Network folder');
        final last = t.getRect(find.byType(TextField).last);
        final button = t.getRect(find.text('Continue'));
        expect(last.bottom, lessThan(button.top), reason: '$size');
        await s.close();
      }
    });
  });

  testWidgets('a window that changes midway', (t) async {
    final s = await pumpWelcome(t, size: const Size(1440, 900));
    await s.tap('Plex');
    s.servers.link.typed.complete();
    await s.settle(1200);
    t.view.physicalSize = const Size(700, 900);
    await s.settle(6000);
    expect(find.byType(GenreWall), findsOneWidget);
    t.view.physicalSize = const Size(1000, 560);
    await s.settle(600);
    await s.tap('Skip');
    t.view.physicalSize = const Size(320, 568);
    await s.settle(600);
    await s.tap('Skip');
    expect(find.byType(CoverChoice), findsWidgets);
    await s.close();
  });

  // Nothing runs out of its room, in any window, at any size of the words.
  const long = 'A genre whose name is far longer than anybody would expect';
  for (final (w, h) in const [
    (320.0, 568.0),
    (390.0, 844.0),
    (740.0, 360.0),
    (834.0, 1112.0),
    (1000.0, 560.0),
    (1440.0, 900.0),
    (1920.0, 1080.0),
  ]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('${w.toInt()}x${h.toInt()} at $scale', (t) async {
        FilePickerPlatform.instance = _Picker('/home/robin/$long');
        final s = await pumpWelcome(
          t,
          size: Size(w, h),
          textScale: scale,
          reduceMotion: scale == 2,
          servers: SetupServers(
            SetupLibrary(
              genreNames: const ['Folk', long, 'Rock', 'Jazz', 'Soul'],
              nameOf: (i) => i.isEven ? 'Artist $i' : 'Artist $i $long',
            ),
            plex: [
              for (var i = 0; i < 6; i++) SetupPlexServer('Server $i $long'),
            ],
          ),
          reachable: false,
        );
        await s.tap('Jellyfin');
        await s.tap('Continue');
        await t.enterText(find.byType(TextField), 'nas.lan');
        await s.tap('Continue');
        await s.back();
        await s.tap('Network folder');
        await t.enterText(find.byType(TextField).first, 'nas.invalid');
        await s.tap('Continue');
        await s.back();
        await s.back();
        await s.tap('On this device');
        await s.back();
        await s.tap('Plex');
        s.servers.link.typed.complete();
        await s.settle();
        await s.tap('Server 5 $long');
        await s.settle(6000);
        expect(find.byType(GenreWall), findsOneWidget);
        await s.press('Folk');
        await s.tap('Continue');
        expect(find.byType(ArtistWall), findsOneWidget);
        await s.tap('Find an artist');
        await s.back();
        await s.tap('Skip');
        await s.tap('Skip');
        await s.tap('Only what I choose');
        await s.tap('Continue');
        expect(s.isHome, isTrue);
        await s.close();
      });
    }
  }
}
