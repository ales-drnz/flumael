import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/music_service_controller/address_refused.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_factory.dart';
import 'package:flumael/infrastructure/music_service_controller/plex_link.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_address_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/server_status_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_config_store.dart';
import 'package:flumael/infrastructure/music_service_controller/server_data_purge.dart';
import 'package:flumael/infrastructure/music_service_controller/sign_in_required.dart';
import 'package:flumael/infrastructure/music_service_controller/utils/url_normalizer.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/infrastructure/servers/shared/connection/server_addresses.dart';
import 'package:flumael/infrastructure/servers/shared/connection/session_renewal.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/infrastructure/storage/storage_usage.dart';
import 'package:flumael/shared/providers/cache_invalidation.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

part 'music_service_controller.g.dart';

/// The central controller for managing the music service state
/// (e.g. configured servers, connections, active service).
@Riverpod(keepAlive: true)
class MusicServiceController extends _$MusicServiceController {
  late SharedPreferences _prefs;
  late ServerConfigStore _config;
  MusicService? _activeService;
  final _uuid = const Uuid();

  /// Counts what chooses the server in use: a connection, a new server, a
  /// disconnect. A connection waits on the network and writes only if this
  /// has not moved since it began, so the last choice wins and not the
  /// slowest server.
  int _choice = 0;

  /// The server being connected to, by the last choice.
  String? _connectingId;

  Permissions get _permissions => ref.read(permissionsProvider.notifier);

  /// The local network may be used: what failed for the want of it is asked
  /// again.
  Future<void> _networkGiven() async {
    final server = _currentServer;
    if (server == null) return;
    if (isRemoteServerType(server.type)) {
      await checkAddress();
      if (ref.mounted && _currentServer?.id == server.id) {
        _invalidateCachesAfterServerSwitch();
      }
    } else if (server.type == 'samba') {
      _lastLook.remove(server.id);
      await lookForChanges();
    }
  }

  /// The music of this device may be read: a folder that could not be is read.
  Future<void> _audioGiven() async {
    final server = _currentServer;
    final Object? library = _activeService;
    if (server?.type != 'local' || library is! IndexedLibrary) return;
    _lastLook.remove(server!.id);
    await _read(server.id, library);
  }

  MusicServiceFactory get _factory => ref.read(musicServiceFactoryProvider);

  @override
  FutureOr<MusicServiceControllerState> build() async {
    ref.listen(permissionProvider(SystemPermission.localNetwork), (was, now) {
      if (now.allowed && !(was ?? now).allowed) unawaited(_networkGiven());
    });
    ref.listen(permissionProvider(SystemPermission.audio), (was, now) {
      if (now.allowed && !(was ?? now).allowed) unawaited(_audioGiven());
    });
    _prefs = await SharedPreferences.getInstance();
    _config = ServerConfigStore(_prefs);
    final config = await _config.load();

    final deviceId = config.deviceId ?? _uuid.v4();
    final updatedConfig = config.copyWith(deviceId: deviceId);

    if (updatedConfig.currentServer case final server?) {
      // Not waited for: the first frame would be.
      unawaited(_permissions.beforeReaching(server.addresses));
      debugPrint(
        'MusicServiceController: Initializing with current server ${server.name}',
      );
      if (isRemoteServerType(server.type)) {
        final remote = await _factory.createRemote(server, deviceId: deviceId);
        _lookAfter(remote, server.id);
        _activeService = remote.service;
      } else {
        _activeService = await _factory.create(server, deviceId: deviceId);
      }
      if (_activeService case final IndexedLibrary library
          when await _isUnindexed(server.id)) {
        unawaited(_looking(server.id, library.startIndexing));
      }
    }

    // Seed the active Plex service's preferred container from the
    // persisted user setting. Reading directly from SharedPreferences
    // here (instead of ref.read on PlaybackSettingsController) avoids
    // building that controller during app bootstrap. Runtime changes to the
    // setting are pushed by PlaybackSettingsController.setTranscodingContainer.
    _pushPlexContainerFromPrefs();

    return updatedConfig;
  }

  /// Where the transcoding container is kept in the preferences.
  static const transcodingContainerKey = 'playback_transcoding_container';

