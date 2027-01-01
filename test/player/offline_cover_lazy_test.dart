// A downloaded track's cover is read when the track is about to play — the
// one playing and the next — never at queue build (one disk read per album
// before the first note, and an LRU of 50 whole covers). The one playing
// gets its cover file as `artUri`, for the OS media session, and its file's
// mtime is moved to now: the downloads' limit evicts by last play.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/infrastructure/storage/songs_in_use.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/core/replay_gain_plan.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/own_track_factory.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player implements Player {
  @override
  PlayerState get state => const PlayerState();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Playback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  @override
  final Player player = _Player();
  @override
  Stream<MediaSessionCommand> get mediaSessionCommands => const Stream.empty();
  @override
  Stream<bool> get playWhenReadyStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<bool> get preparingNext => const Stream.empty();
  @override
  bool playWhenReady = false;
  @override
  Duration position = Duration.zero;
  @override
  bool handMade = false;

  @override
  void setStreamResolver(StreamResolver resolver) {}

  @override
  Future<void> playQueue(
    List<PlayableTrack> tracks, {
    int index = 0,
    bool play = true,
    Duration? at,
    List<String>? startOrder,
  }) async {
    queue.add(tracks);
    current.add(tracks[index]);
  }

  @override
  Future<void> setShuffleFlag(bool enabled) async {}

  @override
  Future<void> setReplayGainContext(ReplayGainContext context) async {}

  @override
  void patchTrack(PlayableTrack track) {
    final list = List<PlayableTrack>.from(queue.value);
    final i = list.indexWhere((t) => t.id == track.id);
    if (i != -1) {
      list[i] = track;
      queue.add(list);
    }
    if (current.value?.id == track.id) current.add(track);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// The offline store: one cover per album, under [root].
class _Downloads extends DownloadService {
  _Downloads(this.root);
  final Directory root;
  final reads = <String>[];

  @override
  DownloadState build() => DownloadState(progress: {});

  String _coverOf(String trackId) =>
      '${root.path}/cover-${trackId.split('-').first}.jpg';

  @override
  Future<Uint8List?> readOfflineArtwork(String trackId) async {
    reads.add(trackId);
    final f = File(_coverOf(trackId));
    return f.existsSync() ? f.readAsBytesSync() : null;
  }

  @override
  Future<String?> offlineCoverPathFor(String trackId) async {
    final f = File(_coverOf(trackId));
    return f.existsSync() ? f.path : null;
  }
}

/// Track `<album>-<n>`, album `<album>`.
MediaEntity _song(String id) => MediaEntity(
  id: id,
  name: id,
  type: MediaItemType.song,
  albumId: id.split('-').first,
);

void main() {
  // The Mac's Dock menu is told of the player over a channel.
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late _Playback playback;
  late _Downloads downloads;
  late String server;

  setUp(() {
    root = Directory.systemTemp.createTempSync('flumael_offline_cover_');
    playback = _Playback();
    server = 'srv';
    downloads = _Downloads(root);
    for (final album in ['a', 'b', 'c']) {
      File('${root.path}/cover-$album.jpg').writeAsBytesSync([1, 2, 3]);
    }
  });
  tearDown(() {
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<ProviderContainer> make() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackServiceProvider.overrideWithValue(playback),
        ownServerIdProvider.overrideWith((ref) => server),
        ownMusicServiceProvider.overrideWithValue(NullMusicService()),
        downloadServiceProvider.overrideWith(() => downloads),
        ownTrackFactoryProvider.overrideWithValue(
          () async => PlayableTrackFactory(
            service: NullMusicService(),
            serverId: server,
            wifiQuality: AudioQuality.max,
            mobileQuality: AudioQuality.max,
            transcodingBitrate: TranscodingBitrate.kb256,
            transcodingCodec: AudioCodec.aac,
            isMobile: false,
            isDownloaded: (_) async => true,
            localPath: (id) async {
              final f = File('${root.path}/$id.mp3');
              if (!f.existsSync()) {
                f.writeAsBytesSync([0]);
                f.setLastModifiedSync(DateTime(2020));
              }
              return f.path;
            },
          ),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 80));

  test('an album of another server with the same id has its own', () async {
    final c = await make();
    final sub = c.listen(playerControllerProvider, (_, _) {});
    addTearDown(sub.close);
    c.listen(currentTrackProvider, (_, _) {});
    final player = c.read(playerControllerProvider.notifier);
    await player.playAlbum([_song('a-1')]);
    await settle();

    server = 'other';
    c.invalidate(ownServerIdProvider);
    File('${root.path}/cover-a.jpg').writeAsBytesSync([9]);
    await player.playAlbum([_song('a-2')]);
    await settle();
    expect(playback.queue.value.single.artworkBytes, [9]);
  });

  test('the queue build reads no cover', () async {
    final c = await make();
    final queue = await c.read(playerControllerProvider.notifier).buildQueue([
      _song('a-1'),
      _song('b-1'),
      _song('c-1'),
    ]);
    expect(downloads.reads, isEmpty);
    expect(queue.every((t) => t.artworkBytes == null), isTrue);
  });

  test('the playing and the next track get theirs, the rest wait', () async {
    final c = await make();
    final sub = c.listen(playerControllerProvider, (_, _) {});
    addTearDown(sub.close);
    c.listen(currentTrackProvider, (_, _) {});
    await c.read(playerControllerProvider.notifier).playAlbum([
      _song('a-1'),
      _song('b-1'),
      _song('c-1'),
    ]);
    await settle();

    final q = playback.queue.value;
    expect(q[0].artworkBytes, [1, 2, 3]);
    expect(q[0].artUri, Uri.file('${root.path}/cover-a.jpg'));
    expect(q[1].artworkBytes, [1, 2, 3], reason: 'the next one, gapless');
    expect(q[1].artUri, isNull, reason: 'artUri is for the one playing');
    expect(q[2].artworkBytes, isNull);
    expect(downloads.reads, unorderedEquals(['a-1', 'b-1']));
    expect(playback.current.value!.artUri, isNotNull);

    // The download that started playing is marked as just used.
    expect(
      File('${root.path}/a-1.mp3').lastModifiedSync().year,
      DateTime.now().year,
    );
    expect(File('${root.path}/c-1.mp3').lastModifiedSync().year, 2020);
    expect(c.read(songsInUseProvider).live, {
      for (final id in ['a-1', 'b-1', 'c-1']) (serverId: 'srv', itemId: id),
    }, reason: 'none of them may be let go');

    // Heard again, it is marked again.
    final first = File('${root.path}/a-1.mp3');
    playback.current.add(q[1]);
    await settle();
    first.setLastModifiedSync(DateTime(2020));
    playback.current.add(q[0]);
    await settle();
    expect(first.lastModifiedSync().year, DateTime.now().year);
  });

  test('the next of a song queued twice is the one after the copy that '
      'plays', () async {
    final c = await make();
    final sub = c.listen(playerControllerProvider, (_, _) {});
    addTearDown(sub.close);
    c.listen(currentTrackProvider, (_, _) {});
    final queue = await c.read(playerControllerProvider.notifier).buildQueue([
      _song('a-1'),
      _song('b-1'),
      _song('a-1'),
      _song('c-1'),
    ]);
    playback.queue.add(queue);
    playback.snapshot.add(const PlaybackSnapshot(queueIndex: 2));
    playback.current.add(queue[2]);
    await settle();
    expect(downloads.reads, unorderedEquals(['a-1', 'c-1']));
  });
}
