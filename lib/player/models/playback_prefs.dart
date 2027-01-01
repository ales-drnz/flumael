import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/player/models/listening_situation.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/models/playback_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the playback settings live in SharedPreferences: the one list of their
/// keys. The audio engine reads them at start-up and the settings controller
/// writes them.
abstract final class PlaybackPrefs {
  static const wifi = 'playback_wifi_quality';
  static const mobile = 'playback_mobile_quality';
  static const download = 'playback_download_quality';
  static const codec = 'playback_transcoding_codec';
  static const rate = 'playback_rate';
  static const semitones = 'playback_semitones';

  /// Octaves of pitch, from when they were apart from the semitones.
  static const octaveBefore = 'playback_octave';
  static const transcodingBitrate = 'playback_transcoding_bitrate';
  static const transcodingContainer =
      MusicServiceController.transcodingContainerKey;
  static const replaygain = 'playback_replaygain_mode';
  static const audioExclusive = 'playback_audio_exclusive';
  static const replaygainPreamp = 'playback_replaygain_preamp';
  static const replaygainFallback = 'playback_replaygain_fallback';

  /// Not the first name it had: under that one the default was yes, and was
  /// saved with every change of situation.
  static const replaygainClip = 'playback_replaygain_allow_clip';
  static const audioOutputSampleRate = 'playback_audio_output_samplerate';
  static const audioDevice = 'playback_audio_device';
  static const eqProfile = 'playback_eq_profile';
  static const eqEnabled = 'playback_eq_enabled';
  static const monoEnabled = 'playback_mono_enabled';
  static const loudnormEnabled = 'playback_loudnorm_enabled';
  static const drcEnabled = 'playback_drc_enabled';
  static const customEqProfiles = 'playback_custom_eq_profiles';
  static const eqProfilesOrder = 'playback_eq_profiles_order';
  static const crossfeedEnabled = 'playback_crossfeed_enabled';
  static const extraStereoEnabled = 'playback_extrastereo_enabled';
  static const extraStereoAmount = 'playback_extrastereo_amount';
  static const crystalizerEnabled = 'playback_crystalizer_enabled';
  static const crystalizerIntensity = 'playback_crystalizer_intensity';
  static const drcThreshold = 'playback_drc_threshold';
  static const drcRatio = 'playback_drc_ratio';
  static const drcAttack = 'playback_drc_attack';
  static const drcRelease = 'playback_drc_release';
  static const loudnormI = 'playback_loudnorm_i';
  static const loudnormTP = 'playback_loudnorm_tp';
  static const loudnormLRA = 'playback_loudnorm_lra';

  /// Whether similar music goes on after the queue.
  static const similarMusic = 'playback_similar_music';

  /// How the user is listening (`ListeningSituation.name`).
  static const situation = 'playback_situation';

  /// The sound [situation] was left with, as JSON ([soundOf]).
  static String situationSound(ListeningSituation situation) =>
      'playback_situation_${situation.name}';

  /// The gains saved for EQ profile [profileId].
  static String eqGains(String profileId) => 'playback_eq_gains_$profileId';

  /// Where the player's own volume slider is (desktop; 0–1).
  static const volume = 'player_volume_level';

  /// The same, as it was saved before `engineVolumeOf`.
  static const volumeBeforeCurve = 'player_volume';

  /// A gain in dB over that slider, from when there was one.
  static const volumeGainBefore = 'playback_volume_gain';
}

/// The factory gains of EQ profile [profileId] (flat for a custom one).
List<double> factoryEqGains(String profileId) {
  try {
    return List.from(
      EqualizerProfile.values.firstWhere((e) => e.name == profileId).gains,
    );
  } catch (_) {
    return List.filled(10, 0.0);
  }
}

/// The sound that each `ListeningSituation` keeps for itself, by its key, as it
/// is where nothing was set.
const Map<String, Object> soundDefaults = {
  PlaybackPrefs.replaygain: 'none',
  PlaybackPrefs.replaygainPreamp: 0.0,
  PlaybackPrefs.replaygainFallback: 0.0,
  PlaybackPrefs.replaygainClip: false,
  PlaybackPrefs.eqEnabled: false,
  PlaybackPrefs.eqProfile: 'flat',
  PlaybackPrefs.monoEnabled: false,
  PlaybackPrefs.crossfeedEnabled: false,
  PlaybackPrefs.extraStereoEnabled: false,
  PlaybackPrefs.extraStereoAmount: 2.0,
  PlaybackPrefs.crystalizerEnabled: false,
  PlaybackPrefs.crystalizerIntensity: 2.0,
  PlaybackPrefs.drcEnabled: false,
  PlaybackPrefs.drcThreshold: -20.0,
  PlaybackPrefs.drcRatio: 4.0,
  PlaybackPrefs.drcAttack: 20,
  PlaybackPrefs.drcRelease: 250,
  PlaybackPrefs.loudnormEnabled: false,
  PlaybackPrefs.loudnormI: -16.0,
  PlaybackPrefs.loudnormTP: -1.5,
  PlaybackPrefs.loudnormLRA: 11.0,
};

