import 'dart:async';

import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller_state.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class _Libraries extends NullMusicService {
  _Libraries(this.libraries);

  final List<MusicLibrary> libraries;

  @override
  Future<List<MusicLibrary>> fetchLibraries() async => libraries;
}

/// The saved servers, none in use, with no keychain or network behind them;
/// it writes down what it was asked to do.
class FakeServers extends MusicServiceController {
  FakeServers(this.saved, {this.libraries = const []});

  final List<MusicServer> saved;
  final List<MusicLibrary> libraries;

  // ignore: riverpod_lint/avoid_public_notifier_properties -- a fake's own record
  /// What the next login throws.
  Object? refuse;

  // ignore: riverpod_lint/avoid_public_notifier_properties -- a fake's own record
  /// Holds the next login until it completes.
  Completer<void>? answer;

  final used = <String>[];
  final logins = <({String name, String url, String user})>[];
  final chosen = <String?>[];

  @override
  Future<MusicServiceControllerState> build() async =>
      MusicServiceControllerState(servers: saved);

  @override
  MusicService? get service => _Libraries(libraries);

  @override
  Future<void> connectToServer(MusicServer server) async => used.add(server.id);

  @override
  Future<void> login({
    required String name,
    required String url,
    required String username,
    required String password,
    String type = 'jellyfin',
    IndexingOptions? indexingOptions,
    RequestScope? attempt,
  }) async {
    logins.add((name: name, url: url, user: username));
    await answer?.future;
    if (attempt?.isCancelled ?? false) return;
    if (refuse case final error?) throw error;
    final server = MusicServer(id: 'new', name: name, url: url, type: type);
    state = AsyncData(
      MusicServiceControllerState(
        servers: [...saved, server],
        currentServer: server,
      ),
    );
  }

  @override
  Future<void> setServerLibraryId(String serverId, String? libraryId) async =>
      chosen.add(libraryId);
}
