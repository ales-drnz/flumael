import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The server's last arrivals: the newest one large, with its buttons, as tall
/// as the two rows of covers beside it; on a phone its words and its buttons
/// stand beside it, over a row of the others, so that what follows is in
/// sight. Null: on their way.
class Arrivals extends StatelessWidget {
  final List<MediaEntity>? albums;

  const Arrivals({super.key, required this.albums});

  static const double _gap = CoverMetrics.gap;

  /// Whether the others go out to the page's edges.
  static bool narrow(double width) => width < _wideFrom;

  static const double _wideFrom = 560;

  @override
  Widget build(BuildContext context) {
    final albums = this.albums;
    return LayoutBuilder(
      builder: (context, c) {
        if (narrow(c.maxWidth)) return _narrow(context, c.maxWidth);
        // The large one is two covers wide.
        final n = CoverMetrics.columnsFor(c.maxWidth, 168).clamp(4, 9);
        final side = (c.maxWidth - _gap * (n - 1)) / n;
        final beside = n - 2;
        final large = SizedBox(
          width: 2 * side + _gap,
          child: albums == null ? const LoadingCover() : _Newest(albums.first),
        );
        final rest = EvenColumns(
          count: beside,
          gap: _gap,
          rowGap: CoverMetrics.rowGap,
          children: [for (var i = 1; i <= beside * 2; i++) _other(i)],
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: _gap,
          children: [
            large,
            Expanded(child: rest),
          ],
        );
      },
    );
  }

  Widget _other(int i) {
    final albums = this.albums;
    return albums == null
        ? const LoadingCover()
        : i < albums.length
        ? CoverCard(
            key: ValueKey(albums[i].id),
            entity: albums[i],
            sign: SignShow.quiet,
          )
        : const SizedBox.shrink();
  }

  Widget _narrow(BuildContext context, double width) {
    final inset = PageInset.of(context);
    final albums = this.albums;
    // As wide as a cover of the row under it.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CoverMetrics.rowGap,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: albums == null
              ? const AspectRatio(
                  aspectRatio: 2,
                  child: LoadingBlock(radius: FlumaelShape.cover),
                )
              : _Newest(albums.first, beside: (width - 2 * inset - _gap) / 2),
        ),
        CoverRail(
          itemCount: albums == null ? 4 : albums.length - 1,
          itemBuilder: (_, i) => _other(i + 1),
        ),
      ],
    );
  }
}

class _Newest extends ConsumerWidget {
  final MediaEntity album;

  /// How large the cover is with its words and buttons beside it; null: they
  /// are under it.
  final double? beside;

  const _Newest(this.album, {this.beside});

  Future<void> _play(WidgetRef ref) async {
    final player = ref.read(playerControllerProvider.notifier);
    final ask = player.askToPlay();
    final tracks = await ref
        .read(catalogueServiceProvider)
        .getAlbumTracks(album.id);
    await player.playAlbum(tracks, from: QueueSource.of(album), ask: ask);
  }

  /// Side by side, or one over the other where large words need the width.
  static Widget _pair(BuildContext context, List<Widget> buttons) =>
      MediaQuery.textScalerOf(context).scale(14) > 14 * 1.4
      ? Column(spacing: FlumaelTokens.inlineGap, children: buttons)
      : Row(
          spacing: FlumaelTokens.inlineGap,
          children: [for (final b in buttons) Expanded(child: b)],
        );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final collecting = ref.watch(collectingProvider);
    final has = ref.watch(collectionProvider.select((c) => c.holds(album)));
    final buttons = [
      FlumaelButton(
        icon: AppIcons.play_arrow,
        label: l10n.play,
        style: FlumaelButtonStyle.soft,
        expand: true,
        onTap: () => _play(ref),
      ),
      if (collecting)
        FlumaelButton(
          icon: has ? AppIcons.check : AppIcons.add,
          label: has
              ? AppLocalizations.of(context).collectionIsInShort
              : AppLocalizations.of(context).collectionAdd,
          style: FlumaelButtonStyle.soft,
          expand: true,
          onTap: () => ref.read(collectionProvider.notifier).toggle(album),
        ),
    ];
    // Large words need the whole width.
    final side = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.4
        ? null
        : beside;
    final words = [
      TitleText(
        album.name,
        role: TitleRole.section,
        maxLines: side == null ? 1 : 2,
        wholeWords: side != null,
      ),
      Text(
        album.artist ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: FlumaelTokens.meta(color: t.inkMuted),
      ),
    ];
    final cover = CommonImage(
      artwork: album.toArtworkRef(ref.watch(currentServerIdProvider)),
      placeholderIcon: AppIcons.album,
      width: double.infinity,
      height: double.infinity,
    );
    Widget covered(ControlStates states) => AspectRatio(
      aspectRatio: 1,
      child: CoverHover(active: states.hovered || states.pressed, child: cover),
    );
    return AppMenuRegion(
      contextMenuBuilder: (context) =>
          EntityMenu.buildItems(context: context, ref: ref, entity: album),
      child: side != null
          ? Row(
              spacing: CoverMetrics.gap,
              children: [
                SizedBox.square(
                  dimension: side,
                  child: Pressable(
                    onTap: () => openEntity(context, album),
                    semanticLabel: '${album.name}, ${album.artist ?? ''}',
                    pressedScale: FlumaelTokens.pressLarge,
                    builder: (context, states) => covered(states),
                  ),
                ),
                Expanded(
                  child: SizedBox(
                    height: side,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...words,
                        const Spacer(),
                        for (final (i, b) in buttons.indexed) ...[
                          if (i > 0)
                            const SizedBox(height: FlumaelTokens.inlineGap),
                          b,
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Pressable(
                  onTap: () => openEntity(context, album),
                  pressedScale: FlumaelTokens.pressLarge,
                  builder: (context, states) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      covered(states),
                      const SizedBox(height: CoverMetrics.titleGap),
                      ...words,
                    ],
                  ),
                ),
                const SizedBox(height: FlumaelTokens.controlGap),
                _pair(context, buttons),
              ],
            ),
    );
  }
}
