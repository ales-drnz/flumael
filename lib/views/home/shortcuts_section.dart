import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/player/widgets/player/source_play.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_handler.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/pin_drag.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/home_section_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The way back to what is listened to, before anything else on Home.
class ShortcutsSection extends ConsumerWidget {
  /// How tall it is where it stands beside the stage: one column, with as many
  /// as fit. Null where it has the page's width.
  final double? beside;

  const ShortcutsSection({super.key, this.beside});

  static const double _gap = 8;

  /// How many there are one under the other: more would be the whole page.
  static const int _alone = 4;

  /// A tile's cover, and the room around it.
  static double _coverOf(BuildContext context) => context.isWide ? 64 : 48;
  static const double _pad = 8;

  /// Concentric with its cover's.
  static double _cornerOf(double cover) => artworkBorderRadius(cover) + _pad;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = shortcutItems(ref);
    final beside = this.beside;
    if (beside != null) return _column(context, items, beside);
    final cover = _coverOf(context);
    // Large text needs the room of a third, and on a phone of the second.
    final large = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final columns = context.isWide
        ? (large ? 2 : 3)
        : large
        ? 1
        : 2;
    final all = items?.length ?? shortcutCount;
    final count = columns == 1 ? math.min(all, _alone) : all;
    // Two lines of a name, at the text scale.
    final height = math.max(
      cover + 2 * _pad,
      MediaQuery.textScalerOf(context).scale(14) * 2.5 + 2 * _pad,
    );
    return SectionFrame(
      title: AppLocalizations.of(context).homeShortcuts,
      child: EvenColumns(
        count: columns,
        gap: _gap,
        children: [
          for (var i = 0; i < count; i++)
            SizedBox(
              height: height,
              child: items == null
                  ? LoadingBlock(radius: _cornerOf(cover))
                  : _Shortcut(entity: items[i], cover: cover),
            ),
        ],
      ),
    );
  }

  Widget _column(
    BuildContext context,
    List<MediaEntity>? items,
    double height,
  ) {
    final least = math.max(
      48.0 + 2 * _pad,
      MediaQuery.textScalerOf(context).scale(14) * 2.5 + 2 * _pad,
    );
    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(AppLocalizations.of(context).homeShortcuts),
          const SizedBox(height: FlumaelTokens.titleGap),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final fit = math.min(
                  items?.length ?? shortcutCount,
                  math.max(1, (c.maxHeight + _gap) ~/ (least + _gap)),
                );
                final tile = math.min(
                  (c.maxHeight - (fit - 1) * _gap) / fit,
                  math.max(least, 64.0 + 2 * _pad),
                );
                final cover = math.min(tile - 2 * _pad, 64.0);
                return Column(
                  spacing: _gap,
                  children: [
                    for (var i = 0; i < fit; i++)
                      SizedBox(
                        height: tile,
                        width: double.infinity,
                        child: items == null
                            ? LoadingBlock(radius: _cornerOf(cover))
                            : _Shortcut(entity: items[i], cover: cover),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Shortcut extends ConsumerWidget {
  final MediaEntity entity;

  /// Its cover's side.
  final double cover;

  const _Shortcut({required this.entity, required this.cover});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = FlumaelTokens.of(context);
    final serverId = ref.watch(currentServerIdProvider);
    final play = SourcePlay.watch(
      ref,
      QueueSource.of(entity),
      // The album the playing track is of, on the server it came from.
      orElse:
          entity.type == MediaItemType.album &&
          ref.watch(
            currentTrackProvider.select((s) {
              final playing = s.value;
              return playing != null &&
                  playing.track.albumId == entity.id &&
                  playing.sourceServerId(serverId) == serverId;
            }),
          ),
    );
    final now = play.now;
    final t = now
        ? FlumaelTokens.cover(
            ref.watch(playerFieldColorProvider),
            page.brightness,
          ).onContainer
        : page;
    final circle = entity.type == MediaItemType.artist;
    return AppMenuRegion(
      contextMenuBuilder: (context) =>
          EntityMenu.buildItems(context: context, ref: ref, entity: entity),
      child: PinDrag(
        item: entity,
        child: TokenScope(
          tokens: t,
          child: Pressable(
            onTap: () => openEntity(context, entity),
            fill: now ? t.ground : page.surfaceContainer,
            overlayColor: t.ink,
            // Half a circle round an artist's picture.
            shape: circle
                ? const ControlShape.pill()
                : ControlShape.rounded(ShortcutsSection._cornerOf(cover)),
            pressedShape: circle
                ? const ControlShape.pill()
                : const ControlShape.rounded(FlumaelShape.xl),
            builder: (context, states) {
              final tile = Padding(
                padding: const EdgeInsets.all(ShortcutsSection._pad),
                child: Row(
                  children: [
                    _TileCover(
                      held: states.pressed && !circle,
                      radius: artworkBorderRadius(cover),
                      child: CommonImage(
                        artwork: entity.toArtworkRef(serverId),
                        placeholderIcon: entityIcon(entity),
                        shape: circle ? BoxShape.circle : BoxShape.rectangle,
                        width: cover,
                        height: cover,
                      ),
                    ),
                    const SizedBox(width: FlumaelTokens.controlGap),
                    Expanded(
                      child: _FadedEnd(
                        faded: context.isWide && !now && states.hovered,
                        child: _ShortcutName(entity.name),
                      ),
                    ),
                    // Of what is playing it is always in sight, and has its room.
                    if (context.isWide && now)
                      const SizedBox(width: _FadedEnd.room),
                  ],
                ),
              );
              // A phone's tile has no room for Play, and no pointer.
              if (!context.isWide) return tile;
              return Stack(
                children: [
                  tile,
                  PositionedDirectional(
                    end: 0,
                    top: 0,
                    bottom: 0,
                    child: HoverPlay(
                      shown: now || states.hovered,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: ShortcutsSection._pad + 4,
                        ),
                        child: Center(
                          child: _ShortcutPlay(entity: entity, state: play),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A tile's name, whose end fades out where Play comes over it. Nothing is
/// painted under Play: the tile keeps its shape and its colour whole.
class _FadedEnd extends StatelessWidget {
  final bool faded;
  final Widget child;

  const _FadedEnd({required this.faded, required this.child});

  static const double _fade = 24;

  /// What Play takes of a tile where it stays.
  static const double room = FlumaelTokens.controlS + FlumaelTokens.inlineGap;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: faded ? 1 : 0),
    duration: FlumaelMotion.swap(context, FlumaelMotion.micro),
    // At rest there is no mask: a whole one shows nothing, and costs each tile
    // a picture of its own at every frame of what moves beside it.
    builder: (context, out, child) => out == 0
        ? child!
        : ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) {
              final width = math.max(1.0, rect.width);
              // The mask reads the opacity alone.
              final mask = FlumaelTokens.of(context).ink;
              return LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: [
                  mask.withValues(alpha: 1),
                  mask.withValues(alpha: 1 - out),
                ],
                stops: [
                  math.max(0, 1 - (room + _fade) / width),
                  math.max(0, 1 - room / width),
                ],
              ).createShader(rect, textDirection: Directionality.of(context));
            },
            child: child,
          ),
    child: child,
  );
}

/// A tile's name on two lines, or on one that is cut where a word of it is
/// wider than the tile: never a word broken in two.
class _ShortcutName extends StatelessWidget {
  final String name;

  const _ShortcutName(this.name);

  @override
  Widget build(BuildContext context) {
    final style = FlumaelTokens.text(
      14,
      color: FlumaelTokens.of(context).ink,
      weight: FontWeight.w600,
      height: 1.25,
    );
    return LayoutBuilder(
      builder: (context, c) {
        final words = TextPainter(
          text: TextSpan(text: name, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final whole = words.minIntrinsicWidth <= c.maxWidth;
        words.dispose();
        return Text(
          name,
          maxLines: whole ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}

/// A tile's cover: its corners follow the tile's, which round while held.
class _TileCover extends StatelessWidget {
  final bool held;
  final Widget child;

  /// At rest.
  final double radius;

  const _TileCover({
    required this.held,
    required this.radius,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => SpringTo.number(
    value: held ? FlumaelShape.lPlus : radius,
    builder: (context, now, child) => ClipRRect(
      clipBehavior: now <= radius ? Clip.none : Clip.antiAlias,
      borderRadius: BorderRadius.circular(math.max(0, now)),
      child: child,
    ),
    child: child,
  );
}

/// Plays what the tile shows; on the tile of what is playing, pauses it.
class _ShortcutPlay extends ConsumerWidget {
  final MediaEntity entity;
  final SourcePlay state;

  const _ShortcutPlay({required this.entity, required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FlumaelIconButton(
    icon: state.icon,
    filled: true,
    size: FlumaelTokens.controlS,
    tooltip: state.label(AppLocalizations.of(context)),
    onTap: state.press(
      ref,
      () => unawaited(
        EntityMenuHandler.handleAction(
          context: context,
          ref: ref,
          entity: entity,
          action: 'play',
          isFavorite: entity.isFavorite ?? false,
        ),
      ),
    ),
  );
}
