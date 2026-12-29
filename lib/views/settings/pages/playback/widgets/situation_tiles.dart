import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/models/listening_situation.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The ways of listening, one of which is always chosen.
class SituationTiles extends StatelessWidget {
  final ListeningSituation selected;

  /// Whether nothing is done to the sound in one of them.
  final bool Function(ListeningSituation situation) plain;
  final ValueChanged<ListeningSituation> onSelected;

  const SituationTiles({
    super.key,
    required this.selected,
    required this.plain,
    required this.onSelected,
  });

  static const double _threeFrom = 560;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final columns =
          c.maxWidth >= MediaQuery.textScalerOf(context).scale(_threeFrom)
          ? 3
          : 2;
      const all = ListeningSituation.values;
      return Column(
        spacing: FlumaelTokens.inlineGap,
        children: [
          for (var row = 0; row < all.length; row += columns)
            // Those of a row are as tall as the tallest.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FlumaelTokens.inlineGap,
                children: [
                  for (final situation in all.skip(row).take(columns))
                    Expanded(
                      child: _Tile(
                        situation,
                        plain: plain(situation),
                        selected: situation == selected,
                        onTap: () => onSelected(situation),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _Tile extends StatelessWidget {
  final ListeningSituation situation;
  final bool plain;
  final bool selected;
  final VoidCallback onTap;

  const _Tile(
    this.situation, {
    required this.plain,
    required this.selected,
    required this.onTap,
  });

  static const double _pad = 20;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final ink = selected ? t.onPrimary : t.ink;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        child: Pressable(
          onTap: onTap,
          selected: selected,
          shape: const ControlShape.rounded(FlumaelShape.pane),
          pressedShape: const ControlShape.rounded(FlumaelShape.lPlus),
          pressedScale: FlumaelTokens.pressLarge,
          fill: selected ? t.primary : FillLevel.segment(context),
          overlayColor: ink,
          child: Padding(
            padding: const EdgeInsets.all(_pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(situationIcon(situation), size: 32, color: ink),
                const SizedBox(height: 28),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      situationLabel(l10n, situation),
                      style: FlumaelTokens.titleM(color: ink),
                    ),
                    Text(
                      situationBody(l10n, situation, plain: plain),
                      style: FlumaelTokens.meta(
                        color: selected ? t.onPrimary : t.inkMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

IconData situationIcon(ListeningSituation situation) => switch (situation) {
  ListeningSituation.asRecorded => AppIcons.music_note,
  ListeningSituation.headphones => AppIcons.headphones,
  ListeningSituation.night => AppIcons.bedtime,
  ListeningSituation.noise => AppIcons.directions_car,
  ListeningSituation.smallSpeakers => AppIcons.speaker,
  ListeningSituation.oneEar => AppIcons.hearing,
};
