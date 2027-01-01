// What a folder's library makes of its files and folders: albums of several
// artists, names written in two ways, discs, covers, dates, playlists, and
// folders that cannot be read.

import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/domain/m3u.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/servers/local/local_music_service.dart';
import 'package:flumael/infrastructure/servers/samba/samba_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/folder_names.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/views/library/utils/put_back.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_database.dart';
import '../helpers/memory_path_provider.dart';
import '../helpers/tagged_mp3.dart';

const _s = 'srv';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalMusicDatabase db;
  late Directory root;
  late LocalMusicService library;

  setUp(() async {
    installMemoryPathProvider(prefix: 'flumael_folder_test_');
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
      ],
    );
    addTearDown(container.dispose);
    db = memoryDatabase();
    // A name that must never be taken for an artist's.
    final above = await Directory.systemTemp.createTemp('flumael_folder_');
    addTearDown(() => above.deleteSync(recursive: true));
    root = await Directory('${above.path}/Nobody').create();
    library = LocalMusicService(
      db: db,
      serverId: _s,
      serverName: 'Folder',
      rootPath: root.path,
      indexingNotifier: container.read(localIndexingProvider.notifier),
    );
  });

  File file(String path) => File(p.join(root.path, path));

  Future<void> write(String path, List<int> bytes, {DateTime? at}) async {
    await file(path).parent.create(recursive: true);
    await file(path).writeAsBytes(bytes);
    if (at != null) await file(path).setLastModified(at);
  }

  Future<void> song(
    String path, {
    String? artist,
    String? album,
    String? of,
    bool compilation = false,
    List<int>? picture,
    DateTime? at,
  }) => write(
    path,
    taggedMp3(
      title: p.basenameWithoutExtension(path),
      artist: artist,
      album: album,
      of: of,
      compilation: compilation,
      picture: picture,
    ),
    at: at,
  );

  Future<void> index({bool rebuild = false}) =>
      library.startIndexing(force: true, override: rebuild);

  Future<Map<String, MediaEntity>> songs() async => {
    for (final s in await library.getSongs(limit: 100)) s.name: s,
  };
  Future<List<String>> names(Future<List<MediaEntity>> items) async => [
    for (final i in await items) i.name,
  ];

  group('albums and artists', () {
    test('an album of several artists is one', () async {
      await song(
        'Hits/CD1/a.mp3',
        artist: 'Ann',
        album: 'Hits',
        compilation: true,
      );
      await song(
        'Hits/CD2/b.mp3',
        artist: 'Bob',
        album: 'Hits',
        compilation: true,
      );
      // The same title in another folder is another album.
      await song('Other/c.mp3', artist: 'Cy', album: 'Hits', compilation: true);
      // Its own album stays its own.
      await song(
        'Ann/d.mp3',
        artist: 'Ann',
        album: 'Sea',
        of: 'Ann',
        compilation: true,
      );
      await index();

      final albums = await library.getAlbums();
      expect(albums.map((a) => a.name), ['Hits', 'Hits', 'Sea']);
      final hits = albums.where((a) => a.name == 'Hits').toList();
      expect(hits.map((a) => a.childCount), unorderedEquals([2, 1]));
      final two = hits.firstWhere((a) => a.childCount == 2);
      expect((two.artist, two.artistId), ('Various Artists', null));
      expect(await names(library.getAlbumTracks(two.id)), ['a', 'b']);
      expect((await songs())['a']!.artist, 'Ann');
      expect(await names(library.getArtists()), ['Ann', 'Bob', 'Cy']);
    });

    test(
      'one name written in two ways is one artist, spelt as most have it',
      () async {
        await song('1/a.mp3', artist: 'Ok/Ko', album: 'Power');
        await song('2/b.mp3', artist: 'OK/KO', album: 'Power');
        await song('3/c.mp3', artist: 'OK/KO', album: 'power');
        // Precomposed, and in pieces.
        await song('4/d.mp3', artist: 'Bj\u00f6rsk', album: 'Post');
        await song('5/e.mp3', artist: 'Bjo\u0308rsk', album: 'Post');
        await index();
        expect(await names(library.getArtists()), [startsWith('Bj'), 'OK/KO']);
        final albums = await library.getAlbums();
        expect(albums.map((a) => a.name), ['Post', 'Power']);
        expect(albums.map((a) => a.childCount), [2, 3]);
        expect(albums.last.artist, 'OK/KO');
      },
    );

    test(
      'what is over the library names nobody, and a disc is no album',
      () async {
        await song('loose.mp3');
        await song('Album/in.mp3');
        await song('Ann/Sea/CD1/one.mp3');
        await song('Ann/Sea/Disc 2/two.mp3');
        await index();
        final all = await songs();
        expect(
          (all['loose']!.artist, all['loose']!.album),
          ('Unknown Artist', 'Unknown Album'),
        );
        expect(
          (all['in']!.artist, all['in']!.album),
          ('Unknown Artist', 'Album'),
        );
        for (final (name, disc) in [('one', 1), ('two', 2)]) {
          final track = all[name]!;
          expect((track.artist, track.album), ('Ann', 'Sea'));
          expect(track.parentIndexNumber, disc);
        }
        expect(all['one']!.albumId, all['two']!.albumId);
      },
    );

    test('which folders are discs', () {
      for (final name in [
        'CD1',
        'cd 02',
        'Disc 2',
        'Disk_3 - Live',
        'Disco 1',
      ]) {
        expect(FolderNames.isDisc(name), isTrue, reason: name);
      }
      for (final name in ['CD', 'Discovery', 'Disc 2nd', 'Disco 2000', '1']) {
        expect(FolderNames.isDisc(name), isFalse, reason: name);
      }
    });
  });

  test('a song is as new as when it was first seen, whatever is done to its '
      'file', () async {
    final first = DateTime(2021);
    await song('Ann/Sea/old.mp3', at: DateTime(2020));
    await song('Ann/Sea/less old.mp3', at: first);
    await index();
    Future<List<String>> newest() =>
        names(library.getSongs(sortBy: SortField.dateAdded, descending: true));
    // The first time there is no better date than the file's.
    expect(await newest(), ['less old', 'old']);

    // From then on it is the day it came, not the file's.
    await song('Ann/Sky/new.mp3', at: DateTime(2001));
    await index();
    expect(await newest(), ['new', 'less old', 'old']);

    await song('Ann/Sea/old.mp3', artist: 'Ann', at: DateTime(2030));
    await index(rebuild: true);
    expect(await newest(), ['new', 'less old', 'old']);
    expect(
      await names(
        library.getAlbums(sortBy: SortField.dateAdded, descending: true),
      ),
      ['Sky', 'Sea'],
    );
  });

  group('folders that are not read', () {
    void lock(String path) {
      Process.runSync('chmod', ['000', file(path).path]);
      addTearDown(() => Process.runSync('chmod', ['755', file(path).path]));
    }

    test('keep what is in them, and nothing else', () async {
      await song('Ann/Sea/a.mp3');
      await song('Ann/Sky/b.mp3');
      await song('Bob/Sun/c.mp3');
      await index();
      lock('Ann/Sea');
      await file('Ann/Sky/b.mp3').delete();
      await index();
      expect((await songs()).keys, unorderedEquals(['a', 'c']));
    }, skip: Platform.isWindows ? 'needs a folder that will not open' : false);

    test("a system's own are not looked into", () async {
      await song('Ann/Sea/a.mp3');
      for (final (n, folder) in [
        r'$RECYCLE.BIN', '#recycle', '.Trash-1000', '@eaDir', //
        'System Volume Information',
      ].indexed) {
        await song('$folder/x$n.mp3');
      }
      await index();
      expect((await songs()).keys, ['a']);
    });
  });

  group('covers', () {
    const inside = [0xff, 0xd8, 0xff, 1];
    Future<int?> cover(String song) async => (await library.fetchArtworkBytes(
      (await songs())[song]!.albumId!,
    ))?.last;

    test('the front in the folder or the one in the file, as chosen, and any '
        'other image last', () async {
      await song('Ann/Sea/a.mp3', picture: inside);
      await write('Ann/Sea/back.jpg', [2]);
      await write('Ann/Sea/artist.jpg', [3]);
      await write('Ann/Sea/Cover.jpg', [4]);
      // No front: the file's own is surer than an image of any name.
      await song('Ann/Sky/b.mp3', picture: inside);
      await write('Ann/Sky/sky.jpg', [5]);
      await song('Ann/Sun/c.mp3');
      await write('Ann/Sun/sun.jpg', [6]);
      await song('Ann/Fog/d.mp3');
      await write('Ann/Fog/back.jpg', [7]);
      // The album's, for its discs.
      await song('Ann/Ice/CD1/e.mp3');
      await write('Ann/Ice/folder.jpg', [8]);
      await write('Ann/artist.jpg', [9]);
      await index();

      expect(await cover('a'), 1);
      library.updateIndexingOptions(
        const IndexingOptions(preferFolderImages: true),
      );
      expect(await cover('a'), 4);
      expect(await cover('b'), 1);
      expect(await cover('c'), 6);
      expect(await cover('d'), isNull);
      expect(await cover('e'), 8);
      final ann = (await library.getArtists()).single;
      expect(await library.fetchArtworkBytes(ann.id), [9]);
    });

    test('options written by an older version are still read', () {
      final options = IndexingOptions.fromJson({
        'fastIndexing': true,
        'preferFolderImages': true,
      });
      expect(options.preferFolderImages, isTrue);
    });
  });

  test('the songs of this device are not to be downloaded', () {
    expect(library.capabilities.downloads, isFalse);
    expect(library.capabilities.playlistReorder, isTrue);
  });

  group('playlists', () {
    Future<List<String>> tracks(String id) =>
        names(library.getPlaylistTracks(id));

    test('songs are put in order, added once and put back', () async {
      for (final name in ['a', 'b', 'c', 'd']) {
        await song('Ann/Sea/$name.mp3');
      }
      await index();
      final all = await songs();
      final list = await library.createPlaylist(
        'P',
        itemIds: [
          for (final n in ['a', 'b', 'c']) all[n]!.id,
        ],
      );
      await library.addToPlaylist(list.id, [all['a']!.id, all['d']!.id]);
      expect(await tracks(list.id), ['a', 'b', 'c', 'd']);

      await library.movePlaylistItem(list.id, all['d']!, 1);
      expect(await tracks(list.id), ['a', 'd', 'b', 'c']);
      await library.movePlaylistItem(list.id, all['a']!, 3);
      expect(await tracks(list.id), ['d', 'b', 'c', 'a']);
      await library.movePlaylistItem(list.id, all['c']!, 0);
      expect(await tracks(list.id), ['c', 'd', 'b', 'a']);

      final before = await library.getPlaylistTracks(list.id);
      await library.removeFromPlaylist(list.id, [before[1], before[2]]);
      expect(await tracks(list.id), ['c', 'a']);
      await PutBack(
        service: library,
        playlistId: list.id,
        before: before,
        gone: [1, 2],
      ).run();
      expect(await tracks(list.id), ['c', 'd', 'b', 'a']);

      // One that is gone is not counted.
      await file('Ann/Sea/d.mp3').delete();
      await index();
      expect(await tracks(list.id), ['c', 'b', 'a']);
      expect((await library.getPlaylists()).single.childCount, 3);
      expect((await library.getItem(list.id))!.childCount, 3);
      await library.movePlaylistItem(list.id, all['a']!, 1);
      expect(await tracks(list.id), ['c', 'a', 'b']);
    });

    test('a file of the library is one, and follows it', () async {
      await song('Ann/Sea/a.mp3');
      await song('Ann/Sea/b.mp3');
      await File('${root.parent.path}/out.mp3').writeAsBytes(taggedMp3());
      await write(
        'Lists/Mine.m3u8',
        utf8.encode(
          '\uFEFF#EXTM3U\r\n#EXTINF:1,x\r\n..\\Ann\\Sea\\B.mp3\r\n'
          '../../out.mp3\r\nhttp://host/x.mp3\r\n'
          '${file('Ann/Sea/a.mp3').path}\r\n../Ann/Sea/missing.mp3\r\n',
        ),
        at: DateTime(2024),
      );
      await index();
      final list = (await library.getPlaylists()).single;
      expect((list.name, list.childCount, list.smart), ('Mine', 2, true));
      expect(M3u.isFile(list.id), isTrue);
      expect(await tracks(list.id), ['b', 'a']);

      // One of its songs moves.
      await file('Ann/Sea/b.mp3').rename(file('Ann/b.mp3').path);
      await index();
      expect(await tracks(list.id), ['a']);
      await write('Lists/Mine.m3u8', utf8.encode('../Ann/b.mp3\n'));
      await index();
      expect(await tracks(list.id), ['b']);

      await file('Lists/Mine.m3u8').delete();
      await index();
      expect(await library.getPlaylists(), isEmpty);
    });

    test('of a file keep the songs of a folder that could not be '
        'listed', () async {
      await song('a/a.mp3');
      await song('b/b.mp3');
      await write('all.m3u', utf8.encode('a/a.mp3\nb/b.mp3\nc/c.mp3'));
      await index();
      final list = (await library.getPlaylists()).single;
      expect(await tracks(list.id), ['a', 'b']);

      await Process.run('chmod', ['000', file('b').path]);
      await song('c/c.mp3');
      await index();
      await Process.run('chmod', ['755', file('b').path]);
      expect(await tracks(list.id), ['a', 'b', 'c']);
    }, skip: Platform.isWindows);

    test('and one is written as a file that is read the same', () async {
      await song('Ann/Sea/a.mp3');
      await index();
      final a = (await songs())['a']!;
      final paths = await library.pathsOf([a.id, 'gone']);
      expect(paths, {a.id: file('Ann/Sea/a.mp3').path});
      final bytes = M3u.encode([
        (path: paths[a.id]!, title: 'a\nb', artist: 'Ann', seconds: 3),
        (path: 'bad\npath', title: 'x', artist: null, seconds: null),
      ]);
      expect(utf8.decode(bytes), startsWith('#EXTM3U\n#EXTINF:3,Ann - a b\n'));
      expect(M3u.entries(bytes), [paths[a.id]]);
    });

    test('of a share, from its folder', () async {
      Future<String> path(String folder) async {
        final share = SambaMusicService(
          db: db,
          serverId: 'smb',
          serverName: 'Share',
          host: 'nas',
          share: 'music',
          rootPath: folder,
          username: '',
          password: '',
          indexingNotifier: LocalIndexingNotifier(),
        );
        expect(share.capabilities.downloads, isTrue);
        return (await share.pathsOf(['t']))['t']!;
      }

      await db
          .into(db.localTracks)
          .insert(
            LocalTracksCompanion.insert(
              id: 't',
              serverId: 'smb',
              filePath: 'Songs/Ann/a.mp3',
              title: 'a',
            ),
          );
      expect(await path('Songs'), 'Ann/a.mp3');
      expect(await path(''), 'Songs/Ann/a.mp3');
    });
  });
}