  /// Read the persisted transcoding container from SharedPreferences
  /// and apply it to the active Plex service, if any.
  void _pushPlexContainerFromPrefs() {
    final Object? svc = _activeService;
    if (svc is! TranscodeSessionOwner) return;
    final stored = _prefs.getString(transcodingContainerKey);
    // Empty / missing key → default 'dash' (already the service's
    // initial value). Accept the stored name verbatim if it matches a
    // known protocol; otherwise ignore and keep the default.
    if (stored == 'hls' || stored == 'dash') {
      svc.transcodes.preferredProtocol = stored!;
    }
  }

  /// Public hook used by PlaybackSettingsController to push a new
  /// container choice to the currently-active Plex service at runtime.
  /// Called after the setting is persisted. No-op for non-Plex
  /// backends.
  void applyTranscodingContainer(String value) {
    if (_activeService case final TranscodeSessionOwner svc) {
      svc.transcodes.preferredProtocol = value;
    }
  }

  Future<void> _saveConfig() => _config.write(() {
    final now = state.value ?? const MusicServiceControllerState();
    return _leaving.isEmpty ? now : _without(now, _leaving);
  });

  /// The servers being removed, which are listed until their data is gone:
  /// nothing signs in to one or writes it down any more.
  final _leaving = <String>{};

  static MusicServiceControllerState _without(
    MusicServiceControllerState state,
    Set<String> ids,
  ) => state.copyWith(
    servers: [
      for (final s in state.servers)
        if (!ids.contains(s.id)) s,
    ],
    currentServer: ids.contains(state.currentServer?.id)
        ? null
        : state.currentServer,
  );

  /// The server [id], unless it is being removed.
  MusicServer? _find(String id) => _leaving.contains(id)
      ? null
      : state.value?.servers.where((s) => s.id == id).firstOrNull;

  Future<bool> _isUnindexed(String serverId) async {
    final db = ref.read(localMusicDatabaseProvider);
    final track =
        await (db.select(db.localTracks)
              ..where((t) => t.serverId.equals(serverId))
              ..limit(1))
            .get();
    return track.isEmpty;
  }

  /// When each indexed library was last looked at.
  final Map<String, DateTime> _lastLook = {};

  /// How long a folder is left alone after it was looked at: a computer's
  /// window comes back to the front many times an hour.
  @visibleForTesting
  static const lookEvery = Duration(minutes: 15);

  @visibleForTesting
  void debugForgetLooks() => _lastLook.clear();

  /// Reads what is new in the folder or share in use, quietly: at launch, on
  /// the way back to the app, on a connection and when the network is back. A
  /// share is never walked over mobile data.
  Future<void> lookForChanges() async {
    final server = _currentServer;
    final Object? library = _activeService;
    if (server == null || library is! IndexedLibrary) return;
    final last = _lastLook[server.id];
    if (last != null && DateTime.now().difference(last) < lookEvery) return;
    if (server.type != 'local' && await isOnMobileData()) return;
    if (!identical(library, _activeService)) return;
    await _looking(server.id, library.lookForChanges);
  }

  /// Has [read] look at the library of [serverId]: a look that failed is none.
  Future<void> _looking(String serverId, Future<void> Function() read) async {
    _lastLook[serverId] = DateTime.now();
    await read();
    if (ref.mounted &&
        ref.read(localIndexingProvider.notifier).hasFailed(serverId)) {
      _lastLook.remove(serverId);
    }
  }

  /// [url] as it is stored: an address made whole for Plex and Jellyfin. A
  /// share (`host/share`) and a folder are not addresses and stay as typed.
  static String _storedUrl(String url, {required String type}) =>
      isRemoteServerType(type)
      ? normalizeServerUrl(url, type: type)
      : url.trim();

  /// Adds a new server to the configuration and attempts to log in.
  ///
  /// [attempt] is what the caller gives up a sign-in with: once cancelled,
  /// nothing is added.
  Future<void> login({
    required String name,
    required String url,
    required String username,
    required String password,
    String type = 'jellyfin',
    IndexingOptions? indexingOptions,
    RequestScope? attempt,
  }) async {
    final deviceId = state.value?.deviceId;
    if (deviceId == null) throw Exception('Device ID not available');

    // A local folder has no account.
    final hasAccount = type != 'local';
    var server = MusicServer(
      id: _uuid.v4(),
      name: name,
      url: _storedUrl(url, type: type),
      type: type,
      username: hasAccount ? username : null,
      password: hasAccount ? password : null,
    );

    final MusicService? service;
    RemoteService? signedIn;
    if (isRemoteServerType(type)) {
      final remote = await _factory.createRemote(server, deviceId: deviceId);
      try {
        server = attempt == null
            ? await _signIn(remote, server)
            : await attempt.run(() => _signIn(remote, server));
      } catch (_) {
        remote.close();
        rethrow;
      }
      if (attempt?.isCancelled ?? false) {
        remote.close();
        return;
      }
      signedIn = remote;
      service = remote.service;
    } else {
      if (indexingOptions != null) {
        // Under the server's own id, so they survive a restart.
        await writeIndexingOptions(_prefs, server.id, indexingOptions);
      }
      if (type == 'local') {
        await FolderBookmarks.saveBookmark(server.id, server.url);
      }
      service = await _factory.create(
        server,
        deviceId: deviceId,
        indexingOptions: indexingOptions,
      );
    }

    await _add(server, service);
    if (signedIn != null) _lookAfter(signedIn, server.id);
  }

