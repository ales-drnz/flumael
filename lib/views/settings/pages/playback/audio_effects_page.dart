import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/models/playback_prefs.dart' show effectOn;
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_switch.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/playback/widgets/effect_row.dart';
import 'package:flumael/views/settings/pages/playback/widgets/equalizer_section.dart';
import 'package:flumael/views/settings/pages/playback/widgets/situation_tiles.dart';
import 'package:flumael/views/settings/widgets/setting_controls.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Everything done to the sound, starting from how the user is listening: each
/// situation has its effects and its equalizer, and keeps them as they are
/// left. Then speed and pitch, which are the same in all. Plain
/// words first; the figures are there for who asks.
class AudioEffectsPage extends ConsumerStatefulWidget {
  /// What to bring into view: `equalizer`, `replaygain`, `compressor`,
  /// `loudness`, `filters`, `stereo`, `crystalizer`, `speed`, `pitch`.
  final String? section;

  const AudioEffectsPage({super.key, this.section});

  @override
  ConsumerState<AudioEffectsPage> createState() => _AudioEffectsPageState();
}

class _AudioEffectsPageState extends ConsumerState<AudioEffectsPage> {
  final _keys = <String, GlobalKey>{};

  GlobalKey _key(String s) => _keys.putIfAbsent(s, GlobalKey.new);

