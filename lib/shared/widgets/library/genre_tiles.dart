import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/genre_covers.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/genre_icon.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The measures of the genres' tiles.
class _TileDelegate extends SliverGridDelegate {
  final double height;

  const _TileDelegate(this.height);

  static _TileDelegate of(BuildContext context) => _TileDelegate(
    // The name's line, and the cover or the figure under it.
    2 * GenreTile.pad +
        MediaQuery.textScalerOf(context).scale(GenreTile.nameLine) +
        FlumaelTokens.inlineGap +
        math.max(GenreTile.cover, MediaQuery.textScalerOf(context).scale(20)),
  );

  static const double _gap = FlumaelTokens.inlineGap;

  /// The least a tile is wide with more than two in a row.
  static const double _least = 176;

  static int countIn(double width) =>
      math.max(2, (width + _gap) ~/ (_least + _gap));

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final width = constraints.crossAxisExtent;
    final count = countIn(width);
    final side = (width - _gap * (count - 1)) / count;
    return SliverGridRegularTileLayout(
      crossAxisCount: count,
      mainAxisStride: height + _gap,
      crossAxisStride: side + _gap,
      childMainAxisExtent: height,
      childCrossAxisExtent: side,
      reverseCrossAxis: false,
    );
  }

  @override
  bool shouldRelayout(_TileDelegate old) => old.height != height;
}

/// Genres as tiles, two in a row on a phone: each with a cover of its own
/// music, and in that cover's colour. On the page's inset.
class SliverGenreTiles extends StatelessWidget {
  final List<MediaEntity> genres;
  final void Function(int index)? onBuilt;

  const SliverGenreTiles({super.key, required this.genres, this.onBuilt});

  @override
  Widget build(BuildContext context) {
    final icons = genreIcons(genres.map((g) => g.name));
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
      sliver: SliverGrid.builder(
        gridDelegate: _TileDelegate.of(context),
        itemCount: genres.length,
        itemBuilder: (context, i) {
          onBuilt?.call(i);
          return GenreTile(
            key: ValueKey(genres[i].id),
            genre: genres[i],
            icon: icons[i],
          );
        },
      ),
    );
  }
}

/// A few of them among other things, as wide as it is given, in whole rows;
/// null = on their way.
class GenreTiles extends StatelessWidget {
  final List<MediaEntity>? genres;

  const GenreTiles({super.key, required this.genres});

  static const int _loading = 8;

  /// How many of [length] fill whole rows of [width]: what is over is left out,
  /// unless it is all there is. About [most] of them, where there is a most.
  static int fitting(double width, int length, {int? most}) {
    final across = _TileDelegate.countIn(width);
    final shown = most == null
        ? length
        : math.min(length, math.max(1, most ~/ across) * across);
    return shown < across ? shown : shown - shown % across;
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, c) => _grid(context, c.maxWidth));

  Widget _grid(BuildContext context, double width) {
    final genres = this.genres?.take(fitting(width, this.genres!.length));
    return _tiles(context, genres?.toList(), fitting(width, _loading));
  }

  Widget _tiles(BuildContext context, List<MediaEntity>? genres, int loading) {
    final icons = genreIcons([...?genres?.map((g) => g.name)]);
    return GridView.builder(
      shrinkWrap: true,
      primary: false,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: _TileDelegate.of(context),
      itemCount: genres?.length ?? loading,
      itemBuilder: (context, i) => genres == null
          ? const LoadingBlock(radius: FlumaelShape.lPlus)
          : GenreTile(
              key: ValueKey(genres[i].id),
              genre: genres[i],
              icon: icons[i],
            ),
    );
  }
}

/// A genre: its name, how many albums it holds and one of their covers, or its
/// icon until there is one, and where there is none. It rounds under the pointer. A tap opens it.
class GenreTile extends ConsumerWidget {
  final MediaEntity genre;

  /// Its own among those beside it ([genreIcons]).
  final IconData icon;

  const GenreTile({super.key, required this.genre, required this.icon});

  static const double cover = 48;
  static const double glyph = 32;
  static const double pad = 12;
  static const double nameLine = 24;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final own = OwnLibraryScope.isOwn(context);
    final server = ref.watch(
      own ? ownServerIdProvider : currentServerIdProvider,
    );
    // One cover of the four its picture is a blend of, too small for all; or
    // an album's.
    final blend = genre.imageTag?.startsWith('composite://') ?? false;
    final artwork = blend
        ? genre.toArtworkRef(server)?.leading
        : ref
              .watch(genreCoverProvider((id: genre.id, own: own)))
              .value
              ?.toArtworkRef(server);
    final count = genre.childCount ?? 0;
    return AppMenuRegion(
      contextMenuBuilder: (context) =>
          EntityMenu.buildItems(context: context, ref: ref, entity: genre),
      child: CoverScope.surface(
        artwork: artwork,
        child: Builder(
          builder: (context) {
            final t = FlumaelTokens.of(context);
            return Pressable(
              onTap: () => openEntity(context, genre),
              shape: const ControlShape.rounded(FlumaelShape.lPlus),
              pressedScale: FlumaelTokens.pressLarge,
              fill: t.ground,
              overlayColor: t.ink,
              child: Padding(
                padding: const EdgeInsets.all(pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        genre.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FlumaelTokens.titleM(color: t.ink),
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: Text(
                                  count > 0 ? l10n.albumCount(count) : '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FlumaelTokens.meta(color: t.inkMuted),
                                ),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomRight,
                            // A cover is concentric with the tile's corner;
                            // an icon stands as far in as the name.
                            child: artwork == null
                                ? Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      icon,
                                      size: glyph,
                                      color: t.ink,
                                    ),
                                  )
                                : CommonImage(
                                    artwork: artwork,
                                    placeholderIcon: icon,
                                    width: cover,
                                    height: cover,
                                  ),
                          ),
                        ],
                      ),
                    ),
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
