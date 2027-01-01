import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/providers/player_volume_provider.dart';
import 'package:flumael/player/audio/providers/spectrum_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:mpv_audio_kit/mpv_audio_kit.dart' show Device;

import '../../tool/showcase/showcase.dart';
import 'showcase_library.dart';

/// A value and the stream of its changes, delivered at once.
class _Live<T> {
  _Live(this.value);

  T value;
  final _changes = StreamController<T>.broadcast(sync: true);

  void set(T next) => _changes.add(value = next);

  Stream<T> follow() async* {
    yield value;
    yield* _changes.stream;
  }
}

/// The player behind the showcase: no engine and no sound. A queue, a
/// playhead that moves with the scene's frames ([advance]) and a spectrum
/// made up from it; the app's own buttons and rows drive it.
class ShowcasePlayer {
  ShowcasePlayer(
    List<MediaEntity> tracks, {
    int index = 0,
    Duration at = const Duration(seconds: 42),
    bool playing = true,
    Duration sungFrom = lyricsStart,
  }) : _playhead = at,
       _lyrics = showcaseLyrics(sungFrom),
       _queue = _Live([
         for (final t in tracks) _playable(t, showcaseLyrics(sungFrom)),
       ]),
       _position = _Live(at),
       _snapshot = _Live(
         PlaybackSnapshot(
           playing: playing,
           playWhenReady: playing,
           processing: PlaybackProcessing.ready,
           queueIndex: index,
           hasNext: true,
           hasPrevious: true,
         ),
       ) {
    _current = _Live(_queue.value.elementAtOrNull(index));
  }

  /// The lyrics of every song: a scene that plays one from its start brings
  /// the first line nearer.
  final String _lyrics;
  Duration _playhead;
  Duration _sinceUpdate = Duration.zero;
  final _Live<List<PlayableTrack>> _queue;
  final _Live<Duration> _position;
  final _Live<PlaybackSnapshot> _snapshot;
  late final _Live<PlayableTrack?> _current;
  final _bands = StreamController<Float32List>.broadcast(sync: true);

  static PlayableTrack _playable(MediaEntity t, String lyrics) => PlayableTrack(
    track: t,
    mediaId: 'showcase/${t.id}',
    playSessionId: t.id,
    playbackSource: 'Streaming',
    serverId: showcaseServer.id,
    lyrics: lyrics,
    detailsLoaded: true,
  );

  MediaEntity? get track => _current.value?.track;

  /// Moves the playhead by [step], telling the app on the render's own
  /// rate (`showcaseUpdateHz`).
  void advance(Duration step) {
    if (!_snapshot.value.playing) return;
    _playhead += step;
    _sinceUpdate += step;
    final hz = showcaseUpdateHz;
    if (hz != null && _sinceUpdate.inMicroseconds < 1e6 / hz - 1) return;
    _sinceUpdate = Duration.zero;
    _position.set(_playhead);
    _bands.add(_spectrum(_playhead.inMicroseconds / 1e6));
  }

  static Float32List _spectrum(double t) => Float32List.fromList([
    for (var i = 0; i < 64; i++)
      (.25 +
              .5 *
                  math.pow(math.sin(t * (2.1 + i % 5 * .7) + i * .8), 2) *
                  (1 - i / 90))
          .clamp(0.0, 1.0),
  ]);

  void playList(List<MediaEntity> tracks, int index) {
    _queue.set([for (final t in tracks) _playable(t, _lyrics)]);
    jump(index, playing: true);
  }

  void jump(int index, {bool? playing}) {
    if (index < 0 || index >= _queue.value.length) return;
    _playhead = Duration.zero;
    _position.set(Duration.zero);
    _snapshot.set(
      _snapshot.value.copyWith(
        queueIndex: index,
        playing: playing,
        playWhenReady: playing,
      ),
    );
    _current.set(_queue.value[index]);
  }

  void seek(Duration to) {
    _playhead = to;
    _position.set(to);
  }

  void setPlaying(bool on) =>
      _snapshot.set(_snapshot.value.copyWith(playing: on, playWhenReady: on));

  /// [to] is mpv's own target, counted before the entry is taken out.
  void move(int from, int to) {
    final list = [..._queue.value];
    final entry = list.removeAt(from);
    list.insert(to > from ? to - 1 : to, entry);
    _queue.set(list);
  }

  List<Override> get overrides => [
    playbackServiceProvider.overrideWithValue(_NoEngine()),
    currentTrackProvider.overrideWith((ref) => _current.follow()),
    playerQueueProvider.overrideWith((ref) => _queue.follow()),
    playerPositionProvider.overrideWith((ref) => _position.follow()),
    engineStatsProvider.overrideWithValue(const {
      'codec': 'flac',
      'samplerate': '96000',
      'outSamplerate': '96000',
      'channels': '2',
      'outChannels': '2',
      'format': 's32',
      'outFormat': 's32',
    }),
    spectrumBandsProvider.overrideWith((ref) => _bands.stream),
    playerControllerProvider.overrideWith(() => _Controller(this)),
    playerVolumeProvider.overrideWith(_Volume.new),
  ];
}

class _Controller extends PlayerController {
  _Controller(this._player);

  final ShowcasePlayer _player;

  @override
  Stream<PlaybackSnapshot> build() => _player._snapshot.follow();

  @override
  Future<void> playAlbum(
    List<MediaEntity> tracks, {
    int? initialIndex,
    bool own = false,
    QueueSource? from,
    int? ask,
  }) async {
    ref.read(queueSourceProvider.notifier).set(from?.on(showcaseServer.id));
    _player.playList(tracks, initialIndex ?? 0);
  }

  @override
  void play() => _player.setPlaying(true);
  @override
  void pause() => _player.setPlaying(false);
  @override
  void seek(Duration position) => _player.seek(position);
  @override
  void skipToNext() => _player.jump(_player._snapshot.value.queueIndex + 1);
  @override
  void skipToPrevious() => _player.jump(_player._snapshot.value.queueIndex - 1);
  @override
  void skipToQueueItem(int index) => _player.jump(index);
  @override
  Future<void> moveQueueItem(int oldIndex, int newIndex) async =>
      _player.move(oldIndex, newIndex);
  @override
  void setVolume(double volume) {}
}

class _Volume extends PlayerVolume {
  @override
  double build() => 0.7;
}

class _NoEngine implements PlaybackService {
  @override
  final queue = ValueStream<List<PlayableTrack>>(const []);
  @override
  Future<void> updateSettings(Map<String, dynamic> extras) async {}
  @override
  Stream<void> get seekCompletedStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<bool> get preparingNext => const Stream.empty();
  @override
  Stream<List<Device>> get audioDevices => const Stream.empty();
  @override
  ValueListenable<String?> get missingDevice => ValueNotifier(null);
  @override
  Stream<bool> get gaveUpOnNetwork => const Stream.empty();
  @override
  Stream<int> get couldNotPlay => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