  /// Links a Plex account by a code: whoever asks closes it.
  Future<PlexLink> linkPlex() async {
    final deviceId = (await future).deviceId;
    if (deviceId == null) throw Exception('Device ID not available');
    return _factory.createPlexLink(deviceId: deviceId);
  }

  /// Adds a server that was signed in to already, by its [token]: there is no
  /// password to keep, so the user signs in again if it is ever refused.
  /// Asks it nothing: the token was tried when it was found.
  Future<void> addSignedIn({
    required String name,
    required String url,
    required String type,
    required String token,
  }) async {
    final deviceId = (await future).deviceId;
    if (deviceId == null) throw Exception('Device ID not available');
    final server = MusicServer(
      id: _uuid.v4(),
      name: name,
      url: _storedUrl(url, type: type),
      type: type,
      token: token,
    );
    final remote = await _factory.createRemote(server, deviceId: deviceId);
    await _add(server, remote.service);
    _lookAfter(remote, server.id);
  }

  /// The one of [found], an account's servers, that is the server [id] here;
  /// null when it is not among them. Throws [AddressRefused] when the server
  /// does not answer: a token goes only to who it was made for.
  Future<PlexLinkServer?> sameServer(
    String id,
    List<PlexLinkServer> found,
  ) async {
    final server = state.value?.servers.where((s) => s.id == id).firstOrNull;
    if (server == null) return null;
    final identity = await _identityOf(server);
    if (identity == null) throw const AddressRefused(AddressProblem.noAnswer);
    return found.where((s) => s.id == identity).firstOrNull;
  }

  /// Gives the server [id] a new [token], after it refused the one it had, and
  /// connects to it.
  Future<void> signInAgain(String id, {required String token}) async {
    final current = state.value;
    final server = current?.servers.where((s) => s.id == id).firstOrNull;
    if (current == null || server == null) return;
    final updated = server.copyWith(token: token);
    state = AsyncData(
      current.copyWith(
        servers: [for (final s in current.servers) s.id == id ? updated : s],
        currentServer: current.currentServer?.id == id
            ? updated
            : current.currentServer,
      ),
    );
    await _saveConfig();
    await connectToServer(updated);
  }

  /// Puts a new [server] among the others and in use.
  Future<void> _add(MusicServer server, MusicService? service) async {
    final current = state.value;
    if (current == null) return;
    _choice++;
    _use(
      service,
      current.copyWith(
        servers: [...current.servers, server],
        // A type this version does not know is stored, not used.
        currentServer: service == null
            ? current.currentServer ?? server
            : server,
      ),
    );
    if (service case final IndexedLibrary library) {
      unawaited(_looking(server.id, library.startIndexing));
    }
    await _saveConfig();
  }

  /// Connects to an existing server, attempting re-authentication if necessary.
  ///
  /// Returns without a word when another server was chosen meanwhile.
  Future<void> connectToServer(MusicServer server) async {
    final choice = ++_choice;
    _connectingId = server.id;
    try {
      await _beforeConnecting(server, choice: choice);
      debugPrint(
        'MusicServiceController: Connecting to server ${server.name} (${server.url})',
      );
      final deviceId = state.value?.deviceId;
      if (deviceId == null) return;

      if (isRemoteServerType(server.type)) {
        await _connectToRemote(server, deviceId: deviceId, choice: choice);
        return;
      }

      final service = await _factory.create(server, deviceId: deviceId);
      if (!_activate(server, service, choice: choice)) return;
      await _saveConfig();
      if (service case final IndexedLibrary library) {
        unawaited(_read(server.id, library));
      }
    } finally {
      if (choice == _choice) _connectingId = null;
    }
  }

