// A Plex or Jellyfin session that ends while the app is in use, and a server
// with more than one address: against servers answered in process.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/music_service_controller/address_refused.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_factory.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_address_provider.dart';
import 'package:flumael/infrastructure/servers/shared/connection/server_addresses.dart';
import 'package:flumael/infrastructure/servers/shared/connection/server_transport.dart';
import 'package:flumael/infrastructure/servers/shared/connection/session_renewal.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/memory_database.dart';
import 'helpers/memory_path_provider.dart';

const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

const _home = 'http://10.0.0.7:8096';
const _away = 'https://music.example.com';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

String? _tokenOf(http.BaseRequest r) =>
    r.headers['X-Plex-Token'] ??
    RegExp('Token="([^"]*)"').firstMatch('${r.headers['Authorization']}')?[1];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final keychain = <String, String>{};

  /// Runs once a secret is out of the keychain, before whoever asked knows.
  Future<void> Function()? onForgotten;
  late ProviderContainer container;
  late List<http.Request> requests;
  late FutureOr<http.Response> Function(http.Request request) answer;

  setUp(() {
    installMemoryPathProvider(prefix: 'flumael_session_test_');
    PackageInfo.setMockInitialValues(
      appName: 'Flumael',
      packageName: 'flumael',
      version: '0.0.0',
      buildNumber: '0',
      buildSignature: '',
    );
    keychain.clear();
    onForgotten = null;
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
              await onForgotten?.call();
          }
          return null;
        });
    requests = [];
  });

  tearDown(() async {
    await pumpEventQueue();
    container.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  /// [other] is a second server, 't', not in use. [client] takes the place of
  /// the server answered in process.
  Future<MusicServiceController> boot(
    Map<String, Object?> server, {
    Map<String, Object?>? other,
    http.Client Function()? client,
  }) async {
    SharedPreferences.setMockInitialValues({
      'music_service_config': jsonEncode({
        'deviceId': 'device-1',
        'servers': [
          {'id': 's', 'name': 'Casa', 'username': 'ann', ...server},
          if (other != null)
            {'id': 't', 'name': 'Altra', 'username': 'ann', ...other},
        ],
        'currentServerId': 's',
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        musicServiceFactoryProvider.overrideWith(
          (ref) => MusicServiceFactory(
            ref,
            httpClient:
                client ??
                () => MockClient((request) async {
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

  Map<String, Object?> jellyfin({
    String? password = 'secret',
    String url = _home,
    List<String> others = const [],
    String? identity,
  }) => {
    'type': 'jellyfin',
    'url': url,
    'password': ?password,
    'token': 'old',
    'userId': 'ann-id',
    if (others.isNotEmpty) 'otherUrls': others,
    'identity': ?identity,
  };

  /// A Jellyfin that takes [good] only, and gives it to who signs in.
  http.Response server(http.Request r, {String good = 'new', int login = 200}) {
    switch (r.url.path) {
      case '/System/Info/Public':
        return _json(const {'Id': 'casa'});
      case '/Users/AuthenticateByName':
        return _json({
          'AccessToken': good,
          'User': {'Id': 'ann-id', 'Name': 'ann'},
        }, login);
    }
    if (_tokenOf(r) != good) return _json(const <String, Object?>{}, 401);
    if (r.url.path == '/Users/Me') return _json(const {'Id': 'ann-id'});
    return _json(const {'Items': <Object>[], 'TotalRecordCount': 0});
  }

  Iterable<http.Request> logins() =>
      requests.where((r) => r.url.path == '/Users/AuthenticateByName');

  group('a session that ends', () {
    test('on Jellyfin is opened again, once for everyone who asked', () async {
      answer = server;
      final controller = await boot(jellyfin());
      final service = controller.service!;
      final lists = await Future.wait([
        service.getPlaylists(),
        service.getGenres(),
        service.getPlaylists(startIndex: 50),
      ]);
      expect(lists, everyElement(isEmpty));
      expect(logins(), hasLength(1));
      expect(controller.service, same(service), reason: 'nothing reloads');
      final now = container.read(musicServiceControllerProvider).value!;
      expect(now.currentServer!.token, 'new');
      expect(keychain.values, contains('new'));
      expect(keychain.values, isNot(contains('old')));
    });

    test('is not opened again and again', () async {
      // Whatever it gives, it takes nothing.
      answer = (r) =>
          server(r, good: r.url.path.contains('Authenticate') ? 'x' : 'none');
      final controller = await boot(jellyfin());
      for (var i = 0; i < 4; i++) {
        await expectLater(
          controller.service!.getPlaylists(startIndex: i),
          throwsA(predicate(isSignInRefused)),
        );
      }
      expect(logins(), hasLength(1));
    });

    test('nor with a password that is wrong by now', () async {
      answer = (r) => server(r, login: 401);
      final controller = await boot(jellyfin());
      for (var i = 0; i < 3; i++) {
        await expectLater(
          controller.service!.getPlaylists(startIndex: i),
          throwsA(isA<JellyfinException>()),
        );
      }
      expect(logins(), hasLength(1));
      expect(
        container.read(musicServiceControllerProvider).value!.currentServer,
        isNotNull,
        reason: 'the server stays as it was',
      );
    });

    test('nor without a password', () async {
      answer = server;
      final controller = await boot(jellyfin(password: null));
      await expectLater(
        controller.service!.getPlaylists(),
        throwsA(predicate(isSignInRefused)),
      );
      expect(logins(), isEmpty);
    });

    test('one who leaves does not take it from the others', () async {
      final signIn = Completer<void>();
      answer = (r) async {
        if (r.url.path == '/Users/AuthenticateByName') await signIn.future;
        return server(r);
      };
      final controller = await boot(jellyfin());
      final service = controller.service!;
      final page = RequestScope();
      final left = page.run(service.getPlaylists);
      final stays = service.getGenres();
      final ended = expectLater(left, throwsA(predicate(isRequestCancelled)));
      while (logins().isEmpty) {
        await pumpEventQueue();
      }
      page.cancel();
      await ended;
      signIn.complete();
      expect(await stays, isEmpty);
      expect(logins(), hasLength(1));
    });

    test('one that is good after all is kept', () async {
      // The server says 401 to one thing only.
      answer = (r) => r.url.path == '/Users/Me' || _tokenOf(r) == null
          ? _json(const {'Id': 'ann-id'})
          : _json(const <String, Object?>{}, 401);
      final controller = await boot(jellyfin());
      await expectLater(
        controller.service!.getPlaylists(),
        throwsA(isA<JellyfinException>()),
      );
      expect(logins(), isEmpty);
    });

    test('on Plex goes through plex.tv with the password', () async {
      answer = (r) {
        if (r.url.host.endsWith('plex.tv')) {
          return _json(const {
            'user': {
              'id': 1,
              'authToken': 'new',
              'authentication_token': 'new',
            },
            'id': 1,
            'authToken': 'new',
          });
        }
        final token = _tokenOf(r) ?? r.url.queryParameters['X-Plex-Token'];
        if (token != 'new') return _json(const <String, Object?>{}, 401);
        return _json(const {
          'MediaContainer': {
            'size': 1,
            'Directory': [
              {'key': '3', 'type': 'artist', 'title': 'Music'},
            ],
          },
        });
      };
      final controller = await boot({
        'type': 'plex',
        'url': 'http://10.0.0.7:32400',
        'password': 'secret',
        'token': 'old',
      });
      expect(await controller.service!.fetchLibraries(), hasLength(1));
      expect(
        requests.where((r) => r.url.host.endsWith('plex.tv')),
        hasLength(1),
      );
      expect(keychain.values, contains('new'));
    });

    test('Plex linked by a code is told to sign in', () async {
      answer = (_) => _json(const <String, Object?>{}, 401);
      final controller = await boot({
        'type': 'plex',
        'url': 'http://10.0.0.7:32400',
        'token': 'old',
      });
      await expectLater(
        controller.service!.fetchLibraries(),
        throwsA(isA<PlexException>()),
      );
      expect(requests.where((r) => r.url.host.endsWith('plex.tv')), isEmpty);
    });

    test('a stream refused opens with the new one', () async {
      answer = server;
      final controller = await boot(jellyfin());
      final Object service = controller.service!;
      final url = await controller.service!.getStreamUrl('song');
      expect(url, contains('=old'));
      final again = await (service as StreamingServer).openable(
        url,
        again: true,
      );
      expect(again, url.replaceFirst('=old', '=new'));
    });
  });

  group('a server left', () {
    Future<void> use(MusicServiceController controller, String id) =>
        controller.connectToServer(
          container
              .read(musicServiceControllerProvider)
              .value!
              .servers
              .firstWhere((s) => s.id == id),
        );
    final other = {
      ...jellyfin(url: 'http://10.0.0.9:8096', password: 'theirs'),
      'token': 'other',
    };
    http.Response both(http.Request r) =>
        server(r, good: r.url.host == '10.0.0.9' ? 'other' : 'new');

    test('with songs still queued signs in again too', () async {
      answer = both;
      final controller = await boot(jellyfin(), other: other);
      final left = controller.service!;
      await use(controller, 't');
      expect(await left.getPlaylists(), isEmpty);
      expect(logins(), hasLength(1));
      final now = container.read(musicServiceControllerProvider).value!;
      expect(now.currentServer!.id, 't');
      expect(now.servers.firstWhere((s) => s.id == 's').token, 'new');
      expect(keychain.values, contains('new'));
    });

    test('by its own "Disconnect" does not', () async {
      answer = both;
      final controller = await boot(jellyfin(), other: other);
      final left = controller.service!;
      await controller.logout();
      await expectLater(left.getPlaylists(), throwsA(anything));
      expect(logins(), isEmpty);
    });

    test('for good leaves no sign-in behind', () async {
      final signIn = Completer<void>();
      answer = (r) async {
        if (r.url.path == '/Users/AuthenticateByName') await signIn.future;
        return both(r);
      };
      final controller = await boot(jellyfin(), other: other);
      final asked = expectLater(
        controller.service!.getPlaylists(),
        throwsA(anything),
      );
      while (logins().isEmpty) {
        await pumpEventQueue();
      }
      // The new session comes when the old one is already forgotten.
      onForgotten = () async {
        if (signIn.isCompleted) return;
        signIn.complete();
        await pumpEventQueue(times: 100);
      };
      await controller.removeServer('s');
      await asked;
      await pumpEventQueue(times: 100);
      expect(signIn.isCompleted, isTrue);
      expect(keychain.values, isNot(contains('new')));
      expect(keychain.values, isNot(contains('secret')));
      final stored = container
          .read(sharedPreferencesProvider)
          .getString('music_service_config')!;
      expect(
        [
          for (final s in (jsonDecode(stored) as Map)['servers'] as List)
            (s as Map)['id'],
        ],
        ['t'],
      );
    });

    test('for good is not signed in to on the way out', () async {
      answer = both;
      final controller = await boot(jellyfin(), other: other);
      final service = controller.service!;
      onForgotten = () async {
        onForgotten = null;
        await expectLater(service.getPlaylists(), throwsA(anything));
      };
      await controller.removeServer('s');
      expect(onForgotten, isNull);
      expect(logins(), isEmpty);
    });
  });

  group('a library of another server', () {
    const other = {
      'type': 'jellyfin',
      'url': 'http://10.0.0.9:8096',
      'token': 'other',
      'userId': 'ann-id',
      'libraryId': 'songs',
    };
    MusicServer second() => container
        .read(musicServiceControllerProvider)
        .value!
        .servers
        .firstWhere((s) => s.id == 't');

    test('is played in one step', () async {
      answer = (r) =>
          server(r, good: r.url.host == '10.0.0.9' ? 'other' : 'old');
      final controller = await boot(jellyfin(), other: other);
      await controller.useLibrary(second(), 'vinyl');
      final now = container.read(musicServiceControllerProvider).value!;
      expect(now.currentServer!.id, 't');
      expect(now.currentServer!.libraryId, 'vinyl');
      expect(second().libraryId, 'vinyl');
      // Nothing is asked of the library it had.
      expect(requests.where((r) => '${r.url}'.contains('songs')), isEmpty);
    });

    test('is not kept if the server does not answer', () async {
      answer = (r) => r.url.host == '10.0.0.9'
          ? throw const SocketException('gone')
          : server(r, good: 'old');
      final controller = await boot(jellyfin(), other: other);
      try {
        await controller.useLibrary(second(), 'vinyl');
      } catch (_) {
        // Told by the page.
      }
      final now = container.read(musicServiceControllerProvider).value!;
      expect(now.currentServer!.id, 's');
      expect(second().libraryId, 'songs');
    });
  });

  test('a sign-in that reached nobody is tried again later', () async {
    container = ProviderContainer();
    var now = DateTime(2026);
    var tries = 0;
    final renewal = SessionRenewal(
      () async {
        tries++;
        throw const SocketException('away');
      },
      isRefusal: (_) => false,
      now: () => now,
    );
    expect(await renewal.renew('old'), isNull);
    expect(await renewal.renew('old'), isNull);
    expect(tries, 1);
    now = now.add(const Duration(minutes: 2));
    await renewal.renew('old');
    expect(tries, 2);
  });

  group('more than one address', () {
    late Set<String> up;
    late Map<String, String> ids;

    setUp(() {
      up = {_home, _away};
      ids = {};
      answer = (r) {
        final base = '${r.url.scheme}://${r.url.authority}';
        if (!up.contains(base)) throw const SocketException('unreachable');
        if (r.url.path == '/System/Info/Public') {
          return _json({'Id': ids[base] ?? 'casa'});
        }
        return server(r, good: 'old');
      };
    });

    Map<String, Object?> both() => jellyfin(others: [_away], identity: 'casa');
    Iterable<http.Request> at(String base) =>
        requests.where((r) => '${r.url}'.startsWith(base));
    Iterable<http.Request> withToken(String base) =>
        at(base).where((r) => _tokenOf(r) != null);

    test('the one that answers is used, in one go', () async {
      up = {_away};
      final controller = await boot(both());
      expect(await controller.service!.getPlaylists(), isEmpty);
      expect(withToken(_home), isEmpty);
      expect(withToken(_away), isNotEmpty);
      expect(container.read(serverAddressProvider), _away);
      expect(
        await controller.service!.getStreamUrl('song'),
        startsWith('$_away/'),
      );
      expect(
        container.read(musicServiceControllerProvider).value!.currentServer!.id,
        's',
      );
    });

    test('another machine at the same address gets no token', () async {
      ids[_home] = 'somebody-else';
      final controller = await boot(both());
      await controller.service!.getPlaylists();
      expect(at(_home), hasLength(1));
      expect(withToken(_home), isEmpty);

      // Nor when it is the only one that answers.
      up = {_home};
      await controller.checkAddress();
      requests.clear();
      await expectLater(
        controller.service!.getPlaylists(),
        throwsA(predicate(isNetworkFailure)),
      );
      expect(withToken(_home), isEmpty);
    });

    test('is looked for again when the network changes', () async {
      final controller = await boot(both());
      up = {_home};
      final service = controller.service!;
      await service.getPlaylists();
      final queued = await service.getStreamUrl('song');
      expect(queued, startsWith(_home));

      up = {_away};
      await controller.checkAddress();
      expect(container.read(serverAddressProvider), _away);
      expect(controller.service, same(service));
      requests.clear();
      await service.getPlaylists(startIndex: 50);
      expect(at(_home), isEmpty);
      // What was queued at home opens from here.
      final Object streams = service;
      expect(
        await (streams as StreamingServer).openable(queued),
        queued.replaceFirst(_home, _away),
      );
    });

    test('one that stops answering gives way to the other', () async {
      final controller = await boot(both());
      up = {_home};
      await controller.service!.getPlaylists();

      // The same network, where nobody says that anything changed.
      up = {_away};
      requests.clear();
      expect(await controller.service!.getPlaylists(startIndex: 50), isEmpty);
      expect(container.read(serverAddressProvider), _away);
      requests.clear();
      await controller.service!.getPlaylists(startIndex: 100);
      expect(at(_home), isEmpty);
    });

    test('what changes something is not sent twice', () async {
      final controller = await boot(both());
      up = {_home};
      await controller.service!.getPlaylists();
      up = {_away};
      requests.clear();
      await expectLater(
        controller.service!.createPlaylist('Mine'),
        throwsA(predicate(isNetworkFailure)),
      );
      expect(requests.where((r) => r.method == 'POST'), hasLength(1));
      // What is asked next finds the other.
      expect(await controller.service!.getPlaylists(), isEmpty);
    });

    test('one that was left is asked who it is as well', () async {
      const there = 'http://10.0.0.9:8096';
      up.add(there);
      final controller = await boot(both(), other: jellyfin(url: there));
      container.listen(serverAddressCheckProvider, (_, _) {});
      up.remove(_away);
      final left = controller.service!;
      await left.getPlaylists();
      expect(withToken(_home), isNotEmpty);
      await controller.connectToServer(
        container.read(musicServiceControllerProvider).value!.servers.last,
      );
      expect(controller.service, isNot(same(left)));

      // Another network, with somebody else at the same address.
      ids[_home] = 'somebody-else';
      up.add(_away);
      TestWidgetsFlutterBinding.instance
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      requests.clear();
      await left.getPlaylists(startIndex: 50);
      expect(withToken(_home), isEmpty);
      expect(withToken(_away), isNotEmpty);
    });

    test('away from all of them, it is found when one is back', () async {
      up = {};
      final controller = await boot(both());
      await expectLater(
        controller.service!.getPlaylists(),
        throwsA(predicate(isNetworkFailure)),
      );
      up = {_home};
      expect(await controller.service!.getPlaylists(), isEmpty);
    });

    test('one is added once it says it is the same server', () async {
      final controller = await boot(jellyfin());
      await controller.addAddress('s', '$_away/');
      final now = container
          .read(musicServiceControllerProvider)
          .value!
          .currentServer!;
      expect(now.addresses, [_home, _away]);
      expect(now.identity, 'casa');
      final stored =
          jsonDecode(
                container
                    .read(sharedPreferencesProvider)
                    .getString('music_service_config')!,
              )
              as Map;
      expect(
        (stored['servers'] as List).single,
        containsPair('otherUrls', [_away]),
      );
      // Twice is once.
      await controller.addAddress('s', _away);
      expect(
        container
            .read(musicServiceControllerProvider)
            .value!
            .currentServer!
            .addresses,
        hasLength(2),
      );

      await controller.removeAddress('s', _home);
      await controller.removeAddress('s', _away);
      expect(
        container
            .read(musicServiceControllerProvider)
            .value!
            .currentServer!
            .addresses,
        [_away],
        reason: 'the last one stays',
      );
    });

    for (final (what, problem, prepare) in [
      (
        'another server',
        AddressProblem.otherServer,
        (Set<String> up, Map<String, String> ids) => ids[_away] = 'other',
      ),
      (
        'nobody',
        AddressProblem.noAnswer,
        (Set<String> up, Map<String, String> ids) => up.remove(_away),
      ),
      (
        'a server that cannot be compared',
        AddressProblem.notCompared,
        (Set<String> up, Map<String, String> ids) => up.remove(_home),
      ),
    ]) {
      test('$what is not added, and is sent no sign-in', () async {
        prepare(up, ids);
        final controller = await boot(jellyfin());
        await expectLater(
          controller.addAddress('s', _away),
          throwsA(
            isA<AddressRefused>().having((e) => e.problem, 'problem', problem),
          ),
        );
        expect(withToken(_away), isEmpty);
        expect(
          container
              .read(musicServiceControllerProvider)
              .value!
              .currentServer!
              .addresses,
          [_home],
        );
      });
    }

    test('a server saved before has one', () async {
      await boot(jellyfin());
      final s = container
          .read(musicServiceControllerProvider)
          .value!
          .currentServer!;
      expect(s.addresses, [_home]);
      expect(s.identity, isNull);
    });
  });

  group('a redirect', () {
    late HttpOverrides? overrides;
    late List<(String, String?)> asked;

    setUp(() {
      container = ProviderContainer();
      asked = [];
      // Real sockets, between programs of this test.
      overrides = HttpOverrides.current;
      HttpOverrides.global = null;
    });
    tearDown(() => HttpOverrides.global = overrides);

    /// A server at another name for this computer; [to] sends everything there.
    Future<String> open(String name, {String Function(Uri asked)? to}) async {
      final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => http.close(force: true));
      http.listen((r) async {
        asked.add((name, r.headers.value('authorization')));
        final response = r.response;
        if (to != null) {
          response.statusCode = 302;
          response.headers.set('location', to(r.uri));
        } else {
          response.headers.contentType = ContentType.json;
          response.write(
            r.uri.path == '/System/Info/Public'
                ? '{"Id":"casa"}'
                : '{"Items":[],"TotalRecordCount":0}',
          );
        }
        await response.close();
      });
      return 'http://$name:${http.port}';
    }

    test('to the server is not the server', () async {
      final real = await open('127.0.0.1');
      final other = await open('localhost', to: (asked) => '$real$asked');
      final client = ServerTransport.defaultClient();
      addTearDown(client.close);
      expect(
        await ServerAddresses.identify(client, real, type: 'jellyfin'),
        'casa',
      );
      expect(
        await ServerAddresses.identify(client, other, type: 'jellyfin'),
        isNull,
      );
    });

    test('takes no token along', () async {
      final far = await open('127.0.0.1');
      final near = await open('localhost', to: (asked) => '$far$asked');
      final controller = await boot(
        jellyfin(url: near),
        client: ServerTransport.defaultClient,
      );
      await controller.service!.getPlaylists();
      expect(asked.first.$2, contains('Token="old"'));
      final there = asked.where((a) => a.$1 == '127.0.0.1');
      expect(there, isNotEmpty);
      expect(there.map((a) => '${a.$2}'), everyElement(isNot(contains('old'))));
    });

    test('that goes round ends', () async {
      late final String first;
      final second = await open('127.0.0.1', to: (asked) => '$first$asked');
      first = await open('localhost', to: (asked) => '$second$asked');
      final controller = await boot(
        jellyfin(url: first, others: [second], identity: 'casa'),
        client: ServerTransport.defaultClient,
      );
      await expectLater(controller.service!.getPlaylists(), throwsA(anything));
      expect(asked.length, lessThan(20));
      expect(
        asked.map((a) => '${a.$2}'),
        everyElement(isNot(contains('old'))),
        reason: 'neither said it is the server',
      );
    });
  });

  test('an answer that is no server is nobody', () async {
    container = ProviderContainer();
    Future<String?> who(http.Response response, {String type = 'jellyfin'}) =>
        ServerAddresses.identify(
          MockClient((_) async => response),
          _home,
          type: type,
        );
    expect(await who(http.Response('<html>', 200)), isNull);
    expect(await who(_json(const {'Id': 7})), isNull);
    expect(await who(_json(const {'Id': 'a'}, 502)), isNull);
    expect(await who(http.Response('x' * 100000, 200)), isNull);
    expect(
      await who(
        _json(const {
          'MediaContainer': {'machineIdentifier': 'm'},
        }),
        type: 'plex',
      ),
      'm',
    );
  });
}
