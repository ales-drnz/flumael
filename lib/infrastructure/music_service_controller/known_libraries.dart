import 'dart:async';
import 'dart:convert';

import 'package:flumael/infrastructure/domain/music_library.dart';
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/music_service_controller/server_purge_hooks.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_path_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A music library of a saved server, as it was when the server was last in
/// use: enough to draw it while another one is.
@immutable
class KnownLibrary {
  /// Null for a folder or a share, which is one library.
  final String? id;
  final String name;

  /// The album whose cover stands for it, and the server's stamp of that cover.
  final String? album;
  final String? version;

  const KnownLibrary({this.id, required this.name, this.album, this.version});

  factory KnownLibrary.fromJson(Map<String, dynamic> json) => KnownLibrary(
    id: json['id'] as String?,
    name: json['name'] as String? ?? '',
    album: json['album'] as String?,
    version: json['version'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': ?id,
    'name': name,
    'album': ?album,
    'version': ?version,
  };

  ArtworkRef? artworkOf(String serverId) => album == null
      ? null
      : ArtworkRef(serverId: serverId, itemId: album!, version: version);

  @override
  bool operator ==(Object other) =>
      other is KnownLibrary &&
      other.id == id &&
      other.name == name &&
      other.album == album &&
      other.version == version;

  @override
  int get hashCode => Object.hash(id, name, album, version);
}

/// The music libraries of each saved server, by its id. A server never in use
/// since this is kept has none.
final knownLibrariesProvider =
    NotifierProvider<KnownLibraries, Map<String, List<KnownLibrary>>>(
      KnownLibraries.new,
    );

class KnownLibraries extends Notifier<Map<String, List<KnownLibrary>>> {
  static const prefKey = 'known_libraries';

  /// How many albums are tried for one with a cover.
  static const int _tried = 8;

  int _look = 0;

  @override
  Map<String, List<KnownLibrary>> build() {
    // Held no longer than the server: written again, it would come back.
    ref.onDispose(
      ref.read(serverPurgeHooksProvider).register((id) async => _forget(id)),
    );
    return _read(ref.read(sharedPreferencesProvider));
  }

  static Map<String, List<KnownLibrary>> _read(SharedPreferences prefs) {
    final raw = prefs.getString(prefKey);
    if (raw == null) return const {};
    try {
      return {
        for (final MapEntry(:key, :value)
            in (jsonDecode(raw) as Map<String, dynamic>).entries)
          key: [
            for (final library in value as List<dynamic>)
              KnownLibrary.fromJson(library as Map<String, dynamic>),
          ],
      };
    } catch (e, s) {
      // Asked of the server again when it is in use.
      ErrorReporter.report(
        e,
        s,
        source: 'servers',
        context: 'reading $prefKey',
      );
      return const {};
    }
  }

  static Future<void> _write(
    SharedPreferences prefs,
    Map<String, List<KnownLibrary>> all,
  ) => prefs.setString(
    prefKey,
    jsonEncode({
      for (final MapEntry(:key, :value) in all.entries)
        key: [for (final library in value) library.toJson()],
    }),
  );

  /// Takes the server [id] out of what is saved.
  static Future<void> forgetIn(SharedPreferences prefs, String id) async {
    final all = _read(prefs);
    if (!all.containsKey(id)) return;
    await _write(prefs, {...all}..remove(id));
  }

  void _forget(String id) {
    _look++;
    state = {...state}..remove(id);
  }

  /// Asks the server in use which music libraries it has, and finds a cover
  /// for each that has none, or whose cover is gone.
  Future<void> look() async {
    final look = ++_look;
    final id = ref.read(ownServerIdProvider);
    final service = ref.read(ownMusicServiceProvider);
    if (id == null || service is NullMusicService) return;
    bool isOld() =>
        !ref.mounted || look != _look || ref.read(ownServerIdProvider) != id;
    try {
      final before = state[id] ?? const <KnownLibrary>[];
      final List<KnownLibrary> found;
      if (service is IndexedLibrary) {
        found = [before.firstOrNull ?? const KnownLibrary(name: '')];
      } else {
        found = [
          for (final library in await service.fetchLibraries())
            if (library.type == MusicLibraryType.music) _again(library, before),
        ];
      }
      if (isOld()) return;
      // The names first: a cover may take a while.
      await _keep(id, found);
      for (var i = 0; i < found.length; i++) {
        final covered = await _covered(id, service, found[i]);
        if (isOld()) return;
        if (covered == found[i]) continue;
        found[i] = covered;
        await _keep(id, found);
      }
    } catch (e, s) {
      // The next time it is in use.
      if (isNetworkFailure(e) || isOld()) return;
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'servers',
        key: 'known-libraries',
        context: 'asking for the libraries',
      );
    }
  }

  static KnownLibrary _again(MusicLibrary library, List<KnownLibrary> before) {
    final old = before.where((l) => l.id == library.id).firstOrNull;
    return KnownLibrary(
      id: library.id,
      name: library.name,
      album: old?.album,
      version: old?.version,
    );
  }

  Future<void> _keep(String id, List<KnownLibrary> libraries) async {
    if (listEquals(state[id], libraries)) return;
    state = {...state, id: List.unmodifiable(libraries)};
    await _write(ref.read(sharedPreferencesProvider), state);
  }

  /// [library] with a cover that is there: its own while it is, or the one of
  /// the album played the most that has any.
  Future<KnownLibrary> _covered(
    String serverId,
    MusicService service,
    KnownLibrary library,
  ) async {
    // Covers come from the library that is browsed: a room's, now.
    if (ref.read(currentServerIdProvider) != serverId) return library;
    final own = library.artworkOf(serverId);
    if (own != null && await _hasCover(own)) return library;
    final albums = switch (service) {
      final SeveralLibraries several when library.id != null =>
        await several.albumsIn(library.id!, limit: _tried),
      _ => await service.getAlbums(
        limit: _tried,
        sortBy: SortField.playCount,
        descending: true,
      ),
    };
    for (final MediaEntity album in albums) {
      final artwork = album.toArtworkRef(serverId);
      if (artwork is! SingleArtworkRef || !await _hasCover(artwork)) continue;
      return KnownLibrary(
        id: library.id,
        name: library.name,
        album: artwork.itemId,
        version: artwork.version,
      );
    }
    return library;
  }

  Future<bool> _hasCover(ArtworkRef artwork) async {
    if (!ref.mounted) return false;
    // Listened to while it is on its way: nobody looks at it otherwise.
    final asked = ref.listen(artworkPathProvider(artwork).future, (_, _) {});
    try {
      return await asked.read() != null;
    } finally {
      asked.close();
    }
  }
}

/// Learns the libraries of the server in use, when it is chosen and when a
/// reading of its files ends. Watched by the shell (`AppNavigation`).
final knownLibrariesCheckProvider = Provider<void>((ref) {
  void look() => unawaited(ref.read(knownLibrariesProvider.notifier).look());
  ref
    ..listen(ownMusicServiceProvider, (_, _) => look(), fireImmediately: true)
    ..listen(localIndexingProvider.select((s) => s.isIndexing), (_, reading) {
      if (!reading) look();
    });
});
