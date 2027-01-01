import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/models/listening_situation.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/models/playback_prefs.dart' show effectOn;
import 'package:flumael/player/models/playback_settings.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter/widgets.dart' show IconData;
import 'package:intl/intl.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart' show Device;

/// What the playback enums are called on screen.
///
/// The enums' own `label`s stay English and untouched: `AudioQuality.max.label
/// == 'Maximum'` is saved into the download metadata and compared in
/// `offline_rows.dart`, and `EqualizerProfile.name` is a preference key. These
/// map values to words; nothing compares against what they return.

String qualityLabel(AppLocalizations l10n, AudioQuality q) =>
    q == AudioQuality.max ? l10n.qualityMax : q.label;

/// What a quality uses in an hour of music: its most, a smaller file is left as
/// it is. [ceiling] can only make it less.
String qualityUse(
  AppLocalizations l10n,
  AudioQuality q,
  TranscodingBitrate ceiling,
) {
  final most = q.bitrate;
  if (most == null) return l10n.settingsQualityAsIs;
  final sent = q.bitrateFor(most * 2, ceiling)!;
  final megabytes = sent * 3600 / 8 / 1e6;
  return l10n.settingsQualityUse(
    qualityLabel(l10n, q),
    '${(megabytes / 5).ceil() * 5} MB',
  );
}

/// The step's text on the quality ladder: the number alone, the unit is
/// the same for every step.
String qualityStep(AppLocalizations l10n, AudioQuality q) => switch (q) {
  AudioQuality.max => l10n.qualityMax,
  AudioQuality.mb1 => '1M',
  AudioQuality.mb2 => '2M',
  _ => '${q.bitrate! ~/ 1000}',
};

/// The output [name], as the system describes it among the ones [there] are.
String outputName(AppLocalizations l10n, String name, List<Device> there) {
  if (name == 'auto') return l10n.commonAuto;
  final described = there.where((d) => d.name == name).firstOrNull?.description;
  return described == null || described.isEmpty ? name : described;
}

String replayGainLabel(AppLocalizations l10n, ReplayGainMode m) => switch (m) {
  ReplayGainMode.track => l10n.replayGainTrack,
  ReplayGainMode.album => l10n.replayGainAlbum,
  ReplayGainMode.auto => l10n.replayGainAuto,
  ReplayGainMode.none => l10n.settingsEqStateOff,
};

/// A preset's name: factory presets translated, the user's own verbatim
/// (their id *is* the name they typed).
String eqPresetLabel(AppLocalizations l10n, String id) => switch (id) {
  'flat' => l10n.eqPresetFlat,
  'rock' => l10n.eqPresetRock,
  'pop' => l10n.eqPresetPop,
  'jazz' => l10n.eqPresetJazz,
  'classical' => l10n.eqPresetClassical,
  'dance' => l10n.eqPresetDance,
  _ => id,
};

bool isFactoryPreset(String id) =>
    EqualizerProfile.values.any((p) => p.name == id);

/// How many effects are on, the equalizer one of them. Speed and pitch
/// count when moved off neutral.
int activeEffectCount(PlaybackSettings s) => [
  s.eqEnabled,
  for (final effect in SoundEffect.values) effectOn(s, effect),
  s.playbackRate != 1.0 || s.playbackSemitones != 0,
].where((on) => on).length;

/// An effect, said by what is heard.
String effectLabel(AppLocalizations l10n, SoundEffect effect) =>
    switch (effect) {
      SoundEffect.sameVolume => l10n.settingsPlaybackReplayGainModeSubtitle,
      SoundEffect.headphones => l10n.settingsPlaybackCrossfeedTitle,
      SoundEffect.night => l10n.settingsPlaybackCompressorTitle,
      SoundEffect.steady => l10n.settingsPlaybackLoudnessTitle,
      SoundEffect.stereo => l10n.settingsPlaybackStereoTitle,
      SoundEffect.detail => l10n.settingsPlaybackCrystalizerTitle,
      SoundEffect.mono => l10n.settingsPlaybackMonoTitle,
    };

