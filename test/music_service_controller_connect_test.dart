// `MusicServiceController`: which server ends up in use, with whose session,
// and what is stored — against Plex and Jellyfin servers answered in process.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_factory.dart';
import 'package:flumael/infrastructure/music_service_controller/plex_link.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_status_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/sign_in_required.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/memory_database.dart';
import 'helpers/memory_path_provider.dart';

const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

/// A server entry as the preferences hold it; the secrets are plaintext of
/// an old version, which the first load moves to the keychain.
Map<String, Object?> _entry(
  String id,
  String type, {
  String? url,
  String? token,
  String? password = 'old-password',
}) => {
  'id': id,
  'name': 'Server $id',
  'url': url ?? 'http://$id.test:1234',
  'type': type,
  'username': 'old-user',
  'password': ?password,
  'token': ?token,
  if (type == 'jellyfin' && token != null) 'userId': 'user-of-$token',
};

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final keychain = <String, String>{};
  late ProviderContainer container;
  late List<http.Request> requests;
  late FutureOr<http.Response> Function(http.Request request) answer;

  setUp(() {
    installMemoryPathProvider(prefix: 'flumael_connect_test_');
    PackageInfo.setMockInitialValues(
      appName: 'Flumael',
      packageName: 'flumael',
      version: '0.0.0',
      buildNumber: '0',
      buildSignature: '',
    );
    keychain.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          final args = (call.arguments as Map<Object?, Object?>?) ?? const {};
          final key = args['key'] as String?;
          switch (call.method) {
            case 'read':
              return keychain[key];
            case 'write':
              keychain[key!] = args['value']! as String;
            case 'delete':
              keychain.remove(key);
          }
          return null;
        });
    requests = [];
    answer = (_) => _json(const <String, Object?>{});
  });

  tearDown(() async {
    await pumpEventQueue();
    container.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  Future<MusicServiceController> boot(
    List<Map<String, Object?>> servers, {
    String? current,
  }) async {
    SharedPreferences.setMockInitialValues({
      'music_service_config': jsonEncode({
        'deviceId': 'device-1',
        'servers': servers,
        'currentServerId': current,
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    final db = memoryDatabase();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(db),
        musicServiceFactoryProvider.overrideWith(
          (ref) => MusicServiceFactory(
            ref,
            httpClient: () => MockClient((request) async {
              requests.add(request);
              return answer(request);
            }),
          ),
        ),
      ],
    );
    await container.read(musicServiceControllerProvider.future);
    return container.read(musicServiceControllerProvider.notifier);
  }

  MusicServiceControllerState state() =>
      container.read(musicServiceControllerProvider).value!;
  MusicServer server(String id) =>
      state().servers.firstWhere((s) => s.id == id);
  List<Object?> storedServers() {
    final prefs = container.read(sharedPreferencesProvider);
    final blob = jsonDecode(prefs.getString('music_service_config')!) as Map;
    return blob['servers'] as List;
  }

  ServerConnectionStatus? status(String id) =>
      container.read(serverStatusProvider)[id];

  /// Jellyfin: every token is good, and a sign-in answers `token-of-<user>`.
  http.Response jellyfin(http.Request request) {
    if (request.url.path == '/Users/AuthenticateByName') {
      final user = (jsonDecode(request.body) as Map)['Username'];
      return _json({
        'AccessToken': 'token-of-$user',
        'User': {'Id': 'id-of-$user', 'Name': user},
      });
    }
    if (request.url.path == '/Users/Me') {
      return _json(const {'Id': 'someone', 'Name': 'someone'});
    }
    return _json(const <String, Object?>{'Items': <Object>[]});
  }

  group('the address stored', () {
    test('a share and a folder are kept as they are when edited', () async {
      final controller = await boot([
        _entry('nas', 'samba', url: 'nas/share/My Music'),
        _entry('disk', 'local', url: '/home/someone/My Music'),
      ]);
      await controller.updateServer(
        id: 'nas',
        name: 'Renamed',
        url: 'nas/share/My Music',
      );
      await controller.updateServer(
        id: 'disk',
        url: ' /home/someone/My Music ',
      );
      expect(server('nas').name, 'Renamed');
      expect(server('nas').url, 'nas/share/My Music');
      expect(server('disk').url, '/home/someone/My Music');
      expect(storedServers().map((s) => (s! as Map)['url']), [
        'nas/share/My Music',
        '/home/someone/My Music',
      ]);
    });

    test('Plex and Jellyfin addresses are made whole', () async {
      final controller = await boot([
        _entry('p', 'plex'),
        _entry('j', 'jellyfin'),
      ]);
      await controller.updateServer(id: 'p', url: 'media.lan');
      await controller.updateServer(id: 'j', url: 'media.lan/');
      expect(server('p').url, 'http://media.lan:32400');
      expect(server('j').url, 'http://media.lan:8096');
    });
  });

  group('another account', () {
    test('on the Jellyfin server in use signs in as the new user', () async {
      answer = jellyfin;
      final controller = await boot([
        _entry('j', 'jellyfin', token: 'old'),
      ], current: 'j');
      final before = container.read(ownMusicServiceProvider);

      await controller.updateServer(
        id: 'j',
        username: 'new-user',
        password: 'new-password',
      );

      expect(server('j').token, 'token-of-new-user');
      expect(server('j').userId, 'id-of-new-user');
      expect(keychain.values, contains('token-of-new-user'));
      expect(keychain.values, isNot(contains('old')));
      expect(
        requests.where((r) => r.url.path == '/Users/AuthenticateByName'),
        hasLength(1),
      );
      // The app reads through the new session, not the one it had.
      final now = container.read(ownMusicServiceProvider);
      expect(now, same(controller.service));
      expect(now, isNot(same(before)));
    });

    test('its old token is not kept when the sign-in fails', () async {
      answer = (_) => _json(const <String, Object?>{}, 401);
      final controller = await boot([
        _entry('j', 'jellyfin', token: 'old'),
        _entry('p', 'plex', token: 'old-plex'),
      ], current: 'j');
      await expectLater(
        controller.updateServer(id: 'j', password: 'wrong'),
        throwsA(isA<JellyfinException>()),
      );
      await controller.updateServer(id: 'p', username: 'new-user');
      expect(server('j').token, isNull);
      expect(server('j').userId, isNull);
      expect(server('p').token, isNull);
      expect(keychain.values, unorderedEquals(['wrong', 'old-password']));
    });

    test('a rename keeps the session', () async {
      answer = jellyfin;
      final controller = await boot([
        _entry('j', 'jellyfin', token: 'old'),
      ], current: 'j');
      await controller.updateServer(
        id: 'j',
        name: 'Renamed',
        username: 'old-user',
      );
      expect(server('j').token, 'old');
      expect(requests.single.url.path, '/Users/Me');
    });
  });

  group('linking Plex by a code', () {
    var approvedAfter = 1;
    var expires = '2099-01-01T00:00:00Z';

    http.Response plex(http.Request request) {
      final path = request.url.path;
      if (request.url.host.endsWith('plex.tv')) {
        final asked = requests
            .where((r) => r.method == 'GET' && r.url.path.contains('/pins/'))
            .length;
        if (path.contains('/pins')) {
          return _json({
            'id': 7,
            'code': 'K7RM',
            'clientIdentifier': 'device-1',
            'createdAt': '2020-01-01T00:00:00Z',
            'expiresAt': expires,
            if (request.method == 'GET' && asked > approvedAfter)
              'authToken': 'account-token',
          });
        }
        Map<String, Object?> resource(String name, {bool owned = true}) => {
          'name': name,
          'clientIdentifier': 'id-$name',
          'product': 'Plex Media Server',
          'provides': 'server',
          'owned': owned,
          'accessToken': 'token-of-$name',
          'connections': [
            {
              'protocol': 'http',
              'address': '192.168.1.9',
              'port': 32400,
              'uri': 'http://192.168.1.9:32400',
              'local': true,
              'relay': false,
            },
          ],
        };
        return _json([resource('Shared', owned: false), resource('Mine')]);
      }
      return _json(const {
        'MediaContainer': {'machineIdentifier': 'id-Mine'},
      });
    }

    setUp(() {
      approvedAfter = 1;
      expires = '2099-01-01T00:00:00Z';
      answer = plex;
    });

    test('adds the server with its own token and no password', () async {
      final controller = await boot([]);
      final link = await controller.linkPlex();
      addTearDown(link.close);
      expect(await link.code(), 'K7RM');
      final found = await link.servers();
      // One's own first.
      expect(found.map((s) => s.name), ['Mine', 'Shared']);
      final (:url, :token) = await link.reach(found.first);
      expect(url, 'http://192.168.1.9:32400');
      await controller.addSignedIn(
        name: found.first.name,
        url: url,
        type: 'plex',
        token: token,
      );
      final added = state().currentServer!;
      expect(added.name, 'Mine');
      expect(added.token, 'token-of-Mine');
      expect(added.password, isNull);
      expect(keychain.values, ['token-of-Mine']);
      expect(jsonEncode(storedServers()), isNot(contains('token-of-Mine')));
      expect(controller.service, isNotNull);
      // The token belongs to the device that asked for the code.
      expect(
        requests.first.headers.map((k, v) => MapEntry(k.toLowerCase(), v)),
        containsPair('x-plex-client-identifier', 'device-1'),
      );
    });

    test('a new code opens the server that refused its session', () async {
      final controller = await boot([
        _entry(
          'p',
          'plex',
          url: 'http://192.168.1.9:32400',
          token: 'old',
          password: null,
        ),
      ]);
      final link = await controller.linkPlex();
      addTearDown(link.close);
      await link.code();
      final same = await controller.sameServer('p', await link.servers());
      expect(same?.name, 'Mine');
      final (url: _, :token) = await link.reach(same!);
      await controller.signInAgain('p', token: token);
      expect(state().servers, hasLength(1));
      expect(state().currentServer?.token, 'token-of-Mine');
      expect(keychain.values, contains('token-of-Mine'));
    });

    test('another account has not the server, and gives it no token', () async {
      final controller = await boot([
        _entry('p', 'plex', token: 'old', password: null),
      ]);
      final found = <PlexLinkServer>[];
      expect(await controller.sameServer('p', found), isNull);
      expect(server('p').token, 'old');
    });

    test('a code nobody typed says so', () async {
      expires = '2020-01-01T00:15:00Z';
      final link = await (await boot([])).linkPlex();
      addTearDown(link.close);
      await link.code();
      await expectLater(link.servers(), throwsA(isA<PlexCodeExpired>()));
    });

    test('given up, it stops asking and adds nothing', () async {
      approvedAfter = 1000;
      final link = await (await boot([])).linkPlex();
      await link.code();
      final waiting = expectLater(
        link.servers(),
        throwsA(isA<PlexLinkClosed>()),
      );
      link.close();
      await waiting;
      final asked = requests.length;
      await Future<void>.delayed(const Duration(milliseconds: 2300));
      expect(requests, hasLength(asked));
      expect(state().servers, isEmpty);
    });

    test('a network gone for a moment is waited out', () async {
      var failed = false;
      answer = (request) {
        if (!failed && request.url.path.contains('/pins/')) {
          failed = true;
          throw http.ClientException('gone', request.url);
        }
        return plex(request);
      };
      final link = await (await boot([])).linkPlex();
      addTearDown(link.close);
      await link.code();
      expect(await link.servers(), hasLength(2));
      expect(failed, isTrue);
    });
  });

  group('connecting to Plex', () {
    Iterable<http.Request> toPlexTv() =>
        requests.where((r) => r.url.host.endsWith('plex.tv'));

    test('a server that is away fails, without signing in', () async {
      answer = (request) =>
          throw http.ClientException('Connection refused', request.url);
      final controller = await boot([_entry('p', 'plex', token: 'old')]);
      await expectLater(
        controller.connectToServer(server('p')),
        throwsA(
          isA<PlexException>().having(
            (e) => e.isNetworkFailure,
            'isNetworkFailure',
            isTrue,
          ),
        ),
      );
      expect(toPlexTv(), isEmpty);
      expect(state().currentServer, isNull);
      expect(status('p'), ServerConnectionStatus.failure);
      expect(server('p').token, 'old');
    });

    test('a refused token signs in again, then asks the server', () async {
      answer = (request) {
        if (request.url.host.endsWith('plex.tv')) {
          return _json(const {
            'id': 1,
            'uuid': 'u',
            'username': 'old-user',
            'email': 'a@b.test',
            'authToken': 'new',
          }, 201);
        }
        return request.headers['X-Plex-Token'] == 'new'
            ? _json(const {
                'MediaContainer': {'size': 0, 'Directory': <Object>[]},
              })
            : _json(const <String, Object?>{}, 401);
      };
      final controller = await boot([_entry('p', 'plex', token: 'old')]);
      await controller.connectToServer(server('p'));
      expect(toPlexTv(), isNotEmpty);
      expect(requests.last.url.host, 'p.test');
      expect(state().currentServer?.token, 'new');
      expect(status('p'), ServerConnectionStatus.success);
    });

    test('no password to sign in again with is said', () async {
      answer = (_) => _json(const <String, Object?>{}, 401);
      final controller = await boot([
        _entry('p', 'plex', token: 'old', password: null),
      ]);
      await expectLater(
        controller.connectToServer(server('p')),
        throwsA(isA<SignInRequired>()),
      );
    });
  });

  group('the last choice wins', () {
    late Completer<http.Response> slow;

    /// `a` answers when [slow] does, the others at once.
    Future<MusicServiceController> bootWithSlowA() {
      slow = Completer();
      answer = (request) =>
          request.url.host == 'a.test' ? slow.future : jellyfin(request);
      return boot([
        _entry('a', 'jellyfin', token: 'ta'),
        _entry('b', 'jellyfin', token: 'tb'),
      ]);
    }

    Future<void> untilAsked(String host) async {
      while (!requests.any((r) => r.url.host == host)) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }

    test('a slow server does not take over the one chosen after', () async {
      final controller = await bootWithSlowA();
      final first = controller.connectToServer(server('a'));
      await untilAsked('a.test');
      await controller.connectToServer(server('b'));
      final service = controller.service;
      slow.complete(_json(const {'Id': 'x', 'Name': 'x'}));
      await first;
      expect(state().currentServer?.id, 'b');
      expect(controller.service, same(service));
      expect(status('a'), ServerConnectionStatus.idle);
    });

    test('nor does its failure reach anyone', () async {
      final controller = await bootWithSlowA();
      final first = controller.connectToServer(server('a'));
      await untilAsked('a.test');
      await controller.connectToServer(server('b'));
      slow.complete(_json(const <String, Object?>{}, 500));
      await first;
      expect(state().currentServer?.id, 'b');
    });

    test('a disconnect stands, and so does a removal', () async {
      final controller = await bootWithSlowA();
      final first = controller.connectToServer(server('a'));
      await untilAsked('a.test');
      await controller.logout();
      slow.complete(_json(const {'Id': 'x', 'Name': 'x'}));
      await first;
      expect(state().currentServer, isNull);
      expect(controller.service, isNull);

      slow = Completer();
      requests.clear();
      final again = controller.connectToServer(server('a'));
      await untilAsked('a.test');
      await controller.removeServer('a');
      slow.complete(_json(const {'Id': 'x', 'Name': 'x'}));
      await again;
      expect(state().servers.map((s) => s.id), ['b']);
      expect(state().currentServer, isNull);
    });

    test('a change made while it waits is kept', () async {
      final controller = await bootWithSlowA();
      final first = controller.connectToServer(server('a'));
      await untilAsked('a.test');
      await controller.updateServer(id: 'b', name: 'Renamed');
      slow.complete(_json(const {'Id': 'x', 'Name': 'x'}));
      await first;
      expect(state().currentServer?.id, 'a');
      expect(server('b').name, 'Renamed');
      expect((storedServers().last! as Map)['name'], 'Renamed');
    });
  });

  test('"Connecting" stays on after a failure of a moment ago', () async {
    final controller = await boot([_entry('a', 'jellyfin', token: 't')]);
    answer = (_) => throw const SocketException('away');
    await expectLater(
      controller.connectToServer(server('a')),
      throwsA(anything),
    );
    await Future<void>.delayed(const Duration(seconds: 1));
    final slow = Completer<http.Response>();
    answer = (_) => slow.future;
    final again = controller.connectToServer(server('a'));
    await Future<void>.delayed(const Duration(milliseconds: 2300));
    expect(status('a'), ServerConnectionStatus.connecting);
    slow.complete(_json(const {'Id': 'ann'}));
    await again;
  });

  test('a sign-in given up adds nothing, whatever the server says', () async {
    final asked = Completer<void>();
    final hold = Completer<void>();
    answer = (request) async {
      if (!asked.isCompleted) asked.complete();
      await hold.future;
      return jellyfin(request);
    };
    final controller = await boot([]);
    final attempt = RequestScope();
    final login = controller
        .login(
          name: 'Casa',
          url: 'media.lan',
          username: 'alex',
          password: 'test',
          attempt: attempt,
        )
        .then((_) => true, onError: (_) => false);
    await asked.future;
    attempt.cancel();
    hold.complete();
    await login;
    expect(state().servers, isEmpty);
    expect(state().currentServer, isNull);

    answer = jellyfin;
    await controller.login(
      name: 'Casa',
      url: 'media.lan',
      username: 'alex',
      password: 'test',
      attempt: RequestScope(),
    );
    expect(state().currentServer?.token, 'token-of-alex');
  });
}