  /// A share's music is listed also while the share is away.
  Future<void> _beforeConnecting(
    MusicServer server, {
    required int choice,
  }) async {
    if (server.type == 'local') return;
    try {
      await _permissions.beforeReaching(
        server.addresses,
        refuse: isRemoteServerType(server.type),
      );
    } on LocalNetworkRefused {
      if (choice == _choice) {
        _showOutcome(server.id, ServerConnectionStatus.failure);
      }
      rethrow;
    }
  }

  /// The library to play of a server being connected to by [useLibrary].
  ({String server, String library})? _wanted;

  /// Plays the library [libraryId] of [server]: in one step where the server
  /// is another one too, so nothing of the library it had before is asked for.
  /// It changes only if the server answers.
  Future<void> useLibrary(MusicServer server, String libraryId) async {
    if (state.value?.currentServer?.id == server.id) {
      return setServerLibraryId(server.id, libraryId);
    }
    final wanted = _wanted = (server: server.id, library: libraryId);
    try {
      await connectToServer(server);
    } finally {
      // The same asked for again meanwhile still wants it.
      if (_wanted == wanted && _connectingId != server.id) _wanted = null;
    }
  }

  /// Reads the [library] just connected to: all of it the first time, what is
  /// new after that. What the service before it was writing is waited for, or
  /// it would pass for a library that was read.
  Future<void> _read(String serverId, IndexedLibrary library) async {
    await ref.read(localIndexingProvider.notifier).whenIdle(serverId);
    if (!ref.mounted) return;
    final unindexed = await _isUnindexed(serverId);
    if (!ref.mounted || !identical(library, _activeService)) return;
    if (!unindexed) return lookForChanges();
    await _looking(serverId, library.startIndexing);
  }

  /// Connects to a Plex or Jellyfin [server]: with the session it has, or by
  /// signing in again when it has none or the server refuses it. A server
  /// that does not answer is an error, not a reason to sign in.
  Future<void> _connectToRemote(
    MusicServer server, {
    required String deviceId,
    required int choice,
  }) async {
    final status = ref.read(serverStatusProvider.notifier);
    status.setStatus(server.id, ServerConnectionStatus.connecting);
    RemoteService? remote;
    try {
      remote = await _factory.createRemote(server, deviceId: deviceId);
      final signedIn = await _withSession(remote, server);
      if (!_activate(signedIn, remote.service, choice: choice)) {
        remote.close();
        if (_connectingId != server.id) {
          status.setStatus(server.id, ServerConnectionStatus.idle);
        }
        return;
      }
    } catch (_) {
      remote?.close();
      if (choice != _choice) {
        // The failure of a server no longer wanted is nobody's news.
        if (_connectingId != server.id) {
          status.setStatus(server.id, ServerConnectionStatus.idle);
        }
        return;
      }
      _showOutcome(server.id, ServerConnectionStatus.failure);
      rethrow;
    }
    _lookAfter(remote, server.id);
    await _saveConfig();
    _showOutcome(server.id, ServerConnectionStatus.success);
  }

  /// [server] with a session the server accepts.
  Future<MusicServer> _withSession(
    RemoteService remote,
    MusicServer server,
  ) async {
    if (remote.hasSession) {
      try {
        await remote.check();
        return server;
      } catch (e) {
        if (!RemoteService.isAuthError(e)) rethrow;
      }
    }
    return _signIn(remote, server);
  }

  /// Has [remote], now in use, sign in again by itself when the server refuses
  /// the session, and move when another of its addresses answers.
  void _lookAfter(RemoteService remote, String serverId) {
    remote.renewal = SessionRenewal(
      () => _renewSession(remote, serverId),
      isRefusal: RemoteService.isAuthError,
    );
    final addresses = _addresses = remote.addresses;
    if (addresses == null) return;
    _live
      ..removeWhere((a) => a.target == null)
      ..add(WeakReference(addresses));
    // Found while connecting.
    if (addresses.isFound) {
      remote.moveTo(addresses.current);
      ref.container.read(serverAddressProvider.notifier).use(addresses.current);
    }
    addresses.onMoved = (address) {
      remote.moveTo(address);
      if (!ref.mounted || !identical(_activeService, remote.service)) return;
      ref.container.read(serverAddressProvider.notifier).use(address);
      // What was asked at the other address is still waiting for it.
      _invalidateCachesAfterServerSwitch();
    };
  }

