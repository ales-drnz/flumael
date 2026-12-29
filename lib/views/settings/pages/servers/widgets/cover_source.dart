import 'package:flumael/infrastructure/servers/shared/indexing/indexing_options.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The indexing's option and what it does.
List<Widget> indexingRows(
  AppLocalizations l10n,
  IndexingOptions options,
  ValueChanged<IndexingOptions> onChanged,
) => [
  SwitchRow(
    title: l10n.settingsServersPreferFolderImages,
    description: l10n.settingsServersPreferFolderImagesSubtitle,
    value: options.preferFolderImages,
    onChanged: (v) => onChanged(options.copyWith(preferFolderImages: v)),
  ),
  CoverSource(preferFolderImages: options.preferFolderImages),
];

/// What the option does: the picture beside the songs and the one inside
/// them, and which of the two is the cover.
class CoverSource extends StatelessWidget {
  final bool preferFolderImages;

  const CoverSource({super.key, required this.preferFolderImages});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: FlumaelTokens.itemGap),
    child: Row(
      spacing: FlumaelTokens.inlineGap,
      children: [
        Expanded(
          child: _Place(
            icon: AppIcons.image,
            name: 'cover.jpg',
            used: preferFolderImages,
          ),
        ),
        Expanded(
          child: _Place(
            icon: AppIcons.music_note,
            name: '01 Song.flac',
            used: !preferFolderImages,
          ),
        ),
      ],
    ),
  );
}

class _Place extends StatelessWidget {
  final IconData icon;
  final String name;
  final bool used;

  const _Place({required this.icon, required this.name, required this.used});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final ink = used ? t.onSecondaryContainer : t.ink;
    return AnimatedContainer(
      duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
      padding: const EdgeInsets.all(FlumaelTokens.itemGap),
      decoration: BoxDecoration(
        color: used ? t.secondaryContainer : FillLevel.control(context),
        borderRadius: BorderRadius.circular(FlumaelShape.l),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 24, color: ink),
          const SizedBox(height: FlumaelTokens.controlGap),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.labelL(color: ink),
          ),
          Text(
            used
                ? l10n.settingsServersCoverUsed
                : l10n.settingsServersCoverElse,
            style: FlumaelTokens.meta(color: used ? ink : t.inkMuted),
          ),
        ],
      ),
    );
  }
}
