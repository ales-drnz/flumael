import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/search_pill.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/piece_flights.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A sheet to choose from the library with: a wall of covers under a field
/// that searches them. The ones [chosen] say so, and it stays open, so as many
/// as wanted are chosen in one go.
class CoverWall extends StatelessWidget {
  final String title;
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool loading;
  final List<MediaEntity> items;

  /// Said where the covers would be when there are none.
  final String empty;
  final bool Function(MediaEntity entity) chosen;

  final ValueChanged<MediaEntity> onTap;

  /// The first place of the wall: a way to make a new one.
  final Widget? first;

  final List<Widget> actions;

  const CoverWall({
    super.key,
    required this.title,
    required this.hint,
    required this.controller,
    required this.onChanged,
    required this.loading,
    required this.items,
    required this.empty,
    required this.chosen,
    required this.onTap,
    this.first,
    required this.actions,
  });

  static const double maxWidth = 760;

  @override
  Widget build(BuildContext context) {
    final before = first == null ? 0 : 1;
    return FlumaelSheetBody(
      title: title,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SearchPill(
            controller: controller,
            hint: hint,
            // A phone's keyboard would cover half the wall.
            autofocus: !context.isPhoneWindow,
            onChanged: onChanged,
          ),
          const SizedBox(height: FlumaelTokens.itemGap),
          SizedBox(
            height: math.min(520, MediaQuery.sizeOf(context).height * 0.52),
            child: !loading && items.isEmpty && first == null
                ? Center(
                    child: Text(
                      empty,
                      textAlign: TextAlign.center,
                      style: FlumaelTokens.body(
                        color: FlumaelTokens.of(context).inkMuted,
                      ),
                    ),
                  )
                : PageInset(
                    inset: 0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(FlumaelShape.cover),
                      child: CustomScrollView(
                        physics: loading
                            ? const NeverScrollableScrollPhysics()
                            : null,
                        slivers: [
                          SliverCoverGrid(
                            maxSide: 140,
                            itemCount: loading ? 12 : items.length + before,
                            itemBuilder: (context, i) {
                              if (i < before) return first!;
                              if (loading) return const _Waiting();
                              final entity = items[i - before];
                              return CoverChoice(
                                key: ValueKey(entity.id),
                                entity: entity,
                                chosen: chosen(entity),
                                onTap: () => onTap(entity),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
      actions: actions,
    );
  }
}

/// The first place of a wall: a plus where a cover would be.
class CoverWallAdd extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const CoverWallAdd({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Pressable(
      onTap: onTap,
      pressedScale: FlumaelTokens.pressLarge,
      builder: (context, states) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: CoverHover(
              active: states.hovered || states.pressed,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(FlumaelShape.cover),
                ),
                child: Icon(AppIcons.add, color: t.ink, size: 32),
              ),
            ),
          ),
          const SizedBox(height: CoverMetrics.titleGap),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CoverMetrics.title(t.ink),
          ),
        ],
      ),
    );
  }
}

/// The shape of a cover that is on its way.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => const Align(
    alignment: Alignment.topCenter,
    child: AspectRatio(
      aspectRatio: 1,
      child: LoadingBlock(radius: FlumaelShape.cover),
    ),
  );
}

/// The cover of an album or a playlist to choose. Chosen, it draws in and a
/// check comes to its corner.
class CoverChoice extends ConsumerWidget {
  final MediaEntity entity;
  final bool chosen;
  final VoidCallback onTap;

  const CoverChoice({
    super.key,
    required this.entity,
    required this.chosen,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final by = entitySubtitle(AppLocalizations.of(context), entity);
    return Pressable(
      onTap: onTap,
      toggled: chosen,
      semanticLabel: '${entity.name}, $by',
      pressedScale: FlumaelTokens.pressLarge,
      builder: (context, states) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ChosenCover(
              entity: entity,
              chosen: chosen,
              active: states.hovered || states.pressed,
            ),
          ),
          const SizedBox(height: CoverMetrics.titleGap),
          Text(
            entity.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CoverMetrics.title(t.ink),
          ),
          Text(
            by,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CoverMetrics.subtitle(t.inkMuted),
          ),
        ],
      ),
    );
  }
}

/// A cover that can be chosen: it draws in, and a check comes to its corner.
/// As large as it is given.
class ChosenCover extends ConsumerWidget {
  final MediaEntity entity;
  final bool chosen;
  final double markSize;

  /// Under the pointer, or held.
  final bool active;

  /// Its picture is there at once, for one that comes by moving.
  final bool whole;

  const ChosenCover({
    super.key,
    required this.entity,
    required this.chosen,
    this.markSize = 36,
    required this.active,
    this.whole = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artist = entity.type == MediaItemType.artist;
    final move = !FlumaelMotion.reduced(context);
    return SpringTo.number(
      value: chosen ? 1 : 0,
      child: PieceSpot(
        id: entity.id,
        picture: entity,
        icon: entityIcon(entity),
        becomes: true,
        outOf: artist ? null : entity.artistId,
        corner: artist ? PieceSpot.round : FlumaelShape.cover,
        child: CoverHover(
          shape: artist
              ? const ControlShape.pill()
              : const ControlShape.rounded(FlumaelShape.cover),
          active: active,
          child: CommonImage(
            artwork: entity.toArtworkRef(ref.watch(currentServerIdProvider)),
            placeholderIcon: entityIcon(entity),
            shape: artist ? BoxShape.circle : BoxShape.rectangle,
            width: double.infinity,
            height: double.infinity,
            disableFade: whole,
          ),
        ),
      ),
      builder: (context, v, cover) => Stack(
        fit: StackFit.expand,
        children: [
          Transform.scale(scale: move ? 1 - 0.1 * v : 1, child: cover),
          if (v > 0)
            Align(
              alignment: Alignment.bottomRight,
              child: Opacity(
                opacity: v.clamp(0, 1),
                child: Transform.scale(
                  scale: move ? v : 1,
                  child: ChosenMark(size: markSize),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The sign of what is chosen, at the corner of its cover.
class ChosenMark extends StatelessWidget {
  final double size;

  const ChosenMark({super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: t.primary, shape: BoxShape.circle),
      child: Icon(AppIcons.check, size: size * 5 / 9, color: t.onPrimary),
    );
  }
}