  /// The services the user signed out of.
  final _signedOut = Expando<bool>();

  /// Where the server in use is, when it has several addresses.
  ServerAddresses? _addresses;

  /// Those of every service that is still held: the queue goes on asking the
  /// server its tracks came from after another was chosen.
  final _live = <WeakReference<ServerAddresses>>[];

  /// Finds the address that answers; again, when the network [changed], and
  /// then for every server, each when it is next asked something. Quiet: with
  /// none, what is asked next says so.
  Future<void> checkAddress({bool changed = true}) async {
    if (changed) {
      for (final held in _live) {
        held.target?.doubt();
      }
    }
    final addresses = _addresses;
    if (addresses == null) return;
    try {
      final address = await addresses.inUse();
      if (ref.mounted && identical(addresses, _addresses)) {
        ref.container.read(serverAddressProvider.notifier).use(address);
      }
    } on SocketException {
      // Away from all of them.
    }
  }

  /// A new token for the server [serverId], whose session was refused: with
  /// the password it has. Null without one (a Plex account linked by a code),
  /// and when the session is good after all: some servers refuse one thing
  /// that way.
  ///
  /// Also for one that is not in use, whose tracks are still queued. An earlier
  /// connection to the one in use signs in no more: it would close the session
  /// of the one that took its place. Nor does one the user disconnected.
  Future<String?> _renewSession(RemoteService remote, String serverId) async {
    bool isOld() =>
        _signedOut[remote.service] != null ||
        _currentServer?.id == serverId &&
            !identical(_activeService, remote.service);
    if (_find(serverId)?.password == null || isOld()) return null;
    try {
      await remote.check();
      return null;
    } catch (e) {
      if (!RemoteService.isAuthError(e)) rethrow;
    }
    // Asked again after each wait: it may be on its way out.
    final server = _find(serverId);
    if (server == null || isOld()) return null;
    final signedIn = await _signIn(remote, server);
    final now = _find(serverId);
    // Removed meanwhile, or another account's by now.
    if (now == null ||
        now.username != server.username ||
        now.password != server.password) {
      return null;
    }
    final updated = now.copyWith(
      token: signedIn.token,
      userId: signedIn.userId,
    );
    final current = state.value!;
    state = AsyncData(
      current.copyWith(
        servers: [
          for (final s in current.servers) s.id == serverId ? updated : s,
        ],
        currentServer: current.currentServer?.id == serverId
            ? updated
            : current.currentServer,
      ),
    );
    await _saveConfig();
    return signedIn.token;
  }

  /// Signs in with the password of [server] and returns it with its session.
  Future<MusicServer> _signIn(RemoteService remote, MusicServer server) async {
    final (username, password) = (server.username, server.password);
    if (username == null || password == null) throw const SignInRequired();
    await remote.service.connect(
      name: server.name,
      url: await remote.addresses?.inUse() ?? server.url,
      username: username,
      password: password,
    );
    if (!remote.hasSession) {
      throw Exception('Failed to obtain an authentication token');
    }
    return server.copyWith(token: remote.token, userId: remote.userId);
  }

  /// Makes [server] the one in use, through [service]. False, with nothing
  /// changed, when another was chosen since [choice] or it was removed.
  bool _activate(
    MusicServer server,
    MusicService? service, {
    required int choice,
  }) {
    final current = state.value;
    if (current == null || choice != _choice) return false;
    if (_leaving.contains(server.id)) return false;
    final index = current.servers.indexWhere((s) => s.id == server.id);
    if (index == -1) return false;

    // The stored server, not the one the connection began with: only the
    // session is news.
    var updated = current.servers[index].copyWith(
      token: server.token,
      userId: server.userId,
    );
    if (_wanted case (server: final id, :final library) when id == server.id) {
      updated = updated.copyWith(libraryId: library);
    }
    service?.setLibraryId(updated.libraryId);
    _use(
      service,
      current.copyWith(
        servers: [...current.servers]..[index] = updated,
        currentServer: updated,
      ),
    );
    return true;
  }

  /// Puts [service] in use together with [next].
  void _use(MusicService? service, MusicServiceControllerState next) {
    if (!identical(service, _activeService)) _letGo();
    // The service first: a listener of the state reads it.
    _activeService = service;
    _pushPlexContainerFromPrefs();
    state = AsyncData(next);
    // It follows the server's id, which a reconnection does not change.
    ref.container.invalidate(ownMusicServiceProvider);
    _invalidateCachesAfterServerSwitch();
  }

