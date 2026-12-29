import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/playback/widgets/eq_bands.dart';
import 'package:flumael/views/settings/widgets/segments.dart';
import 'package:flumael/views/settings/widgets/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _bands = ['31', '62', '125', '250', '500', '1k', '2k', '4k', '8k', '16k'];

/// The switch, the presets by name, and the bands.
class EqualizerSection extends ConsumerWidget {
  final PlaybackSettings s;

  const EqualizerSection({super.key, required this.s});

  /// A preset asked for with the equalizer off turns it on.
  Future<void> _choose(WidgetRef ref, String id) async {
    final n = ref.read(playbackSettingsControllerProvider.notifier);
    await n.setEqProfile(id);
    if (!s.eqEnabled) await n.setEqEnabled(true);
  }

  String? _nameError(AppLocalizations l10n, String name, [String? except]) {
    if (name.isEmpty) return l10n.settingsEqPresetEmpty;
    final taken = s.eqProfileIds.any(
      (id) =>
          id != except &&
          (id.toLowerCase() == name.toLowerCase() ||
              eqPresetLabel(l10n, id).toLowerCase() == name.toLowerCase()),
    );
    return taken ? l10n.settingsEqPresetExists : null;
  }

  Future<void> _newPreset(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final name = await showTextInputSheet(
      context,
      title: l10n.settingsPlaybackNewPresetTitle,
      label: l10n.settingsPlaybackPresetNameHint,
      confirmLabel: l10n.commonCreate,
      validate: (v) => _nameError(l10n, v),
    );
    if (name != null) {
      await ref
          .read(playbackSettingsControllerProvider.notifier)
          .addEqProfile(name);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final n = ref.read(playbackSettingsControllerProvider.notifier);
    final factory = s.factoryGains;
    final modified = [
      for (final (i, gain) in s.eqGains.indexed)
        (gain - factory[i]).abs() > 0.01,
    ].contains(true);
    final on = s.eqEnabled;

    return SettingsSection(
      rows: [
        SwitchRow(
          leading: const IconMark(AppIcons.equalizer),
          title: l10n.commonEqualizer,
          description: on
              ? modified && isFactoryPreset(s.eqProfileId)
                    ? l10n.settingsEqByHand
                    : eqPresetLabel(l10n, s.eqProfileId)
              : l10n.settingsEqBody,
          value: on,
          onChanged: n.setEqEnabled,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: FlumaelTokens.boxPad),
          child: _Presets(s: s, onSelected: (id) => _choose(ref, id)),
        ),
        Container(
          height: 288,
          padding: const EdgeInsets.symmetric(vertical: FlumaelTokens.boxPad),
          child: EqBands(
            gains: s.eqGains,
            bands: _bands,
            enabled: on,
            onChangeEnd: n.setEqGains,
          ),
        ),
      ],
      buttons: [
        FlumaelButton(
          style: FlumaelButtonStyle.soft,
          size: ControlSize.s,
          label: l10n.settingsEqNewPreset,
          onTap: on ? () => _newPreset(context, ref) : null,
        ),
        FlumaelButton(
          style: FlumaelButtonStyle.soft,
          size: ControlSize.s,
          label: l10n.settingsEqManagePresets,
          onTap: on
              ? () => showFlumaelSheet<void>(
                  context,
                  builder: (_) => _PresetManager(nameError: _nameError),
                )
              : null,
        ),
        if (modified)
          FlumaelButton(
            style: FlumaelButtonStyle.soft,
            size: ControlSize.s,
            label: l10n.settingsEqReset(eqPresetLabel(l10n, s.eqProfileId)),
            onTap: on ? n.resetEqGains : null,
          ),
      ],
    );
  }
}

/// The presets' names: as many in a row as leaves the app's own in whole
/// rows.
class _Presets extends StatelessWidget {
  final PlaybackSettings s;
  final ValueChanged<String> onSelected;

  const _Presets({required this.s, required this.onSelected});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const gap = FlumaelTokens.inlineGap;
      final columns = c.maxWidth >= 560 ? 6 : 3;
      final width = (c.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final id in s.eqProfileIds)
            SizedBox(
              // Not a hair more than the row has.
              width: width - 0.01,
              child: _PresetTile(
                name: eqPresetLabel(AppLocalizations.of(context), id),
                selected: s.eqEnabled && id == s.eqProfileId,
                onTap: () => onSelected(id),
              ),
            ),
        ],
      );
    },
  );
}

class _PresetTile extends StatelessWidget {
  final String name;
  final bool selected;
  final VoidCallback onTap;

  const _PresetTile({
    required this.name,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final ink = selected ? t.onPrimary : t.ink;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        child: Pressable(
          onTap: onTap,
          selected: selected,
          shape: selected
              ? const ControlShape.rounded(FlumaelShape.l)
              : const ControlShape.pill(),
          pressedShape: const ControlShape.rounded(FlumaelShape.m),
          fill: selected ? t.primary : FillLevel.control(context),
          overlayColor: ink,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: FlumaelTokens.controlL,
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: FlumaelTokens.inlineGap,
            ),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FlumaelTokens.labelM(color: ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reorder all presets; rename and delete the user's own.
class _PresetManager extends ConsumerWidget {
  final String? Function(AppLocalizations, String, [String?]) nameError;

  const _PresetManager({required this.nameError});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(playbackSettingsControllerProvider);
    final n = ref.read(playbackSettingsControllerProvider.notifier);
    return FlumaelSheetBody(
      title: l10n.settingsEqualizerPresetsTitle,
      message: l10n.settingsEqManageHint,
      body: ReorderSegments(
        count: s.eqProfileIds.length,
        keyOf: (i) => ValueKey(s.eqProfileIds[i]),
        onReorder: n.reorderEqProfiles,
        rowBuilder: (context, i) => Row(
          children: [
            ReorderableDragStartListener(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(right: FlumaelTokens.controlGap),
                child: Icon(AppIcons.drag_indicator, color: t.inkMuted),
              ),
            ),
            Expanded(
              child: Text(
                eqPresetLabel(l10n, s.eqProfileIds[i]),
                style: FlumaelTokens.titleM(color: t.ink),
              ),
            ),
            if (!isFactoryPreset(s.eqProfileIds[i])) ...[
              FlumaelIconButton(
                tooltip: l10n.settingsPlaybackRenamePresetTooltip,
                icon: AppIcons.edit,
                size: FlumaelTokens.controlS,
                onTap: () async {
                  final old = s.eqProfileIds[i];
                  final name = await showTextInputSheet(
                    context,
                    title: l10n.settingsPlaybackRenamePresetTitle,
                    label: l10n.settingsPlaybackPresetNameHint,
                    initial: old,
                    confirmLabel: l10n.commonRename,
                    validate: (v) => nameError(l10n, v, old),
                  );
                  if (name != null && name != old) {
                    await n.renameEqProfile(old, name);
                  }
                },
              ),
              FlumaelIconButton(
                tooltip: l10n.settingsPlaybackDeletePresetTooltip,
                icon: AppIcons.delete,
                color: t.danger,
                size: FlumaelTokens.controlS,
                onTap: () async {
                  final id = s.eqProfileIds[i];
                  final ok = await showDestructiveConfirm(
                    context,
                    title: l10n.settingsPlaybackDeletePresetTitle,
                    message: l10n.settingsPlaybackDeletePresetMessage(id),
                    confirmLabel: l10n.commonDelete,
                  );
                  if (ok) await n.deleteEqProfile(id);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
