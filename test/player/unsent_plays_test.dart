// The plays a server did not hear of: told once it answers again, never twice.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:drift/native.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_music_service.dart';
import 'package:flumael/infrastructure/servers/plex/plex_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/services/unsent_plays.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// A server that counts, and can be away or lose an answer.
class _Server extends NullMusicService implements LatePlays {
  bool away = true;

  /// It counts the next play, and its answer never arrives.
  bool losesAnswer = false;

  @override
  bool datesLatePlays = true;

  final counted = <(String, DateTime)>[];
  final last = <String, DateTime>{};
  final gone = <String>{};

  /// Tracks it answers with an error, and tracks it never answers for.
  final fails = <String>{};
  final silent = <String>{};
  Completer<void>? held;

  /// While set, whether a play was heard is not known yet.
  Completer<void>? answer;
  int failed = 0;

  @override
  Future<bool> heardOf(String itemId) async {
    await answer?.future;
    return !away;
  }

  @override
  Future<MediaEntity?> itemNow(String itemId) async {
    await held?.future;
    if (away) throw const SocketException('away');
    if (silent.contains(itemId)) throw TimeoutException('no answer');
    if (fails.contains(itemId)) {
      failed++;
      throw const JellyfinException(
        'boom',
        type: JellyfinErrorType.serverError,
        statusCode: 500,
      );
    }
    if (gone.contains(itemId)) return null;
    return MediaEntity(
      id: itemId,
      name: itemId,
      type: MediaItemType.song,
      lastPlayedAt: last[itemId],
    );
  }

  @override
  Future<void> countPlay(String itemId, DateTime startedAt) async {
    if (away) throw const SocketException('away');
    counted.add((itemId, startedAt));
    last[itemId] = datesLatePlays ? startedAt : DateTime.now();
    if (losesAnswer) {
      losesAnswer = false;
      throw TimeoutException('no answer');
    }
  }
}

class _Value<T> extends Notifier<T> {
  _Value(this._first);
  final T _first;
  @override
  T build() => _first;
  void put(T value) => state = value;
}

class _Network extends DeviceNetwork {
  final back = StreamController<void>.broadcast(sync: true);
  @override
  Future<bool> onMobileData() async => false;
  @override
  Stream<void> get connections => back.stream;
}

