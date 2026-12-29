import 'dart:math';
import 'package:flumael/player/models/listening_situation.dart';
import 'package:flumael/player/models/playback_enums.dart';

class PlaybackSettings {
  // Streaming & Quality
  final AudioQuality wifiQuality;
  final AudioQuality mobileQuality;
  final AudioQuality downloadQuality;
  final AudioCodec transcodingCodec;
  final TranscodingBitrate transcodingBitrate;
  final TranscodingContainer transcodingContainer;

  // Audio Processing
  final double playbackRate;

  /// The pitch, from -12 to 12.
  final int playbackSemitones;

  double get playbackPitch => pow(2.0, playbackSemitones / 12.0).toDouble();

  // Loudness
  final ReplayGainMode replaygainMode;
  final double replaygainPreamp;
  final double replaygainFallback;
  final bool replaygainClip;

  // Output & Device
  final bool audioExclusive;
  final AudioOutputSampleRate audioOutputSampleRate;
  final String audioDevice;

  /// How the user is listening: what the filters and the EQ below are for.
  final ListeningSituation situation;

  // Filters & EQ
  final String eqProfileId; // Profile name or enum name
  final List<double> eqGains;
  final bool eqEnabled;
  final bool monoEnabled;
  final bool loudnormEnabled;
  final bool drcEnabled;
  final List<String> eqProfileIds;
  final List<String> customEqProfiles;
  final bool crossfeedEnabled;
  final bool extraStereoEnabled;
  final double extraStereoAmount;
  final bool crystalizerEnabled;
  final double crystalizerIntensity;
  final double drcThreshold;
  final double drcRatio;
  final int drcAttack;
  final int drcRelease;
  final double loudnormIntegratedLoudness;
  final double loudnormTruePeak;
  final double loudnormLRA;

  PlaybackSettings({
    required this.wifiQuality,
    required this.mobileQuality,
    required this.downloadQuality,
    required this.transcodingCodec,
    required this.transcodingBitrate,
    required this.transcodingContainer,
    required this.playbackRate,
    required this.playbackSemitones,
    required this.replaygainMode,
    required this.replaygainPreamp,
    required this.replaygainFallback,
    required this.replaygainClip,
    required this.audioExclusive,
    required this.audioOutputSampleRate,
    required this.audioDevice,
    required this.situation,
    required this.eqProfileId,
    required this.eqGains,
    required this.eqEnabled,
    required this.monoEnabled,
    required this.loudnormEnabled,
    required this.drcEnabled,
    required this.eqProfileIds,
    required this.customEqProfiles,
    required this.crossfeedEnabled,
    required this.extraStereoEnabled,
    required this.extraStereoAmount,
    required this.crystalizerEnabled,
    required this.crystalizerIntensity,
    required this.drcThreshold,
    required this.drcRatio,
    required this.drcAttack,
    required this.drcRelease,
    required this.loudnormIntegratedLoudness,
    required this.loudnormTruePeak,
    required this.loudnormLRA,
  });

  PlaybackSettings copyWith({
    AudioQuality? wifiQuality,
    AudioQuality? mobileQuality,
    AudioQuality? downloadQuality,
    AudioCodec? transcodingCodec,
    TranscodingBitrate? transcodingBitrate,
    TranscodingContainer? transcodingContainer,
    double? playbackRate,
    int? playbackSemitones,
    ReplayGainMode? replaygainMode,
    double? replaygainPreamp,
    double? replaygainFallback,
    bool? replaygainClip,
    bool? audioExclusive,
    AudioOutputSampleRate? audioOutputSampleRate,
    String? audioDevice,
    ListeningSituation? situation,
    String? eqProfileId,
    List<double>? eqGains,
    bool? eqEnabled,
    bool? monoEnabled,
    bool? loudnormEnabled,
    bool? drcEnabled,
    List<String>? eqProfileIds,
    List<String>? customEqProfiles,
    bool? crossfeedEnabled,
    bool? extraStereoEnabled,
    double? extraStereoAmount,
    bool? crystalizerEnabled,
    double? crystalizerIntensity,
    double? drcThreshold,
    double? drcRatio,
    int? drcAttack,
    int? drcRelease,
    double? loudnormIntegratedLoudness,
    double? loudnormTruePeak,
    double? loudnormLRA,
  }) {
    return PlaybackSettings(
      wifiQuality: wifiQuality ?? this.wifiQuality,
      mobileQuality: mobileQuality ?? this.mobileQuality,
      downloadQuality: downloadQuality ?? this.downloadQuality,
      transcodingCodec: transcodingCodec ?? this.transcodingCodec,
      transcodingBitrate: transcodingBitrate ?? this.transcodingBitrate,
      transcodingContainer: transcodingContainer ?? this.transcodingContainer,
      playbackRate: playbackRate ?? this.playbackRate,
      playbackSemitones: playbackSemitones ?? this.playbackSemitones,
      replaygainMode: replaygainMode ?? this.replaygainMode,
      replaygainPreamp: replaygainPreamp ?? this.replaygainPreamp,
      replaygainFallback: replaygainFallback ?? this.replaygainFallback,
      replaygainClip: replaygainClip ?? this.replaygainClip,
      audioExclusive: audioExclusive ?? this.audioExclusive,
      audioOutputSampleRate:
          audioOutputSampleRate ?? this.audioOutputSampleRate,
      audioDevice: audioDevice ?? this.audioDevice,
      situation: situation ?? this.situation,
      eqProfileId: eqProfileId ?? this.eqProfileId,
      eqGains: eqGains ?? this.eqGains,
      eqEnabled: eqEnabled ?? this.eqEnabled,
      monoEnabled: monoEnabled ?? this.monoEnabled,
      loudnormEnabled: loudnormEnabled ?? this.loudnormEnabled,
      drcEnabled: drcEnabled ?? this.drcEnabled,
      eqProfileIds: eqProfileIds ?? this.eqProfileIds,
      customEqProfiles: customEqProfiles ?? this.customEqProfiles,
      crossfeedEnabled: crossfeedEnabled ?? this.crossfeedEnabled,
      extraStereoEnabled: extraStereoEnabled ?? this.extraStereoEnabled,
      extraStereoAmount: extraStereoAmount ?? this.extraStereoAmount,
      crystalizerEnabled: crystalizerEnabled ?? this.crystalizerEnabled,
      crystalizerIntensity: crystalizerIntensity ?? this.crystalizerIntensity,
      drcThreshold: drcThreshold ?? this.drcThreshold,
      drcRatio: drcRatio ?? this.drcRatio,
      drcAttack: drcAttack ?? this.drcAttack,
      drcRelease: drcRelease ?? this.drcRelease,
      loudnormIntegratedLoudness:
          loudnormIntegratedLoudness ?? this.loudnormIntegratedLoudness,
      loudnormTruePeak: loudnormTruePeak ?? this.loudnormTruePeak,
      loudnormLRA: loudnormLRA ?? this.loudnormLRA,
    );
  }

  // The name of the EQ profile in use.
  String get activeEqLabel {
    try {
      return EqualizerProfile.values
          .firstWhere((e) => e.name == eqProfileId)
          .label;
    } catch (_) {
      return eqProfileId;
    }
  }

  // The factory gains of the EQ profile in use.
  List<double> get factoryGains {
    try {
      return EqualizerProfile.values
          .firstWhere((e) => e.name == eqProfileId)
          .gains;
    } catch (_) {
      return List.filled(10, 0.0);
    }
  }
}