  /// The service in use is no longer that: what it was reading stops, or it
  /// would go on writing under the same server as the next one.
  void _letGo() {
    _addresses = null;
    final Object? library = _activeService;
    _activeService = null;
    if (library is! IndexedLibrary) return;
    try {
      // Not looked at to the end, so it is looked at again.
      if (library.retire()) _lastLook.remove(_currentServer?.id);
    } catch (e, s) {
      ErrorReporter.report(
        e,
        s,
        source: 'local-indexing',
        context: 'stopping the indexing of a server left',
      );
    }
  }

  /// Shows how a connection ended, for a moment.
  void _showOutcome(String serverId, ServerConnectionStatus outcome) {
    final status = ref.read(serverStatusProvider.notifier);
    status.setStatus(serverId, outcome);
    Future.delayed(const Duration(seconds: 3), () {
      // Not over what it says by now: another attempt may be under way.
      if (ref.mounted && ref.read(serverStatusProvider)[serverId] == outcome) {
        status.setStatus(serverId, ServerConnectionStatus.idle);
      }
    });
  }

  /// Removes a server from the configuration AND wipes every artifact
  /// it owned: the on-disk songs + artwork directories, the per-server
  /// rows in the local Drift DB, the in-memory negative-artwork cache,
  /// the offline index and album snapshots maintained by
  /// `DownloadService`, and its password + access
  /// token in the platform keychain.
  ///
  /// **Order matters**: cleanup runs FIRST (cancel indexing → wipe
  /// disk → wipe DB → wipe the offline index → drop neg cache), THEN we mutate
  /// state and invalidate provider families. Mutating state first
  /// would leave widgets briefly observing a removed-server with the
  /// pipeline still able to access stale on-disk data, and worse:
  /// invalidate-first means an `artworkPathProvider` re-read can
  /// race with `delete(recursive: true)` mid-flight (`FileSystemException`,
  /// half-deleted JPEGs served back from `cachedPath`).
  ///
  /// Failures inside [purgeServerData] are logged but never thrown —
  /// the server is already gone from the user's POV; surfacing the
  /// error would produce a confusing snackbar after a successful UI
  /// removal. Orphan data left by partial failure is reaped at a later
  /// launch (`orphanServerDirSweepProvider`).
  Future<void> removeServer(String id) async {
    if (state.value == null || !_leaving.add(id)) return;
    try {
      await _remove(id);
    } finally {
      _leaving.remove(id);
    }
  }

