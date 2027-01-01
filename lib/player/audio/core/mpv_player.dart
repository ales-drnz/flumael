import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/player/audio/core/replay_gain_plan.dart';
import 'package:flumael/player/audio/core/volume_curve.dart';
import 'package:flumael/player/audio/services/volume_service.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/player/models/playback_prefs.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The mpv_audio_kit [Player] and its whole configuration.
///
/// The playback settings reach the engine as one map ([engineSettingsOf]): at
/// start-up from the stored settings ([loadPlaybackSettings], the loader and
/// the keys of the settings controller), then through [updateSettings] on every
/// change. Each update is compared with what was applied last and **only what
/// changed is written**: writing them all would rebuild the audio chain, output
/// device included, at every step of an EQ slider.
class MpvPlayer {
  /// Last applied AO format / sample rate, kept so that a no-op write
  /// (which would force a full AO reinit) is skipped.
  Format _appliedFormat = Format.auto;
  int _appliedSampleRate = 0;

  /// The engine settings applied last ([engineSettingsOf]'s keys).
  Map<String, Object?> _applied = const {};

  /// The settings among them that the engine refused: written again with the
  /// next change.
  Set<String> _refused = const {};

  /// The track playing, as far as ReplayGain is concerned
  /// ([setReplayGainContext]).
  ReplayGainContext _replayGainContext = ReplayGainContext.none;

  /// The ReplayGain settings written last; a recomputed one equal to it is
  /// not written again.
  ReplayGainSettings? _appliedReplayGain;

  /// Updates run one at a time, in order: two overlapping ones would
  /// compare against the same `_applied` and could leave the older value.
  Future<void> _applyLock = Future.value();

  /// The underlying mpv_audio_kit player instance.
  late final Player player;

  MpvPlayer();

  /// Over a player made elsewhere (a test's fake), without [init].
  @visibleForTesting
  MpvPlayer.withPlayer(this.player);

  /// `AudioOutputSampleRate.value` ('44100', 'auto') as the int Hz mpv expects;
  /// `0` lets mpv negotiate with the source and the driver.
  static int _sampleRateOf(Object? value) =>
      int.tryParse(value as String? ?? '') ?? 0;

  /// `acompressor`'s ffmpeg AVOption uses a 0..1 linear threshold instead
  /// of dB. Convert decibels to linear amplitude so the consumer keeps
  /// the familiar dB UX.
  static double _dbToLinear(double db) => math.pow(10, db / 20).toDouble();

  /// Initializes the player and applies all stored configurations.
  Future<void> init() async {
    player = Player(
      configuration: const PlayerConfiguration(
        // mpv's debug log is thousands of lines a minute: only while
        // developing.
        logLevel: kDebugMode ? LogLevel.debug : LogLevel.warn,
      ),
    );
    await configure(await SharedPreferences.getInstance());
  }

