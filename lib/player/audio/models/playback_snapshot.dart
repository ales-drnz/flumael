import 'package:flumael/player/audio/models/track_repeat_mode.dart';

/// Coarse playback lifecycle: only the states the UI distinguishes.
enum PlaybackProcessing { idle, buffering, ready, completed }

/// Immutable snapshot of playback *control* state.
///
/// Playback position is deliberately excluded: it ticks many times per
/// second and is consumed through the dedicated position stream, so keeping
/// it out of this object lets widgets that only care about play/pause,
/// shuffle, repeat, etc. rebuild solely when those change.
class PlaybackSnapshot {
  /// Whether sound is coming out. False during a seek, while buffering and
  /// while waiting for the network.
  final bool playing;

  /// Whether playback is wanted: what a play/pause button shows and turns.
  final bool playWhenReady;
  final PlaybackProcessing processing;
  final TrackRepeatMode repeatMode;
  final bool shuffle;
  final double speed;
  final int queueIndex;
  final bool hasNext;
  final bool hasPrevious;

  const PlaybackSnapshot({
    this.playing = false,
    this.playWhenReady = false,
    this.processing = PlaybackProcessing.idle,
    this.repeatMode = TrackRepeatMode.off,
    this.shuffle = false,
    this.speed = 1.0,
    this.queueIndex = 0,
    this.hasNext = false,
    this.hasPrevious = false,
  });

  PlaybackSnapshot copyWith({
    bool? playing,
    bool? playWhenReady,
    PlaybackProcessing? processing,
    TrackRepeatMode? repeatMode,
    bool? shuffle,
    double? speed,
    int? queueIndex,
    bool? hasNext,
    bool? hasPrevious,
  }) => PlaybackSnapshot(
    playing: playing ?? this.playing,
    playWhenReady: playWhenReady ?? this.playWhenReady,
    processing: processing ?? this.processing,
    repeatMode: repeatMode ?? this.repeatMode,
    shuffle: shuffle ?? this.shuffle,
    speed: speed ?? this.speed,
    queueIndex: queueIndex ?? this.queueIndex,
    hasNext: hasNext ?? this.hasNext,
    hasPrevious: hasPrevious ?? this.hasPrevious,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlaybackSnapshot &&
          other.playing == playing &&
          other.playWhenReady == playWhenReady &&
          other.processing == processing &&
          other.repeatMode == repeatMode &&
          other.shuffle == shuffle &&
          other.speed == speed &&
          other.queueIndex == queueIndex &&
          other.hasNext == hasNext &&
          other.hasPrevious == hasPrevious;

  @override
  int get hashCode => Object.hash(
    playing,
    playWhenReady,
    processing,
    repeatMode,
    shuffle,
    speed,
    queueIndex,
    hasNext,
    hasPrevious,
  );
}
