import 'dart:async';
import 'dart:convert';

import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/models/listening_situation.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/models/playback_prefs.dart';
import 'package:flumael/player/models/playback_settings.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:riverpod_annotation/riverpod_annotation.dart';

// Re-exported so that a consumer of the settings gets the enums and the
// [PlaybackSettings] model from a single import.
export 'package:flumael/player/models/listening_situation.dart';
export 'package:flumael/player/models/playback_enums.dart';
export 'package:flumael/player/models/playback_settings.dart';

part 'playback_settings_provider.g.dart';

@Riverpod(keepAlive: true)
class PlaybackSettingsController extends _$PlaybackSettingsController {
  static const _wifiKey = PlaybackPrefs.wifi;
  static const _mobileKey = PlaybackPrefs.mobile;
  static const _downloadKey = PlaybackPrefs.download;
  static const _codecKey = PlaybackPrefs.codec;
  static const _rateKey = PlaybackPrefs.rate;
  static const _semitonesKey = PlaybackPrefs.semitones;
  static const _transcodingBitrateKey = PlaybackPrefs.transcodingBitrate;
  static const _transcodingContainerKey = PlaybackPrefs.transcodingContainer;
  static const _replaygainKey = PlaybackPrefs.replaygain;
  static const _audioExclusiveKey = PlaybackPrefs.audioExclusive;
  static const _replaygainPreampKey = PlaybackPrefs.replaygainPreamp;
  static const _replaygainFallbackKey = PlaybackPrefs.replaygainFallback;
  static const _replaygainClipKey = PlaybackPrefs.replaygainClip;
  static const _audioOutputSampleRateKey = PlaybackPrefs.audioOutputSampleRate;
  static const _audioDeviceKey = PlaybackPrefs.audioDevice;
  static const _eqProfileKey = PlaybackPrefs.eqProfile;
  static const _eqEnabledKey = PlaybackPrefs.eqEnabled;
  static const _monoEnabledKey = PlaybackPrefs.monoEnabled;
  static const _loudnormEnabledKey = PlaybackPrefs.loudnormEnabled;
  static const _drcEnabledKey = PlaybackPrefs.drcEnabled;
  static const _customEqProfilesKey = PlaybackPrefs.customEqProfiles;
  static const _eqProfilesOrderKey = PlaybackPrefs.eqProfilesOrder;
  static const _crossfeedEnabledKey = PlaybackPrefs.crossfeedEnabled;
  static const _extraStereoEnabledKey = PlaybackPrefs.extraStereoEnabled;
  static const _extraStereoAmountKey = PlaybackPrefs.extraStereoAmount;
  static const _crystalizerEnabledKey = PlaybackPrefs.crystalizerEnabled;
  static const _crystalizerIntensityKey = PlaybackPrefs.crystalizerIntensity;
  static const _drcThresholdKey = PlaybackPrefs.drcThreshold;
  static const _drcRatioKey = PlaybackPrefs.drcRatio;
  static const _drcAttackKey = PlaybackPrefs.drcAttack;
  static const _drcReleaseKey = PlaybackPrefs.drcRelease;
  static const _loudnormIKey = PlaybackPrefs.loudnormI;
  static const _loudnormTPKey = PlaybackPrefs.loudnormTP;
  static const _loudnormLRAKey = PlaybackPrefs.loudnormLRA;

  String _getEqGainsKey(String profileId) => PlaybackPrefs.eqGains(profileId);

