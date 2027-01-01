// What the player's widget tests stand on: a player that records what it is
// asked and shows what the test says, with no engine, server or library
// behind it.

import 'dart:async';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/providers/player_volume_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/providers/network_wait_provider.dart';
import 'package:flumael/player/providers/replaced_queue.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart'
    show
        EndFileError,
        MpvEndFileReason,
        Player,
        PlayerError,
        PlayerState,
        PlayerStream;
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_music_service.dart';

const playing = PlaybackSnapshot(
  playing: true,
  playWhenReady: true,
  processing: PlaybackProcessing.ready,
);
const paused = PlaybackSnapshot(processing: PlaybackProcessing.ready);
const buffering = PlaybackSnapshot(
  playWhenReady: true,
  processing: PlaybackProcessing.buffering,
);

/// An engine that only says how a song started.
class FakeEngine implements Player, PlayerStream {
  final _sound = StreamController<void>.broadcast();
  final _errors = StreamController<PlayerError>.broadcast();

  /// What was playing when it was asked, told first to who listens.
  bool wasPlaying = false;

  @override
  PlayerStream get stream => this;
  @override
  PlayerState state = const PlayerState();
  @override
  Stream<void> get seekCompleted => _sound.stream;
  @override
  Stream<bool> get playing => Stream.value(wasPlaying);
  @override
  Stream<PlayerError> get error => _errors.stream;

  /// What it makes of what it is given.
  late void Function() answer = begin;

  void begin() => _sound.add(null);

  /// A file that is not there, with [more] after it or not.
  void fail({bool more = false}) {
    _intent(true);
    _errors.add(
      const EndFileError(
        reason: MpvEndFileReason.error,
        code: -13,
        message: 'loading failed',
      ),
    );
    // As the player does: the error first.
    if (!more) _intent(false);
  }

