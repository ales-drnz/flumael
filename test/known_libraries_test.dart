// What is kept of the libraries of a server, to draw them while another one is
// in use.

import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/known_libraries.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_music_service.dart';

class _Server extends FakeMusicService implements SeveralLibraries {
  List<MusicLibrary> libraries = const [
    MusicLibrary(id: '1', name: 'Records', type: MusicLibraryType.music),
    MusicLibrary(id: '9', name: 'Films', type: MusicLibraryType.movies),
    MusicLibrary(id: '2', name: 'Vinyl', type: MusicLibraryType.music),
  ];
  final asked = <String>[];

  @override
  Future<List<MusicLibrary>> fetchLibraries() async => libraries;

  @override
  Future<List<MediaEntity>> albumsIn(String libraryId, {int limit = 50}) async {
    asked.add(libraryId);
    return [
      for (final n in ['bare', 'cover'])
        MediaEntity(id: '$libraryId-$n', name: n, type: MediaItemType.album),
    ];
  }
}

void main() {
  late _Server server;
  late SharedPreferences prefs;
  var gone = <String>{};

  ProviderContainer open() => ProviderContainer.test(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      ownServerIdProvider.overrideWithValue('s'),
      currentServerIdProvider.overrideWithValue('s'),
      ownMusicServiceProvider.overrideWithValue(server as MusicService),
      artworkPathProvider.overrideWith((ref, artwork) async {
        final id = (artwork as SingleArtworkRef).itemId;
        return id.endsWith('bare') || gone.contains(id) ? null : '/$id.jpg';
      }),
    ],
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    server = _Server();
    gone = {};
  });

  test('its music libraries, each with a cover there is, are kept', () async {
    final container = open();
    await container.read(knownLibrariesProvider.notifier).look();
    const found = [
      KnownLibrary(id: '1', name: 'Records', album: '1-cover'),
      KnownLibrary(id: '2', name: 'Vinyl', album: '2-cover'),
    ];
    expect(container.read(knownLibrariesProvider)['s'], found);
    // At the next launch too.
    expect(open().read(knownLibrariesProvider)['s'], found);
  });

  test('a cover stays while it is there, and a new name is taken', () async {
    final container = open();
    final known = container.read(knownLibrariesProvider.notifier);
    await known.look();
    server
      ..asked.clear()
      ..libraries = const [
        MusicLibrary(id: '1', name: 'All of it', type: MusicLibraryType.music),
      ];
    await known.look();
    expect(server.asked, isEmpty);
    expect(container.read(knownLibrariesProvider)['s'], const [
      KnownLibrary(id: '1', name: 'All of it', album: '1-cover'),
    ]);
  });

  test('a server removed is forgotten, whatever is written after', () async {
    final container = open();
    final known = container.read(knownLibrariesProvider.notifier);
    await known.look();
    await container.read(serverPurgeHooksProvider).run('s');
    await KnownLibraries.forgetIn(prefs, 's');
    expect(container.read(knownLibrariesProvider), isEmpty);
    expect(open().read(knownLibrariesProvider), isEmpty);
  });
}
