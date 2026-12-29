import 'package:dart_jellyfin/dart_jellyfin.dart';
import 'package:dart_plex/dart_plex.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/music_service_controller/plex_link.dart';
import 'package:flumael/infrastructure/music_service_controller/utils/device_info_util.dart';
import 'package:flumael/infrastructure/servers/jellyfin/jellyfin_music_service.dart';
import 'package:flumael/infrastructure/servers/local/local_music_service.dart';
import 'package:flumael/infrastructure/servers/plex/plex_music_service.dart';
import 'package:flumael/infrastructure/servers/samba/samba_music_service.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flumael/infrastructure/servers/shared/connection/server_addresses.dart';
import 'package:flumael/infrastructure/servers/shared/connection/server_transport.dart';
import 'package:flumael/infrastructure/servers/shared/connection/session_renewal.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// Whether a server of [type] is reached over HTTP with an account: Plex and
/// Jellyfin. The others are files the app indexes itself.
bool isRemoteServerType(String type) => type == 'plex' || type == 'jellyfin';

final musicServiceFactoryProvider = Provider<MusicServiceFactory>(
  MusicServiceFactory.new,
);

/// Builds the [MusicService] of a configured server. Nothing here asks the
/// server for anything, and no indexing starts: when it does differs between
/// a launch, a connection and a new server, so it is the caller's.
class MusicServiceFactory {
  MusicServiceFactory(this._ref, {http.Client Function()? httpClient})
    : _httpClient = httpClient;

  final Ref _ref;

  /// The transport of the Plex and Jellyfin clients; null for their own.
  final http.Client Function()? _httpClient;

  /// The service of [server], or null for a type this version does not know.
  ///
  /// [indexingOptions] are those of a library being added; the stored ones
  /// are used without them.
  Future<MusicService?> create(
    MusicServer server, {
    required String deviceId,
    IndexingOptions? indexingOptions,
  }) async {
    if (isRemoteServerType(server.type)) {
      return (await createRemote(server, deviceId: deviceId)).service;
    }
    if (server.type != 'samba' && server.type != 'local') return null;

    final db = _ref.read(localMusicDatabaseProvider);
    final indexingNotifier = _ref.read(localIndexingProvider.notifier);
    final IndexingOptions options =
        indexingOptions ?? _ref.read(indexingOptionsProvider(server.id));
    if (server.type == 'local') {
      return LocalMusicService.create(
        db: db,
        serverId: server.id,
        serverName: server.name,
        rootPath: server.url,
        indexingNotifier: indexingNotifier,
        indexingOptions: options,
      );
    }
    final (host, path) = SambaPath.parseUrl(server.url);
    return SambaMusicService(
      db: db,
      serverId: server.id,
      serverName: server.name,
      host: host,
      share: path.share ?? '',
      rootPath: path.folders.join('/'),
      username: server.username ?? '',
      password: server.password ?? '',
      indexingNotifier: indexingNotifier,
      indexingOptions: options,
    );
  }

  /// The service of a Plex or Jellyfin [server], with the session stored for
  /// it and the means to check it.
  Future<RemoteService> createRemote(
    MusicServer server, {
    required String deviceId,
  }) async {
    final addresses = switch (server.identity) {
      final identity? when server.otherUrls.isNotEmpty => ServerAddresses(
        server.addresses,
        type: server.type,
        identity: identity,
        client: _newClient,
      ),
      _ => null,
    };
    final RemoteService remote;
    if (server.type == 'plex') {
      final client = await _plexClient(
        deviceId,
        // Its own is quicker on long lists: it unpacks them off the UI thread.
        transport: addresses == null
            ? null
            : ServerTransport(inner: _newClient(), addresses: addresses),
      );
      client.connect(server.url, accessToken: server.token);
      remote = _PlexRemote(client, addresses);
    } else {
      final transport = ServerTransport(
        inner: _newClient(),
        addresses: addresses,
      );
      final client = await _jellyfinClient(deviceId, transport);
      client.connect(server.url);
      if ((server.token, server.userId) case (final token?, final userId?)) {
        client.setSession(token: token, userId: userId);
      }
      remote = _JellyfinRemote(client, transport);
    }
    remote.service.setLibraryId(server.libraryId);
    return remote;
  }

  http.Client _newClient() =>
      _httpClient?.call() ?? ServerTransport.defaultClient();

