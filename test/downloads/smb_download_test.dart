// The SMB download path of `DownloadService` (dart_smb2 0.2.0): the copy
// goes straight to the target (dart_smb2 stages `<target>.part-<hex>` and
// renames it), a stop cancels it through the `Smb2CancelToken` the service
// keeps per copy, and partial files a killed app left are swept. The share
// is a fake `ShareFileCopier` that behaves like `Smb2Pool.downloadToFile`:
// a part beside the target, renamed when complete, removed on failure, and
// a cancelled token throws a `cancelled` `Smb2Exception`.
import 'dart:async';
import 'dart:io';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/stale_parts.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/memory_database.dart';
import '../helpers/memory_path_provider.dart';

class _FakePlaybackService implements PlaybackService {
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

typedef _Copy =
    Future<int> Function(
      String destPath,
      Smb2CancelToken? token,
      void Function(double progress)? onProgress,
    );

/// An SMB library whose copies [copy] makes.
class _FakeShare extends FakeMusicService implements ShareFileCopier {
  _FakeShare({super.downloadUrlProvider});

  late _Copy copy = writeWhole;

  /// The destination of each copy.
  final List<String> destinations = [];

  /// The token of each copy, as it was handed over.
  final List<Smb2CancelToken?> tokens = [];

  /// Whether each copy's token was already cancelled when it began.
  final List<bool> cancelledAtStart = [];

  @override
  Future<int> downloadTrackToFile(
    String itemId,
    String destPath, {
    void Function(double progress)? onProgress,
    Smb2CancelToken? cancelToken,
  }) {
    destinations.add(destPath);
    tokens.add(cancelToken);
    cancelledAtStart.add(cancelToken?.isCancelled ?? false);
    return copy(destPath, cancelToken, onProgress);
  }