String effectBody(AppLocalizations l10n, SoundEffect effect) =>
    switch (effect) {
      SoundEffect.sameVolume => l10n.settingsReplayGainBody,
      SoundEffect.headphones => l10n.settingsPlaybackCrossfeedSubtitle,
      SoundEffect.night => l10n.settingsPlaybackCompressorSubtitle,
      SoundEffect.steady => l10n.settingsPlaybackLoudnessSubtitle,
      SoundEffect.stereo => l10n.settingsPlaybackStereoSubtitle,
      SoundEffect.detail => l10n.settingsPlaybackCrystalizerSubtitle,
      SoundEffect.mono => l10n.settingsPlaybackMonoSubtitle,
    };

String situationLabel(AppLocalizations l10n, ListeningSituation situation) =>
    switch (situation) {
      ListeningSituation.asRecorded => l10n.situationAsRecorded,
      ListeningSituation.headphones => l10n.situationHeadphones,
      ListeningSituation.night => l10n.situationNight,
      ListeningSituation.noise => l10n.situationNoise,
      ListeningSituation.smallSpeakers => l10n.situationSmallSpeakers,
      ListeningSituation.oneEar => l10n.situationOneEar,
    };

IconData situationIcon(ListeningSituation situation) => switch (situation) {
  ListeningSituation.asRecorded => AppIcons.music_note,
  ListeningSituation.headphones => AppIcons.headphones,
  ListeningSituation.night => AppIcons.bedtime,
  ListeningSituation.noise => AppIcons.directions_car,
  ListeningSituation.smallSpeakers => AppIcons.speaker,
  ListeningSituation.oneEar => AppIcons.hearing,
};

/// A figure with one decimal, as the reader writes it: "7,5" in Italian, and
/// "+7,5" where [signed].
String decimalLabel(String? locale, double value, {bool signed = false}) =>
    '${signed && value > 0 ? '+' : ''}'
    '${NumberFormat('0.0', locale).format(value)}';

/// A speed in the reader's own figures: "1,25×" in Italian.
String speedLabel(String? locale, double speed) =>
    '${NumberFormat('0.##', locale).format(speed)}×';

/// What a situation is for; [plain] while nothing is done to its sound.
String situationBody(
  AppLocalizations l10n,
  ListeningSituation situation, {
  required bool plain,
}) => switch (situation) {
  ListeningSituation.asRecorded =>
    plain ? l10n.situationAsRecordedBody : l10n.situationAsRecordedChanged,
  ListeningSituation.headphones => l10n.situationHeadphonesBody,
  ListeningSituation.night => l10n.situationNightBody,
  ListeningSituation.noise => l10n.situationNoiseBody,
  ListeningSituation.smallSpeakers => l10n.situationSmallSpeakersBody,
  ListeningSituation.oneEar => l10n.situationOneEarBody,
};

/// mpv's sample format (`floatp`, `s16`, `s32p`…) as a reader says it:
/// "32-bit float", "16-bit". The planar / packed layout ('p') is how the
/// engine stores the samples, not something a listener can hear, so it is
/// dropped. Anything unknown is shown as mpv wrote it.
String sampleFormatLabel(AppLocalizations l10n, String raw) {
  var f = raw.trim().toLowerCase();
  if (f.endsWith('p') && f.length > 1) f = f.substring(0, f.length - 1);
  return switch (f) {
    'u8' => l10n.trackInfoSampleBits(8),
    's16' => l10n.trackInfoSampleBits(16),
    's24' => l10n.trackInfoSampleBits(24),
    's32' => l10n.trackInfoSampleBits(32),
    's64' => l10n.trackInfoSampleBits(64),
    'float' => l10n.trackInfoSampleFloat(32),
    'double' => l10n.trackInfoSampleFloat(64),
    _ => raw.toUpperCase(),
  };
}

/// An output sample rate in the user's own figures: "44,1 kHz" in Italian.
String sampleRateLabel(AppLocalizations l10n, AudioOutputSampleRate r) =>
    r == AudioOutputSampleRate.auto
    ? l10n.commonAuto
    : '${NumberFormat.decimalPattern(l10n.localeName).format(int.parse(r.value) / 1000)} kHz';
