import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/models/playback_prefs.dart';

/// What can be done to the sound beside the equalizer, in the order in which
/// it is listed.
enum SoundEffect { sameVolume, headphones, night, steady, stereo, detail, mono }

/// How the user is listening. Each keeps its own effects and equalizer; what
/// it starts from is [start].
enum ListeningSituation {
  asRecorded({}),
  headphones({SoundEffect.sameVolume, SoundEffect.headphones}),
  night({SoundEffect.sameVolume, SoundEffect.night}),
  noise({SoundEffect.steady}),
  smallSpeakers({
    SoundEffect.sameVolume,
    SoundEffect.stereo,
    SoundEffect.detail,
  }),
  oneEar({SoundEffect.sameVolume, SoundEffect.mono});

  const ListeningSituation(this.effects);

  /// The effects that make it, shown also while they are off.
  final Set<SoundEffect> effects;

  /// Its sound before the user touches it, by [PlaybackPrefs] key.
  Map<String, Object> get start => {
    ...soundDefaults,
    for (final effect in effects) ...{
      _switchOf(effect): effect == SoundEffect.sameVolume
          ? ReplayGainMode.auto.name
          : true,
    },
  };

  /// The one that a sound set before there were situations belongs to.
  static ListeningSituation of(bool Function(SoundEffect effect) on) =>
      switch (null) {
        _ when on(SoundEffect.mono) => oneEar,
        _ when on(SoundEffect.headphones) => headphones,
        _ when on(SoundEffect.night) => night,
        _ when on(SoundEffect.steady) => noise,
        _ when on(SoundEffect.stereo) || on(SoundEffect.detail) =>
          smallSpeakers,
        _ => asRecorded,
      };

  static String _switchOf(SoundEffect effect) => switch (effect) {
    SoundEffect.sameVolume => PlaybackPrefs.replaygain,
    SoundEffect.headphones => PlaybackPrefs.crossfeedEnabled,
    SoundEffect.night => PlaybackPrefs.drcEnabled,
    SoundEffect.steady => PlaybackPrefs.loudnormEnabled,
    SoundEffect.stereo => PlaybackPrefs.extraStereoEnabled,
    SoundEffect.detail => PlaybackPrefs.crystalizerEnabled,
    SoundEffect.mono => PlaybackPrefs.monoEnabled,
  };
}
