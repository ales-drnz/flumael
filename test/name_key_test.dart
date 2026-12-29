import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/name_key.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/db_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// Accents, in what is typed and in the order of the lists.

class _Service extends DbMusicService {
  _Service(LocalMusicDatabase db)
    : super(db: db, serverId: 's', indexingNotifier: LocalIndexingNotifier());

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  test('a name without its accents, in small letters', () {
    expect(
      [
        'Perché', 'PERCHE\u0301', 'È sera', 'Björsk', 'Skagur Mós', 'Œuvre', //
        'Straße', 'Łódź', 'İstanbul', 'Ёлка', 'Ελλάς', 'Don’t', '100%', '東京',
      ].map(nameKey),
      [
        'perche', 'perche', 'e sera', 'bjorsk', 'skagur mos', 'oeuvre', //
        'strasse', 'lodz', 'istanbul', 'елка', 'ελλασ', "don't", '100%', '東京',
      ],
    );
  });

  late LocalMusicDatabase db;
  late _Service service;

  setUp(() async {
    db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    service = _Service(db);
    for (final (i, (title, artist, album)) in const [
      ('Zibaldo', 'Ann', 'Sea'),
      ('Perché', 'Ann', 'Sea'),
      ('È sera', 'Zoë', 'Été'),
      ('Fuori', 'Ann', 'Sea'),
      ('Domani', 'Ann', 'Sea'),
    ].indexed) {
      await db
          .into(db.localTracks)
          .insert(
            LocalTracksCompanion.insert(
              id: 't$i',
              serverId: 's',
              filePath: '/$i',
              title: title,
              artistName: Value(artist),
              albumName: Value(album),
              titleKey: Value(nameKey(title)),
              namesKey: Value(nameKey('$artist\n$album')),
            ),
          );
    }
  });
  tearDown(() => db.close());

  test('are not needed to find a song, an artist or an album', () async {
    Future<List<String>> found(String term) async => [
      for (final s in (await service.search(term)).songs) s.name,
    ];
    expect(await found('perche'), ['Perché']);
    expect(await found('PERCHÉ'), ['Perché']);
    expect(await found('zoe'), ['È sera']);
    expect(await found('ete'), ['È sera']);
    expect(await found('nè'), isEmpty);
    expect(
      [for (final s in await service.getSongs(searchTerm: 'zoe')) s.name],
      ['È sera'],
    );
  });

  test('do not move a name from its letter', () async {
    final songs = await service.getSongs(sortBy: SortField.name);
    expect(
      [for (final s in songs) s.name],
      ['Domani', 'È sera', 'Fuori', 'Perché', 'Zibaldo'],
    );
    expect(
      [for (final l in await service.songLetters()) l.letter],
      ['D', 'E', 'F', 'P', 'Z'],
    );
  });

  test('a playlist made and renamed is found too', () async {
    final list = await service.createPlaylist('Città');
    Future<int> found(String term) async =>
        (await service.getPlaylists(searchTerm: term)).length;
    expect(await found('citta'), 1);
    await service.renamePlaylist(list.id, 'Papà');
    expect(await found('citta'), 0);
    expect(await found('papa'), 1);
  });
}