  @override
  PlaybackSettings build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final settings = loadPlaybackSettings(prefs);
    // Read off the effects the first time, and from then on only the user's.
    if (!prefs.containsKey(PlaybackPrefs.situation)) {
      unawaited(
        prefs.setString(PlaybackPrefs.situation, settings.situation.name),
      );
    }
    // The engine already started from these (`MpvPlayer.init` loads the
    // same prefs); it compares and applies only a difference.
    Future.microtask(() => _applyToEngine(state));
    return settings;
  }

  void _applyToEngine(PlaybackSettings settings) {
    ref
        .read(playbackServiceProvider)
        .updateSettings(engineSettingsOf(settings));
  }

  /// The gains a situation keeps beside its [soundOf]: of a profile of the
  /// app's own. One the user made is the same everywhere.
  static const String _gains = 'gains';

  Map<String, Object?> _kept(ListeningSituation situation) {
    final json = ref
        .read(sharedPreferencesProvider)
        .getString(PlaybackPrefs.situationSound(situation));
    if (json == null) return situation.start;
    try {
      return {
        ...situation.start,
        ...(jsonDecode(json) as Map).cast<String, Object?>(),
      };
    } on Object {
      // Written badly: it starts anew.
      return situation.start;
    }
  }

  /// Whether nothing is done to the sound in [situation], as it was left.
  bool isPlain(ListeningSituation situation) {
    final sound = situation == state.situation
        ? soundOf(state)
        : _kept(situation);
    // The switches; how strong what is off would be does not matter.
    return soundDefaults.entries.every(
      (e) => e.value == false || e.key == PlaybackPrefs.replaygain
          ? sound[e.key] == e.value
          : true,
    );
  }

  /// Whether the situation in use sounds as it did before it was touched.
  bool isUntouched() {
    final start = state.situation.start;
    return soundOf(state).entries.every((e) => start[e.key] == e.value) &&
        listEquals(state.eqGains, state.factoryGains);
  }

  /// Another way of listening: the sound of the one before is kept, and this
  /// one's comes back.
  Future<void> setSituation(ListeningSituation situation) async {
    if (situation == state.situation) return;
    final own = state.customEqProfiles.contains(state.eqProfileId);
    final kept = ref
        .read(sharedPreferencesProvider)
        .setString(
          PlaybackPrefs.situationSound(state.situation),
          jsonEncode({
            ...soundOf(state),
            if (!own && !listEquals(state.eqGains, state.factoryGains))
              _gains: state.eqGains,
          }),
        );
    await Future.wait([kept, _setSound(situation, _kept(situation))]);
  }

  /// The situation in use as it was before it was touched.
  Future<void> resetSituation() =>
      _setSound(state.situation, state.situation.start);

  Future<void> _setSound(
    ListeningSituation situation,
    Map<String, Object?> sound,
  ) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final asked = sound[PlaybackPrefs.eqProfile];
    // It may have been deleted since.
    final profile = state.eqProfileIds.contains(asked)
        ? asked! as String
        : EqualizerProfile.flat.name;
    final writes = <Future<void>>[
      prefs.setString(PlaybackPrefs.situation, situation.name),
      for (final MapEntry(:key, value: usual) in soundDefaults.entries)
        switch (key == PlaybackPrefs.eqProfile ? profile : sound[key]) {
          final bool v when usual is bool => prefs.setBool(key, v),
          final int v when usual is int => prefs.setInt(key, v),
          final num v when usual is double => prefs.setDouble(
            key,
            v.toDouble(),
          ),
          final String v when usual is String => prefs.setString(key, v),
          _ => prefs.remove(key),
        },
      if (!state.customEqProfiles.contains(profile))
        switch (sound[_gains]) {
          final List<Object?> gains
              when profile == asked && gains.length == state.eqGains.length =>
            prefs.setStringList(_getEqGainsKey(profile), [
              for (final g in gains) '$g',
            ]),
          _ => prefs.remove(_getEqGainsKey(profile)),
        },
    ];
    // What was written is there at once, before it is on disk.
    state = loadPlaybackSettings(prefs);
    _applyToEngine(state);
    await Future.wait(writes);
  }

  Future<void> setEqEnabled(bool enabled) async {
    state = state.copyWith(eqEnabled: enabled);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_eqEnabledKey, enabled);
    _applyToEngine(state);
  }

  Future<void> setEqProfile(String profileId) async {
    final prefs = ref.read(sharedPreferencesProvider);

    final List<double> targetGains =
        prefs
            .getStringList(_getEqGainsKey(profileId))
            ?.map((e) => double.tryParse(e) ?? 0.0)
            .toList() ??
        factoryEqGains(profileId);

    state = state.copyWith(eqProfileId: profileId, eqGains: targetGains);

    await prefs.setString(_eqProfileKey, profileId);
    _applyToEngine(state);
  }

  Future<void> resetEqGains() async {
    final profileId = state.eqProfileId;
    final factoryGains = factoryEqGains(profileId);

    state = state.copyWith(eqGains: factoryGains);

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_getEqGainsKey(profileId));
    _applyToEngine(state);
  }

  Future<void> setEqGains(List<double> newGains) async {
    state = state.copyWith(eqGains: newGains);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setStringList(
      _getEqGainsKey(state.eqProfileId),
      newGains.map((e) => e.toString()).toList(),
    );
    _applyToEngine(state);
  }

  Future<void> addEqProfile(String name) async {
    if (name.trim().isEmpty || state.customEqProfiles.contains(name)) return;

    final newCustomProfiles = [...state.customEqProfiles, name];
    final newOrder = [...state.eqProfileIds, name];
    state = state.copyWith(
      customEqProfiles: newCustomProfiles,
      eqProfileIds: newOrder,
    );

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setStringList(_customEqProfilesKey, newCustomProfiles);
    await prefs.setStringList(_eqProfilesOrderKey, newOrder);

    // A new profile starts flat.
    await prefs.setStringList(_getEqGainsKey(name), List.filled(10, '0.0'));

    await setEqProfile(name);
  }

  Future<void> deleteEqProfile(String name) async {
    final newCustomProfiles = state.customEqProfiles
        .where((p) => p != name)
        .toList();
    final newOrder = state.eqProfileIds.where((p) => p != name).toList();

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setStringList(_customEqProfilesKey, newCustomProfiles);
    await prefs.setStringList(_eqProfilesOrderKey, newOrder);
    await prefs.remove(_getEqGainsKey(name));

    if (state.eqProfileId == name) {
      state = state.copyWith(
        customEqProfiles: newCustomProfiles,
        eqProfileIds: newOrder,
      );
      await setEqProfile(EqualizerProfile.flat.name);
    } else {
      state = state.copyWith(
        customEqProfiles: newCustomProfiles,
        eqProfileIds: newOrder,
      );
    }
  }

  Future<void> renameEqProfile(String oldName, String newName) async {
    if (newName.trim().isEmpty || state.customEqProfiles.contains(newName)) {
      return;
    }

    final newCustomProfiles = state.customEqProfiles
        .map((p) => p == oldName ? newName : p)
        .toList();
    final newOrder = state.eqProfileIds
        .map((p) => p == oldName ? newName : p)
        .toList();
    final prefs = ref.read(sharedPreferencesProvider);

    final gains = prefs.getStringList(_getEqGainsKey(oldName));
    if (gains != null) {
      await prefs.setStringList(_getEqGainsKey(newName), gains);
    }
    await prefs.remove(_getEqGainsKey(oldName));
    await prefs.setStringList(_customEqProfilesKey, newCustomProfiles);
    await prefs.setStringList(_eqProfilesOrderKey, newOrder);
    for (final situation in ListeningSituation.values) {
      final kept = _kept(situation);
      if (kept[PlaybackPrefs.eqProfile] != oldName) continue;
      await prefs.setString(
        PlaybackPrefs.situationSound(situation),
        jsonEncode({...kept, PlaybackPrefs.eqProfile: newName}),
      );
    }

    if (state.eqProfileId == oldName) {
      state = state.copyWith(
        eqProfileId: newName,
        customEqProfiles: newCustomProfiles,
        eqProfileIds: newOrder,
      );
      await prefs.setString(_eqProfileKey, newName);
    } else {
      state = state.copyWith(
        customEqProfiles: newCustomProfiles,
        eqProfileIds: newOrder,
      );
    }
  }

  Future<void> reorderEqProfiles(int oldIndex, int newIndex) async {
    final profiles = List<String>.from(state.eqProfileIds);
    if (oldIndex < 0 ||
        oldIndex >= profiles.length ||
        newIndex < 0 ||
        newIndex > profiles.length) {
      return;
    }

    if (oldIndex < newIndex) {
      newIndex -= 1;
    }

    final id = profiles.removeAt(oldIndex);
    profiles.insert(newIndex, id);

    state = state.copyWith(eqProfileIds: profiles);

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setStringList(_eqProfilesOrderKey, profiles);
  }

  Future<void> setWifiQuality(AudioQuality quality) async {
    state = state.copyWith(wifiQuality: quality);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_wifiKey, quality.name);
  }

  Future<void> setMobileQuality(AudioQuality quality) async {
    state = state.copyWith(mobileQuality: quality);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_mobileKey, quality.name);
  }

  Future<void> setDownloadQuality(AudioQuality quality) async {
    state = state.copyWith(downloadQuality: quality);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_downloadKey, quality.name);
  }

  Future<void> setTranscodingCodec(AudioCodec codec) async {
    state = state.copyWith(transcodingCodec: codec);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_codecKey, codec.name);
  }

  Future<void> setPlaybackRate(double rate) async {
    state = state.copyWith(playbackRate: rate);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_rateKey, rate);
    _applyToEngine(state);
  }

  Future<void> setPlaybackSemitones(int semitones) async {
    state = state.copyWith(playbackSemitones: semitones);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_semitonesKey, semitones);
    await prefs.remove(PlaybackPrefs.octaveBefore);
    _applyToEngine(state);
  }

  Future<void> setTranscodingBitrate(TranscodingBitrate bitrate) async {
    state = state.copyWith(transcodingBitrate: bitrate);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_transcodingBitrateKey, bitrate.name);
  }

  Future<void> setTranscodingContainer(TranscodingContainer container) async {
    state = state.copyWith(transcodingContainer: container);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_transcodingContainerKey, container.name);
    // Push the new choice to the active Plex service (if any) so the
    // toggle takes effect on the next stream URL without having to
    // re-initialize the service.
    ref
        .read(musicServiceControllerProvider.notifier)
        .applyTranscodingContainer(container.value);
  }

  /// The same volume from song to song, or a steady one all along: the one
  /// turned on last turns the other off, or the level would be set twice.
  Future<void> setReplayGainMode(ReplayGainMode mode) => _setLoudness(
    mode,
    steady: mode == ReplayGainMode.none && state.loudnormEnabled,
  );

  Future<void> _setLoudness(ReplayGainMode mode, {required bool steady}) async {
    state = state.copyWith(replaygainMode: mode, loudnormEnabled: steady);
    _applyToEngine(state);
    final prefs = ref.read(sharedPreferencesProvider);
    await Future.wait([
      prefs.setString(_replaygainKey, mode.name),
      prefs.setBool(_loudnormEnabledKey, steady),
    ]);
  }

  Future<void> setAudioExclusive(bool enabled) async {
    state = state.copyWith(audioExclusive: enabled);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_audioExclusiveKey, enabled);
    _applyToEngine(state);
  }

  Future<void> setReplayGainPreamp(double db) async {
    final clamped = db.clamp(-15.0, 15.0);
    state = state.copyWith(replaygainPreamp: clamped);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_replaygainPreampKey, clamped);
    _applyToEngine(state);
  }

  Future<void> setReplayGainFallback(double db) async {
    state = state.copyWith(replaygainFallback: db);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_replaygainFallbackKey, db);
    _applyToEngine(state);
  }

  Future<void> setReplayGainClip(bool clip) async {
    state = state.copyWith(replaygainClip: clip);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_replaygainClipKey, clip);
    _applyToEngine(state);
  }

  Future<void> setAudioOutputSampleRate(AudioOutputSampleRate rate) async {
    state = state.copyWith(audioOutputSampleRate: rate);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_audioOutputSampleRateKey, rate.name);
    _applyToEngine(state);
  }

  Future<void> setLoudnormEnabled(bool enabled) => _setLoudness(
    enabled ? ReplayGainMode.none : state.replaygainMode,
    steady: enabled,
  );

  Future<void> setDrcEnabled(bool enabled) async {
    state = state.copyWith(drcEnabled: enabled);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_drcEnabledKey, enabled);
    _applyToEngine(state);
  }

  Future<void> setMonoEnabled(bool enabled) async {
    state = state.copyWith(monoEnabled: enabled);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_monoEnabledKey, enabled);
    _applyToEngine(state);
  }

  Future<void> setCrossfeedEnabled(bool enabled) async {
    state = state.copyWith(crossfeedEnabled: enabled);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_crossfeedEnabledKey, enabled);
    _applyToEngine(state);
  }

  Future<void> setExtraStereoEnabled(bool enabled) async {
    state = state.copyWith(extraStereoEnabled: enabled);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_extraStereoEnabledKey, enabled);
    _applyToEngine(state);
  }

  Future<void> setExtraStereoAmount(double amount) async {
    state = state.copyWith(extraStereoAmount: amount);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_extraStereoAmountKey, amount);
    _applyToEngine(state);
  }

  Future<void> setCrystalizerEnabled(bool enabled) async {
    state = state.copyWith(crystalizerEnabled: enabled);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_crystalizerEnabledKey, enabled);
    _applyToEngine(state);
  }

  Future<void> setCrystalizerIntensity(double intensity) async {
    state = state.copyWith(crystalizerIntensity: intensity);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_crystalizerIntensityKey, intensity);
    _applyToEngine(state);
  }

  Future<void> setDrcThreshold(double v) async {
    state = state.copyWith(drcThreshold: v);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_drcThresholdKey, v);
    _applyToEngine(state);
  }

  Future<void> setDrcRatio(double v) async {
    state = state.copyWith(drcRatio: v);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_drcRatioKey, v);
    _applyToEngine(state);
  }

  Future<void> setDrcAttack(int v) async {
    state = state.copyWith(drcAttack: v);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_drcAttackKey, v);
    _applyToEngine(state);
  }

  Future<void> setDrcRelease(int v) async {
    state = state.copyWith(drcRelease: v);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_drcReleaseKey, v);
    _applyToEngine(state);
  }

  Future<void> setLoudnormIntegratedLoudness(double v) async {
    state = state.copyWith(loudnormIntegratedLoudness: v);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_loudnormIKey, v);
    _applyToEngine(state);
  }

  Future<void> setLoudnormTruePeak(double v) async {
    state = state.copyWith(loudnormTruePeak: v);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_loudnormTPKey, v);
    _applyToEngine(state);
  }

  Future<void> setLoudnormLRA(double v) async {
    state = state.copyWith(loudnormLRA: v);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_loudnormLRAKey, v);
    _applyToEngine(state);
  }

  Future<void> setAudioDevice(String device) async {
    state = state.copyWith(audioDevice: device);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_audioDeviceKey, device);
    _applyToEngine(state);
  }
}
