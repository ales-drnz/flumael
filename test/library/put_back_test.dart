// Songs taken out of a playlist go back where they were, whatever happened to
// it meanwhile, and nothing goes in twice.
import 'package:flumael/infrastructure/domain/playlist_groups.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/views/library/utils/put_back.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_music_service.dart';

class _Server extends FakeMusicService {
  _Server(String songs) {
    for (final id in songs.split('')) {
      _add(id);
    }
  }

  List<MediaEntity> list = [];
  int _next = 0;
  final calls = <String>[];

  /// What the next calls throw.
  Object? addError;
  Object? moveError;

  void _add(String id) => list.add(
    MediaEntity(
      id: id,
      name: id,
      type: MediaItemType.song,
      playlistItemId: '${_next++}',
    ),
  );

  String get order => list.map((t) => t.id).join();

  void take(String id) => list.removeWhere((t) => t.id == id);

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async => [
    ...list,
  ];

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {
    calls.add('add ${itemIds.join()}');
    final error = addError;
    addError = null;
    if (error is PartlyAdded) itemIds.take(error.added).forEach(_add);
    if (error != null) throw error;
    itemIds.forEach(_add);
  }

  @override
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  }) async {
    calls.add('move ${entry.id} $newIndex after ${after?.id}');
    final error = moveError;
    moveError = null;
    if (error != null) throw error;
    list.removeWhere((t) => t.playlistItemId == entry.playlistItemId);
    final over = list.indexWhere(
      (t) => t.playlistItemId == after?.playlistItemId,
    );
    expect(newIndex, over + 1, reason: 'both ways of naming a place agree');
    list.insert(newIndex, entry);
  }
}

void main() {
  /// Takes [gone] out of [server].
  PutBack taken(_Server server, String gone) {
    final before = [...server.list];
    gone.split('').forEach(server.take);
    return PutBack(
      service: server,
      playlistId: 'p',
      before: before,
      gone: [
        for (final (i, t) in before.indexed)
          if (gone.contains(t.id)) i,
      ],
    );
  }

  test('one, in the middle, first and last', () async {
    for (final (id, calls) in [
      ('c', ['add c', 'move c 2 after b']),
      ('a', ['add a', 'move a 0 after null']),
      // The end is where it goes by itself.
      ('e', ['add e']),
    ]) {
      final server = _Server('abcde');
      await taken(server, id).run();
      expect(server.order, 'abcde');
      expect(server.calls, calls);
    }
  });

  test('several, side by side or not', () async {
    for (final gone in ['bc', 'ace', 'abcde', 'de']) {
      final server = _Server('abcde');
      await taken(server, gone).run();
      expect(server.order, 'abcde', reason: gone);
    }
  });

  test('the playlist changed meanwhile: after what was over it', () async {
    final server = _Server('abcde');
    final back = taken(server, 'd');
    server
      ..take('c')
      .._add('z');
    await back.run();
    expect(server.order, 'abdez');
  });

  test('added but not moved, another go only moves', () async {
    final server = _Server('abcde')..moveError = Exception('no');
    final back = taken(server, 'b');
    await expectLater(back.run(), throwsException);
    expect(back.added, isTrue);
    expect(server.order, 'acdeb');
    await back.run();
    expect(server.order, 'abcde');
    expect(server.calls.where((c) => c.startsWith('add')), hasLength(1));
  });

  test('added in part, another go adds the rest', () async {
    final server = _Server('abcde')
      ..addError = PartlyAdded(1, 2, Exception('no'));
    final back = taken(server, 'bd');
    await expectLater(back.run(), throwsA(isA<PartlyAdded>()));
    expect(back.added, isFalse);
    await back.run();
    expect(server.order, 'abcde');
    expect(server.calls.take(2), ['add bd', 'add d']);
  });

  test('a server that did not add it moves nothing else', () async {
    final server = _Server('aba');
    final before = [...server.list];
    server.list.removeLast();
    final back = PutBack(
      service: _Deaf(server),
      playlistId: 'p',
      before: before,
      gone: [2],
    );
    await expectLater(back.run(), throwsStateError);
    expect(server.order, 'ab');
  });
}

/// Says yes, and adds nothing: a song already in the playlist.
class _Deaf extends FakeMusicService {
  _Deaf(this.server);
  final _Server server;

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {}

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) =>
      server.getPlaylistTracks(playlistId);
}