  @override
  Widget build(BuildContext context) {
    final section = widget.section;
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(playbackSettingsControllerProvider);
    final n = ref.read(playbackSettingsControllerProvider.notifier);
    String sgn(num v) => '${v > 0 ? '+' : ''}$v';
    String one(double v) => v.toStringAsFixed(1);

    final own = s.situation.effects;
    bool shown(SoundEffect e) => own.contains(e) || effectOn(s, e);
    final listed = [
      ...own,
      ...SoundEffect.values.where((e) => shown(e) && !own.contains(e)),
    ];
    final others = [...SoundEffect.values.where((e) => !shown(e))];

    return SettingsPage(
      title: l10n.situationQuestion,
      focus: section == null ? null : _key(section),
      sections: [
        SituationTiles(
          selected: s.situation,
          plain: n.isPlain,
          onSelected: n.setSituation,
        ),
        SettingsColumns(
          start: [
            SettingsSection(
              title: l10n.situationChanges,
              action: l10n.settingsPedalReset,
              onAction: n.isUntouched() ? null : n.resetSituation,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (listed.isEmpty)
                    Text(
                      l10n.situationNothing,
                      style: FlumaelTokens.meta(
                        color: FlumaelTokens.of(context).inkMuted,
                        height: 1.35,
                      ),
                    )
                  else
                    RowGroup(
                      // Another situation's rows are not these ones, changed.
                      key: ValueKey(s.situation),
                      children: [for (final e in listed) _row(l10n, s, n, e)],
                    ),
                  if (others.isNotEmpty) ...[
                    const SizedBox(height: FlumaelTokens.controlGap),
                    Wrap(
                      spacing: FlumaelTokens.inlineGap,
                      runSpacing: FlumaelTokens.inlineGap,
                      children: [
                        for (final e in others)
                          FlumaelButton(
                            icon: AppIcons.add,
                            label: effectLabel(l10n, e),
                            style: FlumaelButtonStyle.soft,
                            onTap: () => _turn(n, e, on: true),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          end: [
            EqualizerSection(key: _key('equalizer'), s: s),
            SettingsSection(
              key: _key('speed'),
              title: l10n.settingsSpeedPitchTitle,
              action: l10n.settingsPedalReset,
              onAction: s.playbackRate != 1 || s.playbackSemitones != 0
                  ? () {
                      n.setPlaybackRate(1);
                      n.setPlaybackSemitones(0);
                    }
                  : null,
              rows: [
                SliderRow(
                  leading: const IconMark(AppIcons.speed),
                  title: l10n.settingsPlaybackSpeedTitle,
                  value: s.playbackRate,
                  min: 0.5,
                  max: 2,
                  divisions: 15,
                  format: (v) => '${one(v)}×',
                  onChangeEnd: n.setPlaybackRate,
                ),
                SliderRow(
                  key: _key('pitch'),
                  leading: const IconMark(AppIcons.piano),
                  title: l10n.commonPitch,
                  description: l10n.settingsPlaybackPitchSubtitle,
                  value: s.playbackSemitones.toDouble(),
                  min: -12,
                  max: 12,
                  divisions: 24,
                  format: (v) => sgn(v.round()),
                  onChangeEnd: (v) => n.setPlaybackSemitones(v.round()),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static Future<void> _turn(
    PlaybackSettingsController n,
    SoundEffect effect, {
    required bool on,
  }) => switch (effect) {
    SoundEffect.sameVolume => n.setReplayGainMode(
      on ? ReplayGainMode.auto : ReplayGainMode.none,
    ),
    SoundEffect.headphones => n.setCrossfeedEnabled(on),
    SoundEffect.night => n.setDrcEnabled(on),
    SoundEffect.steady => n.setLoudnormEnabled(on),
    SoundEffect.stereo => n.setExtraStereoEnabled(on),
    SoundEffect.detail => n.setCrystalizerEnabled(on),
    SoundEffect.mono => n.setMonoEnabled(on),
  };

  /// What [effect] is called where a link asks for it.
  static String _sectionOf(SoundEffect effect) => switch (effect) {
    SoundEffect.sameVolume => 'replaygain',
    SoundEffect.headphones => 'filters',
    SoundEffect.night => 'compressor',
    SoundEffect.steady => 'loudness',
    SoundEffect.stereo => 'stereo',
    SoundEffect.detail => 'crystalizer',
    SoundEffect.mono => 'mono',
  };

  Widget _row(
    AppLocalizations l10n,
    PlaybackSettings s,
    PlaybackSettingsController n,
    SoundEffect effect,
  ) {
    final (:steps, :byHand) = _strength(l10n, s, n, effect);
    return EffectRow(
      key: _key(_sectionOf(effect)),
      title: effectLabel(l10n, effect),
      description: effectBody(l10n, effect),
      value: effectOn(s, effect),
      onChanged: (on) => _turn(n, effect, on: on),
      steps: steps,
      byHand: byHand,
    );
  }

  /// How strong [effect] can be: in steps, and by its figures.
  ({List<EffectStep> steps, List<Widget> byHand}) _strength(
    AppLocalizations l10n,
    PlaybackSettings s,
    PlaybackSettingsController n,
    SoundEffect effect,
  ) {
    String sgn(num v) => '${v > 0 ? '+' : ''}$v';
    String one(double v) => v.toStringAsFixed(1);
    final strengths = [l10n.effectLight, l10n.effectMedium, l10n.effectStrong];

    /// The three steps of an effect from the figures of each.
    List<EffectStep> steps<T>(
      List<String> labels,
      List<T> values, {
      required T now,
      required void Function(T) set,
    }) => [
      for (final (i, v) in values.indexed)
        (label: labels[i], chosen: v == now, set: () => set(v)),
    ];

    return switch (effect) {
      SoundEffect.sameVolume => (
        steps: [
          for (final m in const [
            ReplayGainMode.auto,
            ReplayGainMode.track,
            ReplayGainMode.album,
          ])
            (
              label: m == ReplayGainMode.auto
                  ? l10n.effectAuto
                  : replayGainLabel(l10n, m),
              chosen: m == s.replaygainMode,
              set: () => n.setReplayGainMode(m),
            ),
        ],
        byHand: [
          SliderRow(
            title: l10n.settingsPlaybackReplayGainPreampTitle,
            value: s.replaygainPreamp,
            min: -15,
            max: 15,
            divisions: 30,
            format: (v) => '${sgn(v.round())} dB',
            onChangeEnd: n.setReplayGainPreamp,
          ),
          SliderRow(
            title: l10n.settingsPlaybackReplayGainFallbackTitle,
            value: s.replaygainFallback,
            min: -15,
            max: 15,
            divisions: 30,
            format: (v) => '${sgn(v.round())} dB',
            onChangeEnd: n.setReplayGainFallback,
          ),
          Row(
            children: [
              Expanded(
                child: ExcludeSemantics(
                  child: SettingWords(
                    title: l10n.settingsPlaybackReplayGainClipTitle,
                  ),
                ),
              ),
              const SizedBox(width: FlumaelTokens.controlGap),
              FlumaelSwitch(
                value: s.replaygainClip,
                onChanged: n.setReplayGainClip,
                semanticLabel: l10n.settingsPlaybackReplayGainClipTitle,
              ),
            ],
          ),
        ],
      ),
      SoundEffect.steady => (
        steps: steps(
          [l10n.effectQuiet, l10n.effectMedium, l10n.effectLoud],
          const [-20.0, -16.0, -12.0],
          now: s.loudnormIntegratedLoudness,
          set: n.setLoudnormIntegratedLoudness,
        ),
        byHand: [
          SliderRow(
            title: l10n.settingsPlaybackLoudnessIntegratedTitle,
            value: s.loudnormIntegratedLoudness,
            min: -70,
            max: -5,
            divisions: 65,
            format: (v) => '${v.round()} LUFS',
            onChangeEnd: n.setLoudnormIntegratedLoudness,
          ),
          SliderRow(
            title: l10n.settingsPlaybackLoudnessTruePeakTitle,
            value: s.loudnormTruePeak,
            min: -9,
            max: 0,
            divisions: 18,
            format: (v) => '${one(v)} dBTP',
            onChangeEnd: n.setLoudnormTruePeak,
          ),
          SliderRow(
            title: l10n.settingsPlaybackLoudnessRangeTitle,
            value: s.loudnormLRA,
            min: 1,
            max: 50,
            divisions: 49,
            format: (v) => '${v.round()} LU',
            onChangeEnd: n.setLoudnormLRA,
          ),
        ],
      ),
      SoundEffect.night => (
        steps: steps(
          strengths,
          const [(-16.0, 2.0), (-20.0, 4.0), (-30.0, 8.0)],
          now: (s.drcThreshold, s.drcRatio),
          set: (v) {
            n.setDrcThreshold(v.$1);
            n.setDrcRatio(v.$2);
          },
        ),
        byHand: [
          SliderRow(
            title: l10n.settingsPlaybackCompressorThresholdTitle,
            value: s.drcThreshold,
            min: -60,
            max: 0,
            divisions: 60,
            format: (v) => '${v.round()} dB',
            onChangeEnd: n.setDrcThreshold,
          ),
          SliderRow(
            title: l10n.settingsPlaybackCompressorRatioTitle,
            value: s.drcRatio,
            min: 1,
            max: 20,
            divisions: 19,
            format: (v) => '${v.round()}:1',
            onChangeEnd: n.setDrcRatio,
          ),
          SliderRow(
            title: l10n.settingsPlaybackCompressorAttackTitle,
            value: s.drcAttack.toDouble(),
            min: 5,
            max: 500,
            divisions: 99,
            format: (v) => '${v.round()} ms',
            onChangeEnd: (v) => n.setDrcAttack(v.round()),
          ),
          SliderRow(
            title: l10n.settingsPlaybackCompressorReleaseTitle,
            value: s.drcRelease.toDouble(),
            min: 5,
            max: 1000,
            divisions: 199,
            format: (v) => '${v.round()} ms',
            onChangeEnd: (v) => n.setDrcRelease(v.round()),
          ),
        ],
      ),
      SoundEffect.detail => (
        steps: steps(
          strengths,
          const [1.0, 2.0, 3.5],
          now: s.crystalizerIntensity,
          set: n.setCrystalizerIntensity,
        ),
        byHand: [
          SliderRow(
            title: l10n.settingsPlaybackCrystalizerIntensityTitle,
            value: s.crystalizerIntensity,
            min: 0,
            max: 4,
            divisions: 40,
            format: one,
            onChangeEnd: n.setCrystalizerIntensity,
          ),
        ],
      ),
      SoundEffect.stereo => (
        steps: steps(
          strengths,
          const [1.5, 2.0, 3.0],
          now: s.extraStereoAmount,
          set: n.setExtraStereoAmount,
        ),
        byHand: [
          SliderRow(
            title: l10n.settingsPlaybackStereoWidthTitle,
            value: s.extraStereoAmount,
            min: 1,
            max: 4,
            divisions: 30,
            format: (v) => '${one(v)}×',
            onChangeEnd: n.setExtraStereoAmount,
          ),
        ],
      ),
      SoundEffect.headphones ||
      SoundEffect.mono => (steps: const [], byHand: const []),
    };
  }
}