  /// Runs one step of [configure]. A setting the engine refuses is not worth
  /// the app: it is reported, and the engine keeps its own.
  static Future<void> _set(Future<void> Function() step) async {
    try {
      await step();
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'player', context: 'engine set-up');
    }
  }

  /// Sets the engine up from what is stored in [prefs]. It never throws: with
  /// stored settings it refuses it starts from the default ones.
  @visibleForTesting
  Future<void> configure(SharedPreferences prefs) async {
    await _set(() => player.setAudioClientName('Flumael'));

    // ── Fixed engine set-up ───────────────────────────────────────────
    await _set(() => player.setPitchCorrection(false));
    // Weak: the output opens again where the next track has another sample
    // rate, instead of forcing the first one's on all that follow.
    await _set(() => player.setGapless(Gapless.weak));
    // Don't auto-fetch external cover-art files; covers come from the
    // artwork pipeline (online) or the offline cover store.
    await _set(() => player.setCoverArtAuto(Cover.no));

    // ── SPECTRUM PIPELINE ─────────────────────────────────────────────
    // What it draws are the three bars of `MusicVisualizer`: a playing track's
    // row, and the playing album's cover and row. mpv emits exactly those
    // log-spaced bands: its default of 64 would be worked out, and allocated,
    // at every frame only to be reduced to 3. However many bars are on screen,
    // `spectrumBandsProvider` listens once.
    //
    // mpv_audio_kit smooths once per FFT hop of audio (about 94 a second). Its
    // defaults (0.5 and 0.1) move the bars too slowly at 30 fps, the rate this
    // app polls at.
    player.setSpectrum(
      const SpectrumSettings(
        bandCount: 3,
        attackSmoothing: 0.83,
        releaseSmoothing: 0.24,
      ),
    );

    // A dropped HTTP connection is retried by mpv_audio_kit's own
    // stream-lavf-o. Setting it here would replace those defaults, and with
    // reconnect_streamed a file cut short is replayed from its start on a
    // server without range support.

    // Nothing is raised over full, by hand or with a value of before.
    await _set(() => player.setVolumeMax(100));

    // ── Network and buffer ────────────────────────────────────────────
    // `pauseWait` is what the engine collects before it goes on after a stall.
    await _set(
      () => player.setCache(
        const CacheSettings(
          mode: Cache.yes,
          secs: Duration(seconds: 60),
          pauseWait: Duration(seconds: 5),
        ),
      ),
    );
    // The network timeout is the engine's own: a longer one keeps a request that
    // is never answered in the way of its recovery.
    await _set(() => player.setPrefetchPlaylist(true));

    // ── Settings ──────────────────────────────────────────────────────
    try {
      final Map<String, Object> stored;
      try {
        stored = engineSettingsOf(loadPlaybackSettings(prefs));
      } catch (e, s) {
        ErrorReporter.report(e, s, source: 'player', context: 'settings');
        rethrow;
      }
      await _apply(stored, all: true);
    } catch (_) {
      // Reported by now. Without a value each setting is the default one; those
      // stored stay stored, and are tried again with the next change.
      _applied = const {};
      await _set(() => _apply(const {}, all: true));
    }
    followDevices();

    // ── Volume ────────────────────────────────────────────────────────
    // On a phone the system volume is the volume: the engine stays at full, or
    // the phone's buttons could not reach the loudest.
    await _set(
      () => setVolume(VolumeService.isMobile ? 1.0 : savedVolume(prefs)),
    );
  }

  /// Sets the volume to where the slider is (0–1). Saving it is the volume provider's job
  /// (`PlayerVolume`), once a change settles.
  Future<void> setVolume(double volume) =>
      player.setVolume(engineVolumeOf(volume));

  /// Returns a flat map of the engine's current decode/output stats.
  ///
  /// Reads everything from typed `state` snapshots — `audioParams` (decoder
  /// side), `audioOutParams` (hardware side), `fileFormat`, `fileSize`,
  /// `audioBitrate`. Zero `getRawProperty` calls.
  Future<Map<String, dynamic>> getEngineStats() async {
    final s = player.state;
    final inP = s.file.audioParams;
    final outP = s.output.audioOutParams;
    final outChannels = (outP.hrChannels?.isNotEmpty ?? false)
        ? outP.hrChannels
        : outP.channels;

    return {
      'type': 'engine_stats',
      'codec': inP.codecName ?? inP.codec ?? '',
      'bitrate': s.file.audioBitrate?.round().toString() ?? '',
      'channels': inP.hrChannels ?? '',
      'outChannels': outChannels ?? '',
      'samplerate': inP.sampleRate?.toString() ?? '',
      'format': inP.format?.mpvValue ?? '',
      'outSamplerate': outP.sampleRate?.toString() ?? '',
      'outFormat': outP.format?.mpvValue ?? '',
      'size': s.file.fileSize.toString(),
    };
  }

  /// Applies the engine settings in [settings] ([engineSettingsOf]'s map),
  /// writing only what differs from what was applied last.
  Future<void> updateSettings(Map<String, dynamic> settings) =>
      _apply(Map<String, Object?>.of(settings), all: false);

  /// The track playing changed (or its server gains arrived, or shuffle
  /// was toggled): ReplayGain is worked out again for it, and written
  /// only if it differs ([effectiveReplayGain]).
  Future<void> setReplayGainContext(ReplayGainContext context) {
    if (context == _replayGainContext) return Future.value();
    _replayGainContext = context;
    return _apply(const {}, all: false);
  }

  /// The speed is 1 whatever the setting, while in a listening room.
  bool _normalSpeed = false;

  /// Holds the speed at 1, or lets the setting have it back.
  Future<void> holdNormalSpeed(bool on) {
    if (on == _normalSpeed) return Future.value();
    _normalSpeed = on;
    final run = _applyLock.then((_) => _writeSpeed(_applied));
    _applyLock = run.catchError((Object e, StackTrace s) {
      ErrorReporter.report(e, s, source: 'player', context: 'settings');
    });
    return run;
  }

  Future<void> _writeSpeed(Map<String, Object?> now) async {
    final rate = _normalSpeed ? 1.0 : (now['rate'] as num?)?.toDouble() ?? 1.0;
    final pitch = (now['pitch'] as num?)?.toDouble() ?? 1.0;
    await player.setRate(rate);
    await player.setPitch(pitch);
    // Pitch correction (scaletempo) keeps a faster or slower track at its own
    // pitch: it is for a speed change alone.
    await player.setPitchCorrection(rate != 1.0 && pitch == 1.0);
  }

  Future<void> _apply(Map<String, Object?> next, {required bool all}) {
    final run = _applyLock.then((_) => _applyNow(next, all: all));
    // `_applyNow` reports what it could not write.
    _applyLock = run.catchError((Object _) {});
    return run;
  }

  static bool _same(Object? a, Object? b) {
    if (a is List && b is List) return listEquals(a, b);
    return a == b;
  }

  /// Writes what changed. A setting the engine refuses does not keep the
  /// others from it: the first error is thrown once all have been tried.
  Future<void> _applyNow(Map<String, Object?> next, {required bool all}) async {
    final before = _applied;
    final owed = _refused;
    final refused = <String>{};
    final now = {...before, ...next};
    _applied = now;
    bool changed(String key) =>
        all || owed.contains(key) || !_same(before[key], now[key]);
    bool anyChanged(Iterable<String> keys) => keys.any(changed);
    (Object, StackTrace)? failure;
    Future<void> write(
      String what,
      Future<void> Function() step, [
      Iterable<String> keys = const [],
    ]) async {
      try {
        await step();
      } catch (e, s) {
        ErrorReporter.reportOnce(e, s, source: 'player', key: 'setting $what');
        refused.addAll(keys);
        failure ??= (e, s);
      }
    }

    // ── Speed and pitch ───────────────────────────────────────────────
    const speed = ['rate', 'pitch'];
    if (anyChanged(speed)) await write('speed', () => _writeSpeed(now), speed);

    // ── Loudness ──────────────────────────────────────────────────────
    // ReplayGain: the user's four settings and the track playing, worked
    // out together (the server's gain is mpv's fallback for a file without
    // tags), written in one go when the result changed.
    final mode = now['replaygainMode'] as String? ?? 'no';
    final replayGain = effectiveReplayGain(
      // Preferences may hold 'none' for the disabled state; mpv says 'no'.
      mode: ReplayGainMode.values.firstWhere(
        (m) => m.value == mode,
        orElse: () => ReplayGainMode.none,
      ),
      preamp: (now['replaygainPreamp'] as num?)?.toDouble() ?? 0.0,
      fallback: (now['replaygainFallback'] as num?)?.toDouble() ?? 0.0,
      clip: now['replaygainClip'] as bool? ?? false,
      context: _replayGainContext,
    );
    if (all || replayGain != _appliedReplayGain) {
      await write('loudness', () async {
        await player.setReplayGain(replayGain);
        _appliedReplayGain = replayGain;
      });
    }

    // ── Output ────────────────────────────────────────────────────────
    if (changed('audioExclusive')) {
      await write(
        'exclusive output',
        () => player.setAudioExclusive(now['audioExclusive'] as bool? ?? false),
        const ['audioExclusive'],
      );
    }
    if (changed('audioDevice')) {
      await write('device', () => _writeDevice(force: true), const [
        'audioDevice',
      ]);
    }
    // Only what really changed: these open the output again, which clicks.
    final desiredFormat = _floatOutputKeys.any((k) => now[k] == true)
        ? Format.float32Planar
        : Format.auto;
    if (all || desiredFormat != _appliedFormat) {
      await write('format', () async {
        await player.setAudioFormat(desiredFormat);
        _appliedFormat = desiredFormat;
      });
    }
    final desiredSampleRate = _sampleRateOf(now['audioOutputSampleRate']);
    if (all || desiredSampleRate != _appliedSampleRate) {
      await write('sample rate', () async {
        await player.setAudioSampleRate(desiredSampleRate);
        _appliedSampleRate = desiredSampleRate;
        if (!all) await player.reloadAudio();
      });
    }

    // ── DSP chain ─────────────────────────────────────────────────────
    if (anyChanged(_dspKeys)) {
      await write('effects', () => _applyDspChain(now), _dspKeys);
    }

    _refused = refused;
    if (failure case (final e, final s)?) Error.throwWithStackTrace(e, s);
  }

  // ── The output device ───────────────────────────────────────────────

  /// The device chosen in the settings, while it is not there and the system's
  /// is used in its place; null the rest of the time.
  final missingDevice = ValueNotifier<String?>(null);

  String? _writtenDevice;
  StreamSubscription<List<Device>>? _devices;

  /// The outputs there are now, and then at every change.
  Stream<List<Device>> get audioDevices => player.stream.audioDevices;

  /// Goes to the system's output when the one chosen is taken away, and back
  /// when it returns.
  @visibleForTesting
  void followDevices() {
    _devices ??= player.stream.audioDevices.listen((_) {
      final run = _applyLock.then((_) => _writeDevice());
      _applyLock = run.catchError((Object e, StackTrace s) {
        ErrorReporter.report(e, s, source: 'player', context: 'audio device');
      });
    });
  }

  Future<void> _writeDevice({bool force = false}) async {
    final chosen = _applied['audioDevice'] as String? ?? 'auto';
    final there = player.state.output.audioDevices;
    // "auto" alone is a list that has not come yet.
    final missing =
        chosen != 'auto' &&
        there.any((d) => d.name != 'auto') &&
        !there.any((d) => d.name == chosen);
    final name = missing ? 'auto' : chosen;
    if (force || name != _writtenDevice) {
      await player.setAudioDevice(Device(name: name, description: name));
      _writtenDevice = name;
    }
    missingDevice.value = missing ? chosen : null;
  }

  /// The effects whose result leaves in 32-bit float, so that an integer
  /// output does not clip or round it.
  static const _floatOutputKeys = [
    'eqEnabled',
    'drcEnabled',
    'loudnormEnabled',
    'crossfeedEnabled',
    'crystalizerEnabled',
    'extraStereoEnabled',
  ];

  /// The effects that can take the sound over full scale. The steady volume
  /// ends the chain with a limiter of its own.
  static const _raisingKeys = [
    'eqEnabled',
    'drcEnabled',
    'crystalizerEnabled',
    'extraStereoEnabled',
  ];

  /// How much the night's compressor gives back, in dB: half of what it takes
  /// from a sound at full scale. A loud song stays about as loud, and what is
  /// quiet rises by all of it.
  @visibleForTesting
  static double makeupOf({required double threshold, required double ratio}) =>
      math.max(0, -threshold * (1 - 1 / math.max(ratio, 1)) / 2);

  static const _dspKeys = [
    'eqEnabled',
    'eqGains',
    'monoEnabled',
    'loudnormEnabled',
    'drcEnabled',
    'crossfeedEnabled',
    'extraStereoEnabled',
    'extraStereoAmount',
    'crystalizerEnabled',
    'crystalizerIntensity',
    'drcThreshold',
    'drcRatio',
    'drcAttack',
    'drcRelease',
    'loudnormI',
    'loudnormTP',
    'loudnormLRA',
  ];

  /// Builds the effects chain from the engine settings ([engineSettingsOf])
  /// and writes it atomically. Single owner of the `--af` chain.
  ///
  /// The chain is a list, applied in list order, holding only the stages that
  /// are on, after the change to float: the ten EQ bands, then the compressor,
  /// crossfeed, crystalizer, stereo widening and loudness normalisation, or a
  /// limiter in its place. A change that keeps the list's shape (a slider of a
  /// stage that is on) is applied live; switching a stage on or off rebuilds
  /// the chain.
  ///
  /// Mono routing is `setAudioChannels(Channels.mono)`, outside the af
  /// pipeline (it's a hardware channel layout, not a DSP stage).
  Future<void> _applyDspChain(Map<String, Object?> settings) async {
    bool readBool(String key) => settings[key] as bool? ?? false;
    double readDouble(String key, double fallback) =>
        (settings[key] as num?)?.toDouble() ?? fallback;
    int readInt(String key, int fallback) =>
        (settings[key] as num?)?.toInt() ?? fallback;

    // ── Mono routing — handled OUTSIDE the af chain ──────────────────
    final monoEnabled = readBool('monoEnabled');
    await player.setAudioChannels(monoEnabled ? Channels.mono : Channels.auto);

    final effects = <AudioEffect>[];

    // ── 10-band EQ ──────────────────────────────────────────────────
    // One peaking `equalizer` stage per band, an octave wide, all of them
    // lowered by the largest boost so the curve raises nothing.
    if (readBool('eqEnabled')) {
      final gains =
          (settings['eqGains'] as List<Object?>?)
              ?.map((g) => (g as num?)?.toDouble() ?? 0.0)
              .toList() ??
          List.filled(10, 0.0);
      final maxBoost = gains.fold(0.0, (prev, g) => g > prev ? g : prev);
      const freqs = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
      for (var i = 0; i < gains.length && i < freqs.length; i++) {
        effects.add(
          EqualizerEffect(
            frequency: freqs[i].toDouble(),
            widthType: EqualizerWidthType.o,
            gain: ((gains[i] - maxBoost) * 10).round() / 10,
          ),
        );
      }
    }

    // ── Dynamics — acompressor ──────────────────────────────────────
    if (readBool('drcEnabled')) {
      final thresholdDb = readDouble('drcThreshold', -20.0);
      final ratio = readDouble('drcRatio', 4.0);
      effects.add(
        AcompressorEffect(
          threshold: _dbToLinear(thresholdDb).clamp(0.000976563, 1.0),
          ratio: ratio,
          makeup: _dbToLinear(
            makeupOf(threshold: thresholdDb, ratio: ratio),
          ).clamp(1.0, 64.0),
          attack: readInt('drcAttack', 20).toDouble(),
          release: readInt('drcRelease', 250).toDouble(),
        ),
      );
    }

    // ── Crossfeed — single toggle ───────────────────────────────────
    if (readBool('crossfeedEnabled')) effects.add(const CrossfeedEffect());

    // ── Crystalizer ─────────────────────────────────────────────────
    if (readBool('crystalizerEnabled')) {
      effects.add(
        // Not cut at full scale: the end of the chain brings it down.
        CrystalizerEffect(i: readDouble('crystalizerIntensity', 2.0), c: false),
      );
    }

    // ── Stereo widening — extrastereo ───────────────────────────────
    if (readBool('extraStereoEnabled')) {
      effects.add(
        ExtrastereoEffect(m: readDouble('extraStereoAmount', 2.0), c: false),
      );
    }

    // ── Loudness normalisation — loudnorm ───────────────────────────
    if (readBool('loudnormEnabled')) {
      effects.add(
        LoudnormEffect(
          i: readDouble('loudnormI', -16.0),
          tp: readDouble('loudnormTP', -1.5),
          lra: readDouble('loudnormLRA', 11.0),
        ),
      );
    } else if (_raisingKeys.any(readBool)) {
      // ── Limiter ───────────────────────────────────────────────────
      // Half a dB under full, and no gain of its own.
      effects.add(const AlimiterEffect(level: false, limit: 0.944));
    }

    // Worked out in 32-bit float from the start: left to themselves the stages
    // take the music's own format, and each of the ten bands would round a
    // 16-bit file to 16 bits again.
    if (effects.isNotEmpty) {
      effects.insert(0, const AformatEffect(sampleFmts: 'fltp'));
    }

    // One atomic write of the whole chain.
    await player.setAudioEffects(effects);
  }

  /// Disposes of the player and releases all native resources.
  Future<void> dispose() async {
    await _devices?.cancel();
    await player.dispose();
  }
}