  void _intent(bool on) => state = state.copyWith(
    playback: state.playback.copyWith(playWhenReady: on),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakePlayer extends PlayerController {
  FakePlayer(this.initial);

  final PlaybackSnapshot initial;

  /// What was asked, in order.
  final calls = <String>[];

  @override
  Stream<PlaybackSnapshot> build() => Stream.value(initial);

  /// What the engine reports next.
  void publish(PlaybackSnapshot next) => state = AsyncData(next);

  @override
  Future<void> moveQueueItem(int oldIndex, int newIndex) async =>
      calls.add('move $oldIndex $newIndex');
  @override
  Future<void> removeQueueItem(int index) async => calls.add('remove $index');
  @override
  Future<void> removeUpcoming(String id, {required int at}) async =>
      calls.add('remove $id at $at');
  @override
  Future<void> clearUpcoming() async => calls.add('clear');
  @override
  Future<void> playAllNext(
    List<MediaEntity> tracks, {
    bool own = false,
    String? after,
  }) async => calls.add(
    'next ${tracks.map((t) => t.id).join(',')}${after == null ? '' : ' after $after'}',
  );
  @override
  Future<void> addAllToQueue(
    List<MediaEntity> tracks, {
    bool own = false,
  }) async => calls.add('last ${tracks.map((t) => t.id).join(',')}');
  @override
  Future<void> removeAdded(List<String> itemIds, {String? after}) async =>
      calls.add('take back ${itemIds.join(',')} after $after');
  @override
  bool canRestoreQueue() => !_guest;
  bool _guest = false;
  void beGuest() => _guest = true;
  @override
  Future<void> restoreToQueue(
    List<PlayableTrack> tracks, {
    required int at,
    required String after,
  }) async => calls.add(
    'restore ${tracks.map((t) => t.id).join(',')} at $at after $after',
  );
  @override
  Future<void> putBackQueue(ReplacedQueue queue) async => calls.add('put back');
  @override
  Future<void> reloadDetails() async => calls.add('reload');
  @override
  Future<void> playAlbum(
    List<MediaEntity> tracks, {
    int? initialIndex,
    bool own = false,
    QueueSource? from,
    int? ask,
  }) async => calls.add('album ${tracks.map((t) => t.id).join(',')}');
  @override
  void skipToQueueItem(int index) => calls.add('skip $index');
  @override
  void skipToNext() => calls.add('next');
  @override
  void skipToPrevious() => calls.add('previous');
  @override
  void play() => calls.add('play');
  @override
  void pause() => calls.add('pause');
  @override
  void seek(Duration position) => calls.add('seek ${position.inSeconds}');
  @override
  void setVolume(double volume) {}
}

/// Only what the widgets read of the engine: the seek bar's "seek done"
/// signal.
class _Playback implements PlaybackService {
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  Stream<void> get seekCompletedStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<bool> get preparingNext => const Stream.empty();
  @override
  Stream<bool> get waitsForNetwork => const Stream.empty();
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Volume extends PlayerVolume {
  @override
  double build() => 0.5;
  @override
  void setVolume(double volume) => state = volume;
}

class QuietDownloads extends DownloadService {
  @override
  DownloadState build() => DownloadState(progress: {});
  @override
  Map<String, dynamic>? getDownloadInfo(String itemId) => null;

  @override
  Future<bool> isDownloaded(String itemId) async => false;
}

/// The server: its writes are recorded, and refused with [fail]. A
/// favourite waits for [answer].
class PlayerLibrary extends FakeMusicService {
  PlayerLibrary({this.fail = false});

  final bool fail;
  final favorites = <(String, bool)>[];
  final playlists = <(String, List<String>?)>[];
  final answer = Completer<void>();

  @override
  Future<void> toggleFavorite(String itemId, bool isFavorite) async {
    favorites.add((itemId, isFavorite));
    await answer.future;
    if (fail) throw Exception('server down');
  }

  @override
  Future<MediaEntity> createPlaylist(
    String name, {
    List<String>? itemIds,
  }) async {
    playlists.add((name, itemIds));
    if (fail) throw Exception('server down');
    return MediaEntity(id: 'pl1', name: name, type: MediaItemType.playlist);
  }

  @override
  Future<TrackDetails> fetchTrackDetails(String trackId) async =>
      const TrackDetails(codec: 'flac', container: 'flac');
}

PlayableTrack track(
  String id, {
  String? title,
  String artist = 'Artist',
  String album = 'Album',
  String albumId = 'al1',
  int seconds = 200,
  bool detailsLoaded = true,
  bool detailsFailed = false,
  String? lyrics,
  bool? favorite,
}) => PlayableTrack(
  track: MediaEntity(
    id: id,
    name: title ?? 'Song $id',
    type: MediaItemType.song,
    artist: artist,
    artistId: 'ar1',
    album: album,
    albumId: albumId,
    durationTicks: seconds * 10000000,
    isFavorite: favorite,
  ),
  mediaId: 'm$id',
  playSessionId: 'p',
  playbackSource: 'Streaming',
  lyrics: lyrics,
  detailsLoaded: detailsLoaded,
  detailsFailed: detailsFailed,
);

/// A value the test changes, as the stream a provider reads.
class Live<T> {
  Live(this._value);

  T _value;
  final _changes = StreamController<T>.broadcast();

  set value(T v) => _changes.add(_value = v);

  Stream<T> get stream async* {
    yield _value;
    yield* _changes.stream;
  }
}

/// One pumped player: what it was asked, and what it is told.
class PlayerHarness {
  PlayerHarness._(
    this.player,
    this.current,
    this.position,
    this.preparing,
    this.network,
    this.container,
  );

  final FakePlayer player;
  final Live<PlayableTrack?> current;
  final Live<Duration> position;

  /// The next track is being loaded ahead.
  final Live<bool> preparing;

  /// The engine waits for the network.
  final Live<bool> network;
  final ProviderContainer container;
}

/// A container with the fake player in it, and [overrides] on top.
Future<PlayerHarness> playerContainer(
  WidgetTester tester, {
  PlayableTrack? current,
  List<PlayableTrack>? queue,
  PlaybackSnapshot snapshot = paused,
  Duration position = const Duration(seconds: 50),
  PlayerLibrary? library,
  String? server,

  /// In the place of the plain ones.
  FakePlayer? player,
  PlaybackService? playback,
  List<Override> overrides = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final asked = player ?? FakePlayer(snapshot);
  final track = Live<PlayableTrack?>(current);
  final at = Live(position);
  final preparing = Live(false);
  final network = Live(false);
  final service = library ?? PlayerLibrary();
  final entries = queue ?? [?current];
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      playbackServiceProvider.overrideWithValue(playback ?? _Playback()),
      playerControllerProvider.overrideWith(() => asked),
      currentTrackProvider.overrideWith((ref) => track.stream),
      playerQueueProvider.overrideWith((ref) => Stream.value(entries)),
      playerPositionProvider.overrideWith((ref) => at.stream),
      preparingNextProvider.overrideWith((ref) => preparing.stream),
      waitsForNetworkProvider.overrideWith((ref) => network.stream),
      playerVolumeProvider.overrideWith(_Volume.new),
      engineStatsProvider.overrideWithValue(const {}),
      coverColorProvider.overrideWith((ref, artwork) => null),
      currentServerIdProvider.overrideWithValue(server),
      ownServerIdProvider.overrideWithValue(server),
      musicServiceProvider.overrideWithValue(service),
      catalogueServiceProvider.overrideWithValue(service),
      ownMusicServiceProvider.overrideWithValue(service),
      downloadServiceProvider.overrideWith(QuietDownloads.new),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  return PlayerHarness._(asked, track, at, preparing, network, container);
}

void setWindow(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// [child] in the app's theme, with the fake player behind it.
Future<PlayerHarness> pumpPlayer(
  WidgetTester tester,
  Widget child, {
  PlayableTrack? current,
  List<PlayableTrack>? queue,
  PlaybackSnapshot snapshot = paused,
  Duration position = const Duration(seconds: 50),
  PlayerLibrary? library,
  String? server,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool reduceMotion = false,
  FakePlayer? player,
  PlaybackService? playback,
  Locale locale = const Locale('en'),
  List<Override> overrides = const [],
}) async {
  setWindow(tester, size, textScale: textScale);
  final h = await playerContainer(
    tester,
    current: current,
    queue: queue,
    snapshot: snapshot,
    overrides: overrides,
    position: position,
    library: library,
    server: server,
    player: player,
    playback: playback,
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: h.container,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return h;
}

/// Takes the player away and lets its timers (tooltips, the seek bar's
/// settle) run out.
Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 4));
}
