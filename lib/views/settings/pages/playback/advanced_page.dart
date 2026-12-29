import 'dart:io';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/output_device_provider.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/rows/single_choice.dart';
import 'package:flumael/views/settings/widgets/setting_controls.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Output: the device the sound goes to, and at which sample rate.
class AdvancedPage extends ConsumerWidget {
  const AdvancedPage({super.key});

  /// Whether the device is chosen here, and not by the system.
  static bool get choosesDevice => !Platform.isAndroid && !Platform.isIOS;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(playbackSettingsControllerProvider);
    final n = ref.read(playbackSettingsControllerProvider.notifier);

    return SettingsPage(
      title: l10n.settingsOutputTitle,
      sections: [
        SettingsColumns(
          start: [
            SettingsSection(
              title: l10n.settingsPlaybackOutputDeviceSection,
              rows: [
                if (choosesDevice) ...[
                  ...ref
                      .watch(audioDevicesProvider)
                      .when(
                        data: (list) {
                          final inUse = outputInUse(s.audioDevice, list);
                          return [
                            for (final d in list)
                              ChoiceRow(
                                leading: const IconMark(AppIcons.speaker),
                                title: outputName(l10n, d.name, list),
                                description: d.name == 'auto' ? null : d.name,
                                selected: d.name == inUse,
                                onTap: () => n.setAudioDevice(d.name),
                              ),
                          ];
                        },
                        loading: () => const [ShortWait()],
                        error: (_, _) => [
                          ChoiceRow(
                            leading: const IconMark(AppIcons.speaker),
                            title: outputName(l10n, s.audioDevice, const []),
                            selected: true,
                            onTap: () => n.setAudioDevice(s.audioDevice),
                          ),
                        ],
                      ),
                  SwitchRow(
                    leading: const IconMark(AppIcons.lock),
                    title: l10n.settingsPlaybackExclusiveModeTitle,
                    description: l10n.settingsPlaybackExclusiveModeSubtitle,
                    value: s.audioExclusive,
                    onChanged: n.setAudioExclusive,
                  ),
                ],
              ],
              footnote: choosesDevice ? null : l10n.settingsOutputDesktopOnly,
            ),
          ],
          end: [
            SettingsSection(
              title: l10n.settingsOutputSignalSection,
              rows: [
                SettingRow(
                  leading: const IconMark(AppIcons.graphic_eq),
                  title: l10n.settingsPlaybackSampleRateTitle,
                  description: l10n.settingsOutputRateAuto,
                  control: SingleChoice<AudioOutputSampleRate>(
                    options: [
                      // Automatic first, then from CD upwards.
                      (AudioOutputSampleRate.auto, l10n.commonAuto),
                      for (final r in AudioOutputSampleRate.values.reversed)
                        if (r != AudioOutputSampleRate.auto)
                          (r, sampleRateLabel(l10n, r)),
                    ],
                    selected: s.audioOutputSampleRate,
                    onSelected: n.setAudioOutputSampleRate,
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
