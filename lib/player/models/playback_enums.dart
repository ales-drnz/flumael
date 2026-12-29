// The playback enums used by PlaybackSettings and the audio pipeline.

import 'dart:math' as math;

/// How good what the server sends is: at most [bitrate], or the file as it is.
enum AudioQuality {
  kb128('128 kbps', 128000),
  kb160('160 kbps', 160000),
  kb192('192 kbps', 192000),
  kb256('256 kbps', 256000),
  kb320('320 kbps', 320000),
  mb1('1 Mbps', 1000000),
  mb2('2 Mbps', 2000000),
  max('Maximum', null);

  final String label;
  final int? bitrate;
  const AudioQuality(this.label, this.bitrate);

  /// The steps to choose from. The others were steps once, and only show where
  /// they were chosen then.
  static const offered = [kb128, kb192, kb256, kb320, max];

  /// The most a lossy codec is asked for: MP3 goes no further.
  static const int _mostLossy = 320000;

  /// A file's average can be a little over the bitrate it was made at.
  static const double _slack = 1.02;

  /// Whether a file of [fileBitrate] is converted rather than sent as it is.
  bool converts(int? fileBitrate) {
    final most = bitrate;
    return most != null && fileBitrate != null && fileBitrate > most * _slack;
  }

  /// The bitrate asked of the server for a file of [fileBitrate], or null for
  /// the file as it is. [ceiling] can only make it lower.
  int? bitrateFor(int? fileBitrate, TranscodingBitrate ceiling) =>
      converts(fileBitrate)
      ? [bitrate!, _mostLossy, ?ceiling.bitrate].reduce(math.min)
      : null;
}

/// The most a conversion may have, whatever the quality; [auto] follows it.
enum TranscodingBitrate {
  auto('Auto', null),
  kb64('64 kbps', 64000),
  kb96('96 kbps', 96000),
  kb128('128 kbps', 128000),
  kb160('160 kbps', 160000),
  kb192('192 kbps', 192000),
  kb256('256 kbps', 256000);

  final String label;
  final int? bitrate;
  const TranscodingBitrate(this.label, this.bitrate);
}

enum AudioCodec {
  aac('AAC', 'aac'),
  mp3('MP3', 'mp3'),
  opus('OPUS', 'opus');

  final String label;
  final String value;
  const AudioCodec(this.label, this.value);
}

/// Streaming container and protocol the Plex transcoder should target.
///
/// Plex's /transcode/universal endpoint supports both. The choice affects the
/// URL suffix (`start.mpd` or `start.m3u8`), the segment format FFmpeg demuxes
/// (fMP4 or MPEG-TS) and the FFmpeg code path that carries the playback
/// (`dashdec.c` or `hls.c`). HLS uses FFmpeg's built-in `http_persistent`, so
/// TCP connections are reused between segments; DASH needs the keep-alive patch
/// in our libmpv build for the same. The default is `dash`; `hls` is there so
/// that a problem on one path does not block the other.
enum TranscodingContainer {
  dash('DASH', 'dash'),
  hls('HLS', 'hls');

  final String label;
  final String value;
  const TranscodingContainer(this.label, this.value);
}

enum ReplayGainMode {
  none('no'),
  track('track'),
  album('album'),

  /// Album gain while an album plays in order, track gain otherwise (shuffle, a
  /// mix, a playlist). Not an mpv value: the engine resolves it per track
  /// (`effectiveReplayGain`).
  auto('auto');

  final String value;
  const ReplayGainMode(this.value);
}

enum EqualizerProfile {
  flat('Flat', [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
  rock('Rock', [4.5, 3.5, 2.0, 1.0, 0.0, 0.0, 1.0, 2.0, 3.5, 4.5]),
  pop('Pop', [-1.5, 0.0, 2.0, 3.5, 4.5, 4.5, 2.0, 1.0, 0.0, -1.5]),
  jazz('Jazz', [3.5, 2.5, 1.0, 2.0, -1.5, -1.5, 0.0, 1.5, 2.5, 3.5]),
  classical('Classical', [4.5, 3.5, 3.0, 1.5, 0.0, 0.0, 0.0, 1.5, 3.0, 3.5]),
  dance('Dance', [5.5, 4.5, 3.5, 2.5, 1.0, 0.0, 1.5, 3.0, 4.5, 5.5]);

  final String label;
  final List<double> gains;
  const EqualizerProfile(this.label, this.gains);
}

/// Output sample rate sent to mpv via --audio-samplerate. Ordered from highest
/// to lowest quality.
enum AudioOutputSampleRate {
  auto('auto'),
  hz384000('384000'),
  hz192000('192000'),
  hz176400('176400'),
  hz96000('96000'),
  hz88200('88200'),
  hz48000('48000'),
  hz44100('44100');

  /// mpv property value; 'auto' = no resampling (use the source's rate).
  final String value;
  const AudioOutputSampleRate(this.value);
}
