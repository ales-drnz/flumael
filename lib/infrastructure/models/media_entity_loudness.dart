import 'package:flumael/infrastructure/models/media_entity.dart';

/// The server's loudness analysis on a track — `trackGain`, `albumGain`,
/// `trackPeak`, `albumPeak` — which mpv applies as `replaygain-fallback`
/// to a file without ReplayGain tags of its own (a transcode drops them).
extension MediaEntityLoudness on MediaEntity {
  /// Whether the server's analysis is on this entity: a gain, track or
  /// album (a peak alone is no use).
  bool get hasServerLoudness => trackGain != null || albumGain != null;

  /// This entity with [source]'s gains and peaks, when it has no gain of
  /// its own — itself when [source] is null or carries none.
  MediaEntity withLoudnessOf(MediaEntity? source) {
    if (source == null || !source.hasServerLoudness || hasServerLoudness) {
      return this;
    }
    return copyWith(
      trackGain: source.trackGain,
      albumGain: source.albumGain,
      trackPeak: trackPeak ?? source.trackPeak,
      albumPeak: albumPeak ?? source.albumPeak,
    );
  }
}