  Future<void> _remove(String id) async {
    // 1. Cleanup BEFORE state mutation — see docstring for ordering rationale.
    //    Indexing first: it would keep writing rows into the tables about to
    //    be wiped, a stopped run what it read so far. Any other service that
    //    read this server was stopped when it was left.
    final Object? library = _activeService;
    if (_currentServer?.id == id && library is IndexedLibrary) {
      try {
        library.retire();
      } catch (e, s) {
        ErrorReporter.report(
          e,
          s,
          source: 'server-removal',
          context: 'cancelling the indexing of server $id',
        );
      }
    }
    try {
      await ref
          .read(localIndexingProvider.notifier)
          .whenIdle(id)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException catch (e, s) {
      // A share that answers nothing: the server goes all the same.
      ErrorReporter.report(
        e,
        s,
        source: 'server-removal',
        context: 'waiting for the indexing of server $id',
      );
    }
    _lastLook.remove(id);
    await purgeServerData(ref, id);
    await _config.forget(id);
    // The totals in the storage settings, for the bytes just freed.
    ref.invalidate(coversUsageProvider);

    // 2. Compute the new state from what it is now: another server may have
    //    been chosen during the cleanup. If the removed server was active, we
    //    drop the active service; this also stops indexing observers
    //    from observing a no-longer-relevant indexer.
    final current = state.value;
    if (current == null) return;
    if (current.currentServer?.id == id) _letGo();
    state = AsyncData(_without(current, {id}));

    // 3. Invalidate every server-scoped provider family AFTER the disk
    //    wipe — `artworkPathProvider` will re-resolve fresh and
    //    correctly return null for the removed server's items.
    _invalidateCachesAfterServerSwitch();

    await _saveConfig();
  }

  /// Sets or clears the active music-library id for a server.
  ///
  /// The first call after a fresh login is what persists the library
  /// the user picked in the post-connect dialog; editing later on (via
  /// the folder button in the edit dialog) goes through here too.
  /// When this server is the currently-active one, the live service is
  /// reconfigured in place via [MusicService.setLibraryId] so read
  /// operations immediately target the new library without having to
  /// drop-and-recreate the service.
  Future<void> setServerLibraryId(String serverId, String? libraryId) async {
    final currentState = state.value;
    if (currentState == null) return;
    final servers = List<MusicServer>.from(currentState.servers);
    final index = servers.indexWhere((s) => s.id == serverId);
    if (index == -1) return;

    final updated = servers[index].copyWith(libraryId: libraryId);
    servers[index] = updated;
    final isCurrent = currentState.currentServer?.id == serverId;
    state = AsyncData(
      currentState.copyWith(
        servers: servers,
        currentServer: isCurrent ? updated : currentState.currentServer,
      ),
    );
    if (isCurrent) {
      _activeService?.setLibraryId(libraryId);
    }
    _invalidateCachesAfterServerSwitch();
    await _saveConfig();
  }

  /// Updates an existing server's details.
  Future<void> updateServer({
    required String id,
    String? name,
    String? url,
    String? username,
    String? password,
  }) async {
    final current = state.value;
    if (current == null) return;
    final index = current.servers.indexWhere((s) => s.id == id);
    if (index == -1) return;

    final old = current.servers[index];
    var updated = old.copyWith(
      name: name ?? old.name,
      url: url == null ? old.url : _storedUrl(url, type: old.type),
      username: username ?? old.username,
      // An empty password means "unchanged": the edit form cannot show the
      // stored one, so its field starts empty.
      password: (password == null || password.isEmpty)
          ? old.password
          : password,
    );
    // A session belongs to the account that opened it: kept, it would leave
    // the previous user signed in.
    final otherAccount =
        (updated.username ?? '') != (old.username ?? '') ||
        updated.password != old.password;
    if (otherAccount) updated = updated.copyWith(token: null, userId: null);
    // What was looked at is another folder.
    if (updated.url != old.url) _lastLook.remove(id);
    // Whoever answers there says who it is again, when that is asked.
    if (updated.url != old.url && old.otherUrls.isEmpty) {
      updated = updated.copyWith(identity: null);
    }

    final isCurrent = current.currentServer?.id == id;
    state = AsyncData(
      current.copyWith(
        servers: [...current.servers]..[index] = updated,
        currentServer: isCurrent ? updated : current.currentServer,
      ),
    );

    // A connection to this server under way has the old details, so it is
    // dropped now; one to another server is a later choice, and goes on.
    final reconnect = _connectingId == null ? isCurrent : _connectingId == id;
    if (reconnect) _choice++;
    final choice = _choice;

    if (updated.type == 'local' && updated.url != old.url) {
      await FolderBookmarks.saveBookmark(id, updated.url);
    }
    if (otherAccount) await _config.forgetToken(id);
    await _saveConfig();
    _invalidateCachesAfterServerSwitch();
    if (reconnect && choice == _choice) await connectToServer(updated);
  }

  /// Opens the folder of the server [id] again, just picked as [path]: it is
  /// the same folder, so nothing kept for it changes.
  Future<void> reopenFolder(String id, String path) async {
    await FolderBookmarks.saveBookmark(id, path);
    _lastLook.remove(id);
    if (!ref.mounted) return;
    final current = state.value?.currentServer;
    if (current?.id == id) await connectToServer(current!);
  }

  /// Gives the server [id] another address, where it answers from elsewhere.
  ///
  /// It is asked who it is first, and has to be the same server: throws
  /// [AddressRefused] when it is not, or does not answer. No sign-in is sent
  /// to find out.
  Future<void> addAddress(String id, String url) async {
    MusicServer? find() =>
        state.value?.servers.where((s) => s.id == id).firstOrNull;
    final server = find();
    if (server == null) return;
    final address = _storedUrl(url, type: server.type);
    if (server.addresses.contains(address)) return;
    await _permissions.beforeReaching([address], refuse: true);

    final String? answer;
    try {
      answer = await _who(address, server.type);
    } catch (e) {
      if (!isNetworkFailure(e)) rethrow;
      throw const AddressRefused(AddressProblem.noAnswer);
    }
    if (answer == null) throw const AddressRefused(AddressProblem.otherServer);

    final identity = await _identityOf(server);
    if (identity == null) {
      throw const AddressRefused(AddressProblem.notCompared);
    }
    if (answer != identity) {
      throw const AddressRefused(AddressProblem.otherServer);
    }
    final now = find();
    // Its address was changed meanwhile: what was compared is another server.
    if (now == null || now.url != server.url) return;
    await _setAddresses(now, [...now.addresses, address], identity: identity);
  }

  /// Who answers at [address]; null when it is no server of this [type].
  Future<String?> _who(String address, String type) async {
    try {
      return await _factory.identify(address, type: type);
    } on FormatException {
      return null;
    }
  }

  /// Who [server] is, asked of its addresses where it is not known; null when
  /// none of them answers.
  Future<String?> _identityOf(MusicServer server) async {
    if (server.identity case final known?) return known;
    for (final address in server.addresses) {
      try {
        if (await _who(address, server.type) case final who?) return who;
      } catch (e) {
        if (!isNetworkFailure(e)) rethrow;
      }
    }
    return null;
  }

  /// Takes an address from the server [id]; never the last one.
  Future<void> removeAddress(String id, String address) async {
    final server = state.value?.servers.where((s) => s.id == id).firstOrNull;
    if (server == null) return;
    final left = [
      for (final a in server.addresses)
        if (a != address) a,
    ];
    if (left.isEmpty || left.length == server.addresses.length) return;
    await _setAddresses(server, left, identity: server.identity);
  }

  Future<void> _setAddresses(
    MusicServer server,
    List<String> addresses, {
    required String? identity,
  }) async {
    final current = state.value;
    if (current == null) return;
    final updated = server.copyWith(
      url: addresses.first,
      otherUrls: addresses.sublist(1),
      identity: identity,
    );
    final inUse = current.currentServer?.id == server.id;
    state = AsyncData(
      current.copyWith(
        servers: [
          for (final s in current.servers) s.id == server.id ? updated : s,
        ],
        currentServer: inUse ? updated : current.currentServer,
      ),
    );
    await _saveConfig();
    if (inUse && _currentServer?.id == server.id && _connectingId == null) {
      await connectToServer(updated);
    }
  }

  /// Leaves the active service, before everything is erased: no server is in
  /// use any more. The server stays configured and its keychain entries are
  /// left alone: they go with it, through [removeServer].
  Future<void> logout() async {
    _choice++;
    _connectingId = null;
    // Out of use before the wait: a server chosen during it must stay.
    final service = _activeService;
    if (service != null) _signedOut[service] = true;
    _letGo();
    final current = state.value;
    state = AsyncData(
      MusicServiceControllerState(
        servers: current?.servers ?? [],
        deviceId: current?.deviceId,
      ),
    );
    try {
      await service?.logout();
    } catch (_) {
      // Best effort: the service is no longer in use.
    }
    await _saveConfig();
  }

  /// Logs out a specific server and removes it.
  Future<void> logoutServer(String id) async {
    if (id == _currentServer?.id) {
      try {
        await _activeService?.logout();
      } catch (_) {
        // Best effort: the server is removed next.
      }
    }
    await removeServer(id);
  }

  // The connected service is not part of the state (it is not a value, and
  // its identity is what `musicServiceProvider` hands out), so these two are
  // the controller's imperative API, read through `.notifier`.
  // ignore: riverpod_lint/avoid_public_notifier_properties -- a live handle
  MusicService? get service => _activeService;
  // ignore: riverpod_lint/avoid_public_notifier_properties -- of that handle
  bool get isAuthenticated => _activeService != null;

  MusicServer? get _currentServer => state.value?.currentServer;

  /// Thin wrapper around the shared cache-invalidation helper so the many
  /// `connectToServer` / `removeServer` branches can invoke it by name.
  /// Dependent providers that `ref.watch(musicServiceProvider)` rebuild on
  /// their own when this controller's state updates.
  ///
  /// Through the **container**, never `ref.invalidate`: most of those caches
  /// depend on this controller (via `currentServerIdProvider`), and in debug
  /// `Ref.invalidate` throws `CircularDependencyError` for any mounted
  /// dependent of the caller. It threw on `forYouFeedProvider` (kept alive,
  /// so always mounted), half-way through the list and before
  /// `removeServer` reached `_saveConfig()` — a removed server came back on
  /// the next launch.
  void _invalidateCachesAfterServerSwitch() =>
      invalidateCachesAfterServerSwitch(ref.container.invalidate);
}
