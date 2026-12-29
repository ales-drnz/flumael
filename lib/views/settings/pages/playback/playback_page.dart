import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/output_device_provider.dart';
import 'package:flumael/player/providers/lyrics_settings_provider.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/rows/single_choice.dart';
import 'package:flumael/views/settings/pages/playback/advanced_page.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart' show Device;

/// Settings → Playback: quality, transcoding, lyrics, and the doors to the
/// equalizer and to the output.
///
/// The transcoding options appear only when the server in use transcodes;
/// elsewhere a note says why they are missing.
class PlaybackPage extends ConsumerStatefulWidget {
  /// `streaming`, `downloads` or `transcoding`: brought into view on open.
  final String? section;

  const PlaybackPage({super.key, this.section});

  @override
  ConsumerState<PlaybackPage> createState() => _PlaybackPageState();
}

class _PlaybackPageState extends ConsumerState<PlaybackPage> {
  final _keys = {
    'streaming': GlobalKey(),
    'downloads': GlobalKey(),
    'transcoding': GlobalKey(),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(playbackSettingsControllerProvider);
    final n = ref.read(playbackSettingsControllerProvider.notifier);
    final server = ref.watch(
      musicServiceControllerProvider.select((s) => s.value?.currentServer),
    );
    // A phone's output is the system's.
    final outputs = AdvancedPage.choosesDevice
        ? ref.watch(audioDevicesProvider).value ?? const <Device>[]
        : const <Device>[];
    final transcodes = server?.type == 'plex' || server?.type == 'jellyfin';

    Widget quality(
      IconData icon,
      String title,
      String description,
      AudioQuality value,
      ValueChanged<AudioQuality> onSelected, {
      Key? key,
    }) {
      final steps = [
        for (final q in AudioQuality.values)
          if (q == value || AudioQuality.offered.contains(q))
            (q, qualityStep(l10n, q)),
      ];
      return SettingRow(
        key: key,
        leading: IconMark(icon),
        title: title,
        description: '$description, ${qualityLabel(l10n, value)}',
        control: FlumaelSegmented<AudioQuality>(
          segments: steps,
          selected: value,
          onSelected: onSelected,
        ),
        // The short steps share a phone's line.
        stacked: FlumaelSegmented<AudioQuality>(
          segments: steps,
          selected: value,
          onSelected: onSelected,
          expand: true,
        ),
      );
    }

    return SettingsPage(
      title: l10n.settingsPlaybackTitle,
      focus: _keys[widget.section],
      sections: [
        SettingsColumns(
          start: [
            SettingsSection(
              key: _keys['streaming'],
              title: l10n.settingsPlaybackQualitySection,
              rows: [
                quality(
                  AppIcons.wifi,
                  l10n.settingsPlaybackWifiTitle,
                  l10n.settingsPlaybackWifiSubtitle,
                  s.wifiQuality,
                  n.setWifiQuality,
                ),
                // A computer has no mobile data of its own.
                if (defaultTargetPlatform
                    case TargetPlatform.android || TargetPlatform.iOS)
                  quality(
                    AppIcons.signal_cellular_alt,
                    l10n.settingsPlaybackMobileTitle,
                    l10n.settingsPlaybackMobileSubtitle,
                    s.mobileQuality,
                    n.setMobileQuality,
                  ),
                quality(
                  key: _keys['downloads'],
                  AppIcons.download,
                  l10n.settingsPlaybackDownloadQualityTitle,
                  l10n.settingsPlaybackDownloadSubtitle,
                  s.downloadQuality,
                  n.setDownloadQuality,
                ),
              ],
              footnote: l10n.settingsPlaybackOriginalFootnote,
            ),
            SettingsSection(
              title: l10n.settingsPlaybackSoundSection,
              rows: [
                SettingRow(
                  leading: const IconMark(AppIcons.equalizer),
                  title: l10n.settingsEffectsCardTitle,
                  description: l10n.settingsEffectsCardSummary(
                    situationLabel(l10n, s.situation),
                    activeEffectCount(s),
                  ),
                  onTap: () => context.pushNamed('settings_audio_effects'),
                ),
                SettingRow(
                  leading: const IconMark(AppIcons.speaker),
                  title: l10n.settingsOutputTitle,
                  description: AdvancedPage.choosesDevice
                      ? l10n.settingsOutputCardSummary
                      : l10n.settingsPlaybackSampleRateTitle,
                  value: AdvancedPage.choosesDevice
                      ? outputName(
                          l10n,
                          outputInUse(s.audioDevice, outputs),
                          outputs,
                        )
                      : sampleRateLabel(l10n, s.audioOutputSampleRate),
                  onTap: () => context.pushNamed('settings_advanced'),
                ),
              ],
            ),
          ],
          end: [
            SettingsSection(
              key: _keys['transcoding'],
              title: l10n.settingsPlaybackTranscodingSection,
              note: server?.name,
              rows: [
                if (transcodes) ...[
                  SettingRow(
                    leading: const IconMark(AppIcons.audio_file),
                    title: l10n.settingsPlaybackTranscodingCodecTitle,
                    description: l10n.settingsPlaybackTranscodingCodecSubtitle,
                    control: FlumaelSegmented<AudioCodec>(
                      segments: [
                        for (final c in AudioCodec.values) (c, c.label),
                      ],
                      selected: s.transcodingCodec,
                      onSelected: n.setTranscodingCodec,
                    ),
                  ),
                  SettingRow(
                    leading: const IconMark(AppIcons.speed),
                    title: l10n.settingsPlaybackTranscodingBitrateTitle,
                    description: s.transcodingBitrate == TranscodingBitrate.auto
                        ? l10n.settingsPlaybackTranscodingBitrateAuto
                        : l10n.settingsPlaybackTranscodingBitrateCeiling(
                            s.transcodingBitrate.label,
                          ),
                    control: FlumaelSegmented<TranscodingBitrate>(
                      segments: [
                        for (final b in TranscodingBitrate.values)
                          (
                            b,
                            switch (b.bitrate) {
                              null => l10n.commonAuto,
                              final most => '${most ~/ 1000}',
                            },
                          ),
                      ],
                      selected: s.transcodingBitrate,
                      onSelected: n.setTranscodingBitrate,
                    ),
                  ),
                  // Jellyfin always streams HLS: the container is Plex's choice.
                  if (server?.type == 'plex')
                    SettingRow(
                      leading: const IconMark(AppIcons.inventory_2),
                      title: l10n.settingsPlaybackTranscodingContainerTitle,
                      description: l10n.settingsPlaybackContainerPlexOnly,
                      control: FlumaelSegmented<TranscodingContainer>(
                        segments: [
                          for (final c in TranscodingContainer.values)
                            (c, c.label),
                        ],
                        selected: s.transcodingContainer,
                        onSelected: n.setTranscodingContainer,
                      ),
                    ),
                ],
              ],
              footnote: transcodes
                  ? null
                  : server == null
                  ? l10n.settingsPlaybackTranscodingNoServer
                  : l10n.settingsPlaybackTranscodingNote(server.name),
            ),
            SettingsSection(
              title: l10n.settingsPlaybackLyricsSection,
              rows: [
                SettingRow(
                  leading: const IconMark(AppIcons.translate),
                  title: l10n.settingsPlaybackLyricsTranslationTitle,
                  description: l10n.settingsPlaybackLyricsTranslationSubtitle,
                  control: SingleChoice<LyricsTranslationMode>(
                    options: [
                      (
                        LyricsTranslationMode.hidden,
                        l10n.lyricsTranslationHidden,
                      ),
                      (
                        LyricsTranslationMode.below,
                        l10n.lyricsTranslationBelow,
                      ),
                      (
                        LyricsTranslationMode.replace,
                        l10n.lyricsTranslationReplace,
                      ),
                    ],
                    selected: ref.watch(lyricsSettingsProvider),
                    onSelected: ref
                        .read(lyricsSettingsProvider.notifier)
                        .setTranslationMode,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