/// What [settings] has for each key of [soundDefaults].
Map<String, Object> soundOf(PlaybackSettings settings) => {
  PlaybackPrefs.replaygain: settings.replaygainMode.name,
  PlaybackPrefs.replaygainPreamp: settings.replaygainPreamp,
  PlaybackPrefs.replaygainFallback: settings.replaygainFallback,
  PlaybackPrefs.replaygainClip: settings.replaygainClip,
  PlaybackPrefs.eqEnabled: settings.eqEnabled,
  PlaybackPrefs.eqProfile: settings.eqProfileId,
  PlaybackPrefs.monoEnabled: settings.monoEnabled,
  PlaybackPrefs.crossfeedEnabled: settings.crossfeedEnabled,
  PlaybackPrefs.extraStereoEnabled: settings.extraStereoEnabled,
  PlaybackPrefs.extraStereoAmount: settings.extraStereoAmount,
  PlaybackPrefs.crystalizerEnabled: settings.crystalizerEnabled,
  PlaybackPrefs.crystalizerIntensity: settings.crystalizerIntensity,
  PlaybackPrefs.drcEnabled: settings.drcEnabled,
  PlaybackPrefs.drcThreshold: settings.drcThreshold,
  PlaybackPrefs.drcRatio: settings.drcRatio,
  PlaybackPrefs.drcAttack: settings.drcAttack,
  PlaybackPrefs.drcRelease: settings.drcRelease,
  PlaybackPrefs.loudnormEnabled: settings.loudnormEnabled,
  PlaybackPrefs.loudnormI: settings.loudnormIntegratedLoudness,
  PlaybackPrefs.loudnormTP: settings.loudnormTruePeak,
  PlaybackPrefs.loudnormLRA: settings.loudnormLRA,
};

/// Whether [effect] is on in [settings].
bool effectOn(PlaybackSettings settings, SoundEffect effect) =>
    switch (effect) {
      SoundEffect.sameVolume => settings.replaygainMode != ReplayGainMode.none,
      SoundEffect.headphones => settings.crossfeedEnabled,
      SoundEffect.night => settings.drcEnabled,
      SoundEffect.steady => settings.loudnormEnabled,
      SoundEffect.stereo => settings.extraStereoEnabled,
      SoundEffect.detail => settings.crystalizerEnabled,
      SoundEffect.mono => settings.monoEnabled,
    };

/// The pitch stored in [prefs], octaves of before included.
int savedSemitones(SharedPreferences prefs) =>
    ((prefs.getInt(PlaybackPrefs.octaveBefore) ?? 0) * 12 +
            (prefs.getInt(PlaybackPrefs.semitones) ?? 0))
        .clamp(-12, 12);