  /// `downloadToFile` with nothing in its way.
  static Future<int> writeWhole(
    String destPath,
    Smb2CancelToken? token,
    void Function(double progress)? onProgress,
  ) async {
    token?.throwIfCancelled();
    final part = File('$destPath.part-0123abcd');
    await part.writeAsBytes(List<int>.filled(256, 1));
    onProgress?.call(1);
    token?.throwIfCancelled();
    await part.rename(destPath);
    return 256;
  }
}

const _server = 'aaaaaaaa-0000-4000-8000-000000000003';

const _song = MediaEntity(
  id: 's1',
  name: 'Harbour Lights',
  type: MediaItemType.song,
  codec: 'mp3',
);

const _song2 = MediaEntity(
  id: 's2',
  name: 'Low Tide',
  type: MediaItemType.song,
  codec: 'mp3',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late _FakeShare share;
  late SharedPreferences prefs;
  late List<ProviderContainer> containers;
  late DownloadService service;
  late String target;

  DownloadService newService() {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        playbackServiceProvider.overrideWithValue(_FakePlaybackService()),
        currentServerIdProvider.overrideWithValue(_server),
        ownServerIdProvider.overrideWithValue(_server),
        musicServiceProvider.overrideWithValue(share),
        catalogueServiceProvider.overrideWithValue(share),
        ownMusicServiceProvider.overrideWithValue(share),
      ],
    );
    containers.add(container);
    return container.read(downloadServiceProvider.notifier);
  }

  String? lastError() =>
      containers.last.read(downloadServiceProvider).lastError?.toString();

  /// The partial files in the target's folder.
  List<String> parts() => File(target).parent
      .listSync()
      .map((e) => p.basename(e.path))
      .where(isDownloadPart)
      .toList();

  setUp(() async {
    tmp = installMemoryPathProvider(prefix: 'flumael_smb_download_test_');
    ServerStoragePaths.invalidateKnownDirsForServer(_server);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    containers = [];
    share = _FakeShare(
      downloadUrlProvider: (id) => ('smb2://user@nas/music/$id.mp3', 'mp3'),
    );
    service = newService();
    await service.loaded;
    await service.staleSweep;
    target = await ServerStoragePaths.songPath(_server, 's1', 'mp3');
  });

  tearDown(() {
    for (final c in containers) {
      c.dispose();
    }
    removeMemoryPathProvider(tmp);
  });

  test(
    'a copy goes straight to the target, with a token, and is kept',
    () async {
      await service.downloadTrack(_song);

      expect(share.destinations, [target]);
      expect(share.tokens.single, isNotNull);
      expect(File(target).lengthSync(), 256);
      expect(parts(), isEmpty, reason: 'no .part of its own beside the copy');
      expect(lastError(), isNull);
      expect((await service.savedTrack('s1'))!.size, 256);
    },
  );

  test('a stop during the copy cancels it: no error, no file', () async {
    final copying = Completer<void>();
    share.copy = (dest, token, onProgress) async {
      final part = File('$dest.part-0123abcd');
      await part.writeAsBytes([1, 2, 3]);
      copying.complete();
      await token!.whenCancelled;
      await part.delete();
      token.throwIfCancelled();
      throw StateError('unreachable');
    };

    final download = service.downloadTrack(_song);
    await copying.future;
    service.cancelDownload('s1');
    await download;

    expect(lastError(), isNull);
    expect(File(target).existsSync(), isFalse);
    expect(parts(), isEmpty);
    expect(await service.savedTrack('s1'), isNull);
  });

  test('a stop before the copy starts hands it a cancelled token', () async {
    share = _FakeShare(
      downloadUrlProvider: (id) {
        // Stopped while the URL was being resolved.
        service.cancelDownload(id);
        return ('smb2://user@nas/music/$id.mp3', 'mp3');
      },
    );
    service = newService();
    await service.loaded;

    await service.downloadTrack(_song);

    expect(share.cancelledAtStart, [isTrue]);
    expect(lastError(), isNull);
    expect(File(target).existsSync(), isFalse);
    expect(parts(), isEmpty);
  });

  test('a share out of reach makes the song wait, with no error', () async {
    share.copy = (dest, token, onProgress) async => throw const Smb2Exception(
      'Read from socket failed',
      type: Smb2ErrorType.connection,
    );

    await service.downloadTrack(_song);

    await pumpEventQueue();
    expect(lastError(), isNull);
    final state = containers.last.read(downloadServiceProvider);
    expect(state.batches.values.single, {'s1'});
    expect(File(target).existsSync(), isFalse);
    expect(await service.savedTrack('s1'), isNull);
  });

  test('a stop that lands after the copy ended discards it', () async {
    share.copy = (dest, token, onProgress) async {
      final written = await _FakeShare.writeWhole(dest, token, onProgress);
      // After dart_smb2's last check of the token, before the service
      // keeps the file.
      service.cancelDownload('s1');
      return written;
    };

    await service.downloadTrack(_song);

    expect(lastError(), isNull);
    expect(File(target).existsSync(), isFalse);
    expect(await service.savedTrack('s1'), isNull);
  });

  group('partial files a killed app left', () {
    test("a song's own are removed before it downloads again", () async {
      for (final name in [
        '$target.part',
        '$target.part.part-65192f6f',
        '$target.part-bde54073',
      ]) {
        File(name).writeAsBytesSync([0]);
      }

      await service.downloadTrack(_song);

      expect(parts(), isEmpty);
      expect(File(target).lengthSync(), 256);
    });

    test('a running transfer keeps its own from an index sweep', () async {
      final copying = Completer<void>();
      final release = Completer<void>();
      share.copy = (dest, token, onProgress) async {
        final part = File('$dest.part-0123abcd')..writeAsBytesSync([1]);
        copying.complete();
        await release.future;
        await part.rename(dest);
        return 1;
      };
      final other = await ServerStoragePaths.songPath(_server, 'zz9', 'flac');
      File('$other.part-bde54073').writeAsBytesSync([1]);
      final download = service.downloadTrack(_song);
      await copying.future;

      // The sweep an index load runs, with the copy still writing.
      expect(await service.sweepStaleParts(), 1);
      expect(File('$other.part-bde54073').existsSync(), isFalse);
      expect(File('$target.part-0123abcd').existsSync(), isTrue);

      release.complete();
      await download;
      expect(lastError(), isNull);
      expect(File(target).lengthSync(), 1);
      expect(parts(), isEmpty);
      expect((await service.savedTrack('s1'))!.size, 1);
    });

    test('the server folder is swept when its index loads', () async {
      final other = await ServerStoragePaths.songPath(_server, 'zz9', 'flac');
      final keep = await ServerStoragePaths.songPath(_server, 'k1', 'mp3');
      File(keep).writeAsBytesSync([1]);
      File('$other.part.part-f125799e').writeAsBytesSync([1]);
      File('$other.part').writeAsBytesSync([1]);
      File('$target.part-bde54073').writeAsBytesSync([1]);

      final fresh = newService();
      await fresh.loaded;
      expect(await fresh.staleSweep, 3);

      expect(File(keep).existsSync(), isTrue, reason: 'a downloaded song');
      expect(File('$other.part').existsSync(), isFalse);
      expect(File('$other.part.part-f125799e').existsSync(), isFalse);
      expect(parts(), isEmpty);
    });

    test('a sweep skips the files a transfer writes', () async {
      final dir = await ServerStoragePaths.songsDir(_server);
      File('$target.part-0123abcd').writeAsBytesSync([1]);
      final removed = await removeStaleDownloadParts(
        dir,
        inUse: (path) => isPartOf(path, target),
      );
      expect(removed, 0);
      expect(File('$target.part-0123abcd').existsSync(), isTrue);
    });
  });

  group('the parts of a target', () {
    test('match by folder and name', () {
      const target = '/data/flumael/sid/ab/s1.mp3';
      expect(isPartOf('$target.part', target, context: p.posix), isTrue);
      expect(isPartOf('$target.part-0f', target, context: p.posix), isTrue);
      expect(isPartOf('/data/flumael/sid/ab/s10.mp3.part', target), isFalse);
      expect(isPartOf('/data/flumael/sid/cd/s1.mp3.part', target), isFalse);
      expect(isPartOf(target, target, context: p.posix), isFalse);
    });

    test('on Windows, whichever separator spells them', () {
      // A target is built with `/` over the platform root; a listing of
      // its folder joins the names with `\`.
      const target = r'C:\Users\me\AppData\Roaming\flumael/sid/ab/s1.mp3';
      const listed =
          r'C:\Users\me\AppData\Roaming\flumael/sid/ab\s1.mp3.part-0f';
      const recursive =
          r'C:\Users\me\AppData\Roaming\flumael\sid\ab\s1.mp3.part';
      expect(listed.startsWith('$target.'), isFalse);
      expect(isPartOf(listed, target, context: p.windows), isTrue);
      expect(isPartOf(recursive, target, context: p.windows), isTrue);
      expect(
        isPartOf(
          r'C:\Users\me\AppData\Roaming\flumael\sid\cd\s1.mp3.part',
          target,
          context: p.windows,
        ),
        isFalse,
      );
      expect(
        isPartOf(
          r'C:\Users\me\AppData\Roaming\flumael\sid\ab\s10.mp3.part',
          target,
          context: p.windows,
        ),
        isFalse,
      );
    });
  });

  test('a second download of a running track is ignored, and a stop ends '
      'the one copy', () async {
    final copying = Completer<void>();
    final release = Completer<void>();
    share.copy = (dest, token, onProgress) async {
      final part = File('$dest.part-0123abcd')..writeAsBytesSync([1]);
      if (!copying.isCompleted) copying.complete();
      await Future.any([release.future, token!.whenCancelled]);
      if (token.isCancelled) {
        await part.delete();
        token.throwIfCancelled();
      }
      await part.rename(dest);
      return 1;
    };

    // A single download, then its album while it runs.
    final single = service.downloadTrack(_song);
    await copying.future;
    final album = service.downloadAlbum('al1', [_song]);
    await pumpEventQueue();
    expect(share.destinations, hasLength(1), reason: 'one copy');
    expect(
      containers.last.read(downloadServiceProvider).progress,
      contains('s1'),
      reason: 'the running copy keeps its progress',
    );

    service.cancelDownload('s1');
    await single;
    await album;
    release.complete();

    expect(share.tokens.single!.isCancelled, isTrue);
    expect(lastError(), isNull);
    expect(File(target).existsSync(), isFalse);
    expect(parts(), isEmpty);
    expect(await service.savedTrack('s1'), isNull);
  });

  test('stopping every batch keeps the progress of a track whose single '
      'download is running', () async {
    final releases = <String, Completer<void>>{};
    final copying = <String, Completer<void>>{};
    share.copy = (dest, token, onProgress) async {
      final id = p.basenameWithoutExtension(dest);
      copying.putIfAbsent(id, Completer.new).complete();
      await Future.any([
        releases.putIfAbsent(id, Completer.new).future,
        token!.whenCancelled,
      ]);
      token.throwIfCancelled();
      await File(dest).writeAsBytes([1]);
      return 1;
    };

    // A single download of s1, then an album with it whose copy of s2
    // is running when every batch is stopped.
    final single = service.downloadTrack(_song);
    await copying.putIfAbsent('s1', Completer.new).future;
    final album = service.downloadAlbum('al1', [_song, _song2]);
    await copying.putIfAbsent('s2', Completer.new).future;

    service.cancelAllBatches();
    await album;
    expect(
      containers.last.read(downloadServiceProvider).progress,
      contains('s1'),
      reason: 'the single copy of s1 is still running',
    );

    releases['s1']!.complete();
    await single;
    expect(lastError(), isNull);
    expect((await service.savedTrack('s1'))!.size, 1);
    expect(await service.savedTrack('s2'), isNull);
  });

  test("a batch stopped on a track leaves the stop to the track's running "
      'single download', () async {
    final copying = Completer<void>();
    final release = Completer<void>();
    share.copy = (dest, token, onProgress) async {
      copying.complete();
      // Past the copy's last check of the token: only the stop flag can
      // still discard it.
      await release.future;
      await File(dest).writeAsBytes([1]);
      return 1;
    };

    final single = service.downloadTrack(_song);
    await copying.future;
    // The batch is on s1 (its download ignored) when it is stopped: the
    // stop lands on the single copy.
    final album = service.downloadAlbum('al1', [_song]);
    service.cancelBatch('al1');
    await album;
    await pumpEventQueue();

    release.complete();
    await single;
    expect(lastError(), isNull);
    expect(File(target).existsSync(), isFalse);
    expect(await service.savedTrack('s1'), isNull);
  });
}