class _Http extends http.BaseClient {
  _Http(this.answer);
  final http.Response Function(http.BaseRequest request) answer;
  final asked = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    asked.add(request);
    final r = answer(request);
    return http.StreamedResponse(
      Stream.value(r.bodyBytes),
      r.statusCode,
      headers: {'content-type': 'application/json'},
      request: request,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocalMusicDatabase db;
  late _Server server;
  late _Network network;
  final evening = DateTime(2026, 12, 20, 21);

  setUp(() {
    db = LocalMusicDatabase.forTesting(NativeDatabase.memory());
    server = _Server();
    network = _Network();
  });
  tearDown(() => db.close());

  ProviderContainer open({String id = 's', MusicService? service}) {
    final c = ProviderContainer(
      overrides: [
        localMusicDatabaseProvider.overrideWithValue(db),
        ownServerIdProvider.overrideWithValue(id),
        ownMusicServiceProvider.overrideWithValue(service ?? server),
        deviceNetworkProvider.overrideWithValue(network),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> play(
    ProviderContainer c,
    String track,
    DateTime at, {
    Duration played = const Duration(minutes: 3),
    Duration? length = const Duration(minutes: 4),
    String on = 's',
  }) => c
      .read(unsentPlaysProvider)
      .stopped(on, track, startedAt: at, played: played, length: length);

  Future<int> waiting() async => (await db.select(db.unsentPlays).get()).length;

  test('told with their day when the network is back, oldest first', () async {
    final c = open();
    final later = evening.add(const Duration(minutes: 4));
    await play(c, 'a', evening);
    await play(c, 'a', later);
    await play(c, 'b', later);
    expect(await waiting(), 3);
    server.away = false;
    network.back.add(null);
    await c.read(unsentPlaysProvider).send();
    expect(server.counted, [('a', evening), ('a', later), ('b', later)]);
    expect(await waiting(), 0);
    expect(network.back.hasListener, isFalse);
  });

  test('at the next launch too, and only to their own server', () async {
    await play(open(), 'a', evening);
    server.away = false;
    await open(id: 'other').read(unsentPlaysProvider).send();
    expect(server.counted, isEmpty);
    await open().read(unsentPlaysProvider).send();
    expect(server.counted, [('a', evening)]);
  });

  test('what the server heard, or was barely played, is not kept', () async {
    final c = open();
    await play(c, 'a', evening, played: const Duration(seconds: 50));
    await play(c, 'a', evening, length: null);
    server.away = false;
    await play(c, 'a', evening);
    expect(await waiting(), 0);
  });

  test(
    'with no time to wait for the answer it is kept, and told once',
    () async {
      server
        ..answer = Completer()
        ..away = false
        ..last['a'] = evening;
      final c = open();
      await c
          .read(unsentPlaysProvider)
          .stopped(
            's',
            'a',
            startedAt: evening,
            played: const Duration(minutes: 3),
            length: const Duration(minutes: 4),
            answerWithin: const Duration(milliseconds: 10),
          );
      expect(await waiting(), 1);
      await c.read(unsentPlaysProvider).send();
      expect(server.counted, isEmpty);
      expect(await waiting(), 0);
    },
  );

  test('one the server counted already is not told again', () async {
    final c = open();
    await play(c, 'a', evening);
    server
      ..away = false
      // Its clock is a little behind.
      ..last['a'] = evening.subtract(const Duration(seconds: 8));
    await c.read(unsentPlaysProvider).send();
    expect(server.counted, isEmpty);
    expect(await waiting(), 0);
  });

  for (final dates in [true, false]) {
    test('an answer that got lost counts once, with dates: $dates', () async {
      final c = open();
      server.datesLatePlays = dates;
      await play(c, 'a', evening);
      server
        ..away = false
        ..losesAnswer = true;
      await c.read(unsentPlaysProvider).send();
      await c.read(unsentPlaysProvider).send();
      expect(server.counted, hasLength(1));
      expect(await waiting(), 0);
    });
  }

  test('a song the server no longer has is forgotten', () async {
    final c = open();
    await play(c, 'a', evening);
    await play(c, 'b', evening);
    server
      ..away = false
      ..gone.add('a');
    await c.read(unsentPlaysProvider).send();
    expect(server.counted, [('b', evening)]);
    expect(await waiting(), 0);
  });

  test('bounded, and gone with the server', () async {
    final c = open();
    for (var i = 0; i < UnsentPlaysSender.most + 5; i++) {
      await play(c, 't$i', evening);
    }
    await play(c, 'x', evening, on: 'other');
    expect(await waiting(), UnsentPlaysSender.most + 1);
    final rows = await db.select(db.unsentPlays).get();
    expect(rows.any((r) => r.trackId == 't0'), isFalse);
    await c.read(serverPurgeHooksProvider).run('s');
    expect(await waiting(), 1);
  });

  test('a library that counts here keeps nothing', () async {
    // No service of a server, and no server of that kind.
    final c = open(service: NullMusicService());
    await play(c, 'a', evening);
    expect(await waiting(), 0);
  });

  test('Jellyfin: a start that failed, then a play with its day', () async {
    var up = false;
    final client = _Http((request) {
      if (!up) throw const SocketException('away');
      return http.Response('{}', 200);
    });
    final jellyfin = JellyfinMusicService(
      JellyfinClient(
        credentials: const JellyfinCredentials(
          client: 'Flumael',
          device: 'test',
          deviceId: 'test-device',
          version: '0.0.0-test',
        ),
        baseUrl: 'http://jellyfin.test:8096',
        httpClient: client,
      )..setSession(token: 'token', userId: 'user-1'),
    );
    await jellyfin.reportPlaybackStart('7');
    expect(await jellyfin.heardOf('7'), isFalse);
    up = true;
    await jellyfin.reportPlaybackStart('7');
    expect(await jellyfin.heardOf('7'), isTrue);
    await jellyfin.countPlay('7', evening);
    final uri = client.asked.last.url;
    expect(uri.path, '/UserPlayedItems/7');
    expect(client.asked.last.method, 'POST');
    expect(DateTime.parse(uri.queryParameters['datePlayed']!), evening.toUtc());
  });

  test('Plex: asked anew each time, and counted without a day', () async {
    var up = true;
    var viewed = 1000;
    final client = _Http((request) {
      if (!up) throw const SocketException('away');
      return http.Response(
        request.url.path.startsWith('/library/metadata')
            ? jsonEncode({
                'MediaContainer': {
                  'size': 1,
                  'Metadata': [
                    {
                      'ratingKey': '7',
                      'type': 'track',
                      'title': 'Seven',
                      'lastViewedAt': viewed,
                    },
                  ],
                },
              })
            : '{}',
        200,
      );
    });
    final plex = PlexMusicService(
      PlexClient(
          credentials: const PlexCredentials(
            clientIdentifier: 'test-client',
            product: 'Flumael',
            version: '0.0.0-test',
            device: 'test',
            deviceName: 'test',
            platform: 'test',
          ),
          httpClient: client,
        )
        ..setToken('token')
        ..connect('http://plex.test:32400'),
    );
    const length = Duration(minutes: 4);
    await plex.reportPlaybackStart('7', duration: length);
    up = false;
    await plex.reportPlaybackStopped('7', position: length, duration: length);
    expect(await plex.heardOf('7'), isFalse, reason: 'the stop was lost');
    up = true;
    await plex.getItem('7');
    viewed = 2000;
    expect(
      (await plex.itemNow('7'))?.lastPlayedAt,
      DateTime.fromMillisecondsSinceEpoch(2000 * 1000, isUtc: true),
      reason: 'what getItem keeps would be old',
    );
    await plex.countPlay('7', evening);
    expect(client.asked.last.url.path, '/:/scrobble');
    expect(client.asked.last.url.queryParameters['key'], '7');
    expect(plex.datesLatePlays, isFalse);
  });

  test('a track the server fails on does not keep the others', () async {
    final c = open();
    await play(c, 'bad', evening);
    await play(c, 'b', evening);
    server
      ..away = false
      ..fails.add('bad');
    await c.read(unsentPlaysProvider).send();
    expect(server.counted, [('b', evening)]);
    expect(await waiting(), 1, reason: 'asked for again later');
    server.fails.clear();
    await c.read(unsentPlaysProvider).send();
    expect(server.counted, [('b', evening), ('bad', evening)]);
  });

  test('a server that fails on every track is left alone', () async {
    final c = open();
    for (final id in ['1', '2', '3', '4', '5', 'b']) {
      await play(c, id, evening);
    }
    server
      ..away = false
      ..fails.addAll(['1', '2', '3', '4', '5']);
    await c.read(unsentPlaysProvider).send();
    expect(server.failed, 3);
    // Those are last the next time.
    await c.read(unsentPlaysProvider).send();
    expect(server.counted, [('b', evening)]);
    expect(await waiting(), 5);
  });

  test('nor one that never gets an answer, from the second time', () async {
    final c = open();
    await play(c, 'bad', evening);
    await play(c, 'b', evening);
    server
      ..away = false
      ..silent.add('bad');
    await c.read(unsentPlaysProvider).send();
    expect(server.counted, isEmpty, reason: 'it may be the network');
    await c.read(unsentPlaysProvider).send();
    expect(server.counted, [('b', evening)]);
  });

  test('a server chosen while another is told has its turn', () async {
    final other = _Server()..away = false;
    final id = NotifierProvider<_Value<String>, String>(() => _Value('s'));
    final service = NotifierProvider<_Value<MusicService>, MusicService>(
      () => _Value(server),
    );
    final c = ProviderContainer(
      overrides: [
        localMusicDatabaseProvider.overrideWithValue(db),
        ownServerIdProvider.overrideWith((ref) => ref.watch(id)),
        ownMusicServiceProvider.overrideWith((ref) => ref.watch(service)),
        deviceNetworkProvider.overrideWithValue(network),
      ],
    );
    addTearDown(c.dispose);
    await play(c, 'a', evening);
    await db.customStatement(
      'INSERT INTO unsent_plays (server_id, track_id, started_at, played_ms) '
      "VALUES ('other', 'o', 1766000000, 200000)",
    );
    final held = server.held = Completer<void>();
    server.away = false;
    final first = c.read(unsentPlaysProvider).send();
    await pumpEventQueue();
    c.read(id.notifier).put('other');
    c.read(service.notifier).put(other);
    await pumpEventQueue();
    held.complete();
    await first;
    expect(server.counted, isEmpty);
    expect([for (final (track, _) in other.counted) track], ['o']);
  });
}