/// The playback settings as stored in [prefs].
PlaybackSettings loadPlaybackSettings(SharedPreferences prefs) {
  T sound<T extends Object>(String key) =>
      (prefs.get(key) ?? soundDefaults[key]!) as T;

  final String currentProfileId = sound(PlaybackPrefs.eqProfile);
  final customProfiles =
      prefs.getStringList(PlaybackPrefs.customEqProfiles) ?? [];

  // The saved order of the profiles, or the factory ones followed by the
  // user's.
  final savedOrder = prefs.getStringList(PlaybackPrefs.eqProfilesOrder);
  final List<String> profileIds;
  if (savedOrder != null) {
    // Include any profile the saved order lacks (a new factory one) and leave
    // out the deleted ones.
    final factoryNames = EqualizerProfile.values.map((e) => e.name).toList();
    final allAvailable = {...factoryNames, ...customProfiles};

    profileIds = [
      ...savedOrder.where((id) => allAvailable.contains(id)),
      ...allAvailable.where((id) => !savedOrder.contains(id)),
    ];
  } else {
    profileIds = [
      ...EqualizerProfile.values.map((e) => e.name),
      ...customProfiles,
    ];
  }

  final List<double> activeGains =
      prefs
          .getStringList(PlaybackPrefs.eqGains(currentProfileId))
          ?.map((e) => double.tryParse(e) ?? 0.0)
          .toList() ??
      factoryEqGains(currentProfileId);

  final settings = PlaybackSettings(
    situation: ListeningSituation.asRecorded,
    wifiQuality: AudioQuality.values.firstWhere(
      (e) => e.name == prefs.getString(PlaybackPrefs.wifi),
      orElse: () => AudioQuality.max,
    ),
    mobileQuality: AudioQuality.values.firstWhere(
      (e) => e.name == prefs.getString(PlaybackPrefs.mobile),
      orElse: () => AudioQuality.kb320,
    ),
    downloadQuality: AudioQuality.values.firstWhere(
      (e) => e.name == prefs.getString(PlaybackPrefs.download),
      orElse: () => AudioQuality.max,
    ),
    transcodingCodec: AudioCodec.values.firstWhere(
      (e) => e.name == prefs.getString(PlaybackPrefs.codec),
      orElse: () => AudioCodec.aac,
    ),
    transcodingBitrate: TranscodingBitrate.values.firstWhere(
      (e) => e.name == prefs.getString(PlaybackPrefs.transcodingBitrate),
      orElse: () => TranscodingBitrate.auto,
    ),
    transcodingContainer: TranscodingContainer.values.firstWhere(
      (e) => e.name == prefs.getString(PlaybackPrefs.transcodingContainer),
      orElse: () => TranscodingContainer.dash,
    ),
    playbackRate: prefs.getDouble(PlaybackPrefs.rate) ?? 1.0,
    playbackSemitones: savedSemitones(prefs),
    // Both on, as they could be once: the steady one does the other's work.
    replaygainMode: sound<bool>(PlaybackPrefs.loudnormEnabled)
        ? ReplayGainMode.none
        : ReplayGainMode.values.firstWhere(
            (e) => e.name == prefs.getString(PlaybackPrefs.replaygain),
            orElse: () => ReplayGainMode.none,
          ),
    replaygainFallback: sound(PlaybackPrefs.replaygainFallback),
    replaygainClip: sound(PlaybackPrefs.replaygainClip),
    replaygainPreamp: sound<double>(
      PlaybackPrefs.replaygainPreamp,
    ).clamp(-15.0, 15.0),
    audioExclusive: prefs.getBool(PlaybackPrefs.audioExclusive) ?? false,
    audioOutputSampleRate: AudioOutputSampleRate.values.firstWhere(
      (e) => e.name == prefs.getString(PlaybackPrefs.audioOutputSampleRate),
      orElse: () => AudioOutputSampleRate.auto,
    ),
    audioDevice: prefs.getString(PlaybackPrefs.audioDevice) ?? 'auto',
    eqProfileId: currentProfileId,
    eqGains: activeGains,
    eqEnabled: sound(PlaybackPrefs.eqEnabled),
    monoEnabled: sound(PlaybackPrefs.monoEnabled),
    loudnormEnabled: sound(PlaybackPrefs.loudnormEnabled),
    drcEnabled: sound(PlaybackPrefs.drcEnabled),
    eqProfileIds: profileIds,
    customEqProfiles: customProfiles,
    crossfeedEnabled: sound(PlaybackPrefs.crossfeedEnabled),
    extraStereoEnabled: sound(PlaybackPrefs.extraStereoEnabled),
    extraStereoAmount: sound(PlaybackPrefs.extraStereoAmount),
    crystalizerEnabled: sound(PlaybackPrefs.crystalizerEnabled),
    crystalizerIntensity: sound(PlaybackPrefs.crystalizerIntensity),
    drcThreshold: sound(PlaybackPrefs.drcThreshold),
    drcRatio: sound(PlaybackPrefs.drcRatio),
    drcAttack: sound(PlaybackPrefs.drcAttack),
    drcRelease: sound(PlaybackPrefs.drcRelease),
    loudnormIntegratedLoudness: sound(PlaybackPrefs.loudnormI),
    loudnormTruePeak: sound(PlaybackPrefs.loudnormTP),
    loudnormLRA: sound(PlaybackPrefs.loudnormLRA),
  );
  return settings.copyWith(
    situation:
        ListeningSituation.values.asNameMap()[prefs.getString(
          PlaybackPrefs.situation,
        )] ??
        ListeningSituation.of((effect) => effectOn(settings, effect)),
  );
}

/// What of [settings] the audio engine applies, as the map
/// `PlaybackService.updateSettings` takes. The engine compares it with
/// what it applied last and touches only what changed.
Map<String, Object> engineSettingsOf(PlaybackSettings settings) => {
  'rate': settings.playbackRate,
  'pitch': settings.playbackPitch,
  'replaygainMode': settings.replaygainMode.value,
  'replaygainFallback': settings.replaygainFallback,
  'replaygainClip': settings.replaygainClip,
  'audioExclusive': settings.audioExclusive,
  'replaygainPreamp': settings.replaygainPreamp,
  'audioOutputSampleRate': settings.audioOutputSampleRate.value,
  'audioDevice': settings.audioDevice,
  'eqEnabled': settings.eqEnabled,
  'eqGains': settings.eqGains,
  'monoEnabled': settings.monoEnabled,
  'loudnormEnabled': settings.loudnormEnabled,
  'drcEnabled': settings.drcEnabled,
  'crossfeedEnabled': settings.crossfeedEnabled,
  'extraStereoEnabled': settings.extraStereoEnabled,
  'extraStereoAmount': settings.extraStereoAmount,
  'crystalizerEnabled': settings.crystalizerEnabled,
  'crystalizerIntensity': settings.crystalizerIntensity,
  'drcThreshold': settings.drcThreshold,
  'drcRatio': settings.drcRatio,
  'drcAttack': settings.drcAttack,
  'drcRelease': settings.drcRelease,
  'loudnormI': settings.loudnormIntegratedLoudness,
  'loudnormTP': settings.loudnormTruePeak,
  'loudnormLRA': settings.loudnormLRA,
};