  /// Who answers at [address], asked without a sign-in
  /// ([ServerAddresses.identify]).
  Future<String?> identify(String address, {required String type}) async {
    final client = _newClient();
    try {
      return await ServerAddresses.identify(client, address, type: type);
    } finally {
      client.close();
    }
  }

  /// Links a Plex account by a code. Under [deviceId], as the server is used
  /// afterwards: a token belongs to the device it was given to.
  Future<PlexLink> createPlexLink({required String deviceId}) async =>
      PlexLink(await _plexClient(deviceId));

  /// A fresh [JellyfinClient] for [deviceId] with the app's identity.
  Future<JellyfinClient> _jellyfinClient(
    String deviceId,
    ServerTransport transport,
  ) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final device = await getSanitizedDeviceName();
    return JellyfinClient(
      httpClient: transport,
      credentials: JellyfinCredentials(
        client: 'Flumael',
        device: device,
        deviceId: deviceId,
        version: packageInfo.version,
      ),
    );
  }

  /// A fresh [PlexClient] for [deviceId] with the app's identity.
  ///
  /// Seeds `clientProfileExtra` with the music transcode target the
  /// streaming code relies on — without it Plex picks the global codec
  /// (AAC) on `/decision` and ignores our explicit `audioCodec` query
  /// parameter.
  Future<PlexClient> _plexClient(
    String deviceId, {
    ServerTransport? transport,
  }) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final device = await getSanitizedDeviceName();
    return PlexClient(
      httpClient: transport ?? _httpClient?.call(),
      credentials: PlexCredentials(
        clientIdentifier: deviceId,
        product: 'Flumael',
        version: packageInfo.version,
        device: device,
        deviceName: device,
        platform: 'Windows',
        clientProfileExtra:
            'add-transcode-target(type=musicProfile&context=streaming'
            '&protocol=hls&container=mpegts&audioCodec=aac,mp3)',
      ),
    );
  }
}

/// A Plex or Jellyfin service, with what signing in needs of its client.
abstract interface class RemoteService {
  MusicService get service;

  /// Whether the client holds a session, valid or not.
  bool get hasSession;
  String? get token;
  String? get userId;

  /// Asks the server for something only a signed-in user gets. Throws when
  /// the session is refused ([isAuthError]) and when nobody answers.
  Future<void> check();

  /// Where the server is, when it has several addresses.
  ServerAddresses? get addresses;

  /// What signs in again when the server refuses the session.
  set renewal(SessionRenewal renewal);

  /// Goes on at [address], with the same session.
  void moveTo(String address);

  /// Closes the client of a service that will not be used.
  void close();

  /// Whether [error] is a server refusing the session or the password.
  static bool isAuthError(Object error) => switch (error) {
    PlexException(:final isAuthError) => isAuthError,
    JellyfinException(:final isAuthError) => isAuthError,
    _ => false,
  };
}

class _PlexRemote implements RemoteService {
  _PlexRemote(this._client, this.addresses)
    : service = PlexMusicService(_client, addresses: addresses);

  final PlexClient _client;

  @override
  final ServerAddresses? addresses;

  @override
  set renewal(SessionRenewal renewal) => _client.tokenRenewer = renewal.renew;

  @override
  void moveTo(String address) => _client.connect(address);

  @override
  final MusicService service;

  @override
  bool get hasSession => _client.token != null;

  @override
  String? get token => _client.token;

  @override
  String? get userId => null;

  @override
  Future<void> check() => _client.library.sections();

  @override
  void close() => _client.close();
}

class _JellyfinRemote implements RemoteService {
  _JellyfinRemote(this._client, this._transport)
    : service = JellyfinMusicService(_client, addresses: _transport.addresses);

  final JellyfinClient _client;
  final ServerTransport _transport;

  @override
  ServerAddresses? get addresses => _transport.addresses;

  @override
  set renewal(SessionRenewal renewal) => _transport.renewal = renewal;

  @override
  void moveTo(String address) => _client.connect(address);

  @override
  final MusicService service;

  @override
  bool get hasSession => _client.token != null && _client.userId != null;

  @override
  String? get token => _client.token;

  @override
  String? get userId => _client.userId;

  @override
  Future<void> check() => _client.user.currentUser();

  @override
  void close() {
    _client.close();
    _transport.close();
  }
}
