import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/suggestions.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_handler.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/collection/suggestion_shelf.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/providers/home_taste.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Something the user is fond of in its own colour, with its radio, and
/// beside it albums that go with it. The [at]th of the day.
class BecauseSection extends ConsumerWidget {
  final int at;

  const BecauseSection({super.key, required this.at});

  /// Round the covers, whose corners are concentric with the box's.
  static const double _pad = FlumaelShape.pane - FlumaelShape.cover;
  static const double _gap = FlumaelTokens.inlineGap;

  /// A cover's side, about.
  static const double _side = 152;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(becauseProvider);
    final it = all.value?.elementAtOrNull(at);
    if (it == null && !all.isLoading) return const SizedBox.shrink();
    final wide = context.isWide;
    final text = CoverMetrics.textExtent(MediaQuery.textScalerOf(context));
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
      child: LayoutBuilder(
        builder: (context, c) {
          final who = wide ? (c.maxWidth * 0.26).clamp(200.0, 264.0) : 0.0;
          final room = c.maxWidth - who - (wide ? _gap : 0) - 2 * _pad;
          final known = it?.items.length ?? 4;
          final int columns = wide
              ? ((room + CoverMetrics.gap) / (_side + CoverMetrics.gap))
                    .round()
                    .clamp(2, math.min(6, known))
                    .toInt()
              : 2;
          final rows = wide || known < 4 ? 1 : 2;
          final side = (room - (columns - 1) * CoverMetrics.gap) / columns;
          final height =
              2 * _pad + rows * (side + text) + (rows - 1) * CoverMetrics.gap;
          final covers = Container(
            height: height,
            padding: const EdgeInsets.all(_pad),
            decoration: BoxDecoration(
              color: FlumaelTokens.of(context).surfaceContainer,
              borderRadius: BorderRadius.circular(FlumaelShape.pane),
            ),
            child: FillLevel(
              surface: FillSurface.segment,
              child: Column(
                spacing: CoverMetrics.gap,
                children: [
                  for (var r = 0; r < rows; r++)
                    Row(
                      spacing: CoverMetrics.gap,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = r * columns; i < (r + 1) * columns; i++)
                          SizedBox(
                            width: side,
                            height: side + text,
                            child: it == null
                                ? const LoadingCover()
                                : CoverCard(
                                    key: ValueKey(it.items[i].id),
                                    entity: it.items[i],
                                    sign: SignShow.adding,
                                    onSetAside: ref.watch(collectingProvider)
                                        ? () => setAside(
                                            context,
                                            ref,
                                            it.items[i],
                                          )
                                        : null,
                                  ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          );
          final card = it == null
              ? const LoadingBlock(radius: FlumaelShape.pane)
              : _Who(it, wide: wide);
          return wide
              ? Row(
                  spacing: _gap,
                  children: [
                    SizedBox(width: who, height: height, child: card),
                    Expanded(child: covers),
                  ],
                )
              : Column(
                  spacing: _gap,
                  children: [
                    SizedBox(
                      height: _Who.lowFor(context),
                      width: double.infinity,
                      child: card,
                    ),
                    covers,
                  ],
                );
        },
      ),
    );
  }
}

/// Whose music it goes with.
class _Who extends ConsumerWidget {
  final Suggestions of;
  final bool wide;

  const _Who(this.of, {required this.wide});

  static const double _pad = 16;
  static const double _picture = 88;
  static const double _small = 64;

  /// Smaller, it says nothing.
  static const double _least = 32;

  /// How tall it is over the covers, on a phone.
  static double lowFor(BuildContext context) => math.max(
    _small + 2 * _pad,
    MediaQuery.textScalerOf(context).scale(20 + 28) + 2 * _pad,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final entity = of.because;
    final artwork = entity.toArtworkRef(ref.watch(currentServerIdProvider));
    final artist = entity.type == MediaItemType.artist;
    return AppMenuRegion(
      contextMenuBuilder: (context) =>
          EntityMenu.buildItems(context: context, ref: ref, entity: entity),
      child: CoverScope.surface(
        artwork: artwork,
        child: Builder(
          builder: (context) {
            final t = FlumaelTokens.of(context);
            final picture = wide ? _picture : _small;
            // Over the covers it goes round its picture.
            final corner = wide
                ? FlumaelShape.pane
                : artist
                ? lowFor(context) / 2
                : artworkBorderRadius(picture) + _pad;
            Widget cover(double side) => CommonImage(
              artwork: artwork,
              placeholderIcon: entityIcon(entity),
              shape: artist ? BoxShape.circle : BoxShape.rectangle,
              width: side,
              height: side,
            );
            final radio = FlumaelIconButton(
              icon: AppIcons.play_arrow,
              filled: true,
              tooltip: l10n.menuStartRadio,
              onTap: () => unawaited(
                EntityMenuHandler.handleAction(
                  context: context,
                  ref: ref,
                  entity: entity,
                  action: 'radio',
                  isFavorite: entity.isFavorite ?? false,
                ),
              ),
            );
            final words = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: wide
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  ref.watch(collectingProvider)
                      ? l10n.homeBecauseHave
                      : l10n.homeBecausePlayed,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.meta(color: t.inkMuted),
                ),
                TitleText(
                  entity.name,
                  role: TitleRole.section,
                  maxLines: wide ? 2 : 1,
                  textAlign: wide ? TextAlign.center : null,
                ),
              ],
            );
            return Pressable(
              onTap: () => openEntity(context, entity),
              shape: ControlShape.rounded(corner),
              pressedScale: FlumaelTokens.pressLarge,
              fill: t.ground,
              overlayColor: t.ink,
              child: Padding(
                padding: const EdgeInsets.all(_pad),
                child: wide
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        spacing: FlumaelTokens.inlineGap,
                        children: [
                          // It gives way to the words where the covers beside
                          // it are low.
                          Flexible(
                            child: LayoutBuilder(
                              builder: (context, c) => c.maxHeight < _least
                                  ? const SizedBox.shrink()
                                  : cover(math.min(picture, c.maxHeight)),
                            ),
                          ),
                          SizedBox(width: double.infinity, child: words),
                          radio,
                        ],
                      )
                    : Row(
                        spacing: FlumaelTokens.itemGap,
                        children: [
                          cover(picture),
                          Expanded(child: words),
                          radio,
                        ],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}
