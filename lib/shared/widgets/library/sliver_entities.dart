import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/widgets.dart';

/// Albums, artists or playlists as a grid of covers or as rows.
class SliverEntities extends StatelessWidget {
  final List<MediaEntity> items;
  final bool grid;

  /// Called as an item is built: a paged list asks for more here.
  final void Function(int index)? onBuilt;

  /// Opens something other than the entity's own page.
  final void Function(MediaEntity entity)? onOpen;

  /// See [CoverCard.omitArtist].
  final String? omitArtist;

  /// Which covers say whether they are in the Library, and how.
  final SignShow? Function(MediaEntity entity)? sign;

  /// A playlist's own actions in its menu.
  final void Function(MediaEntity updated, bool newFavorite)? onFavoriteChanged;
  final void Function(String id)? onPlaylistDeleted;
  final void Function(MediaEntity playlist)? onRenamePlaylist;

  const SliverEntities({
    super.key,
    required this.items,
    required this.grid,
    this.onBuilt,
    this.onOpen,
    this.omitArtist,
    this.sign,
    this.onFavoriteChanged,
    this.onPlaylistDeleted,
    this.onRenamePlaylist,
  });

  /// The same list on its way.
  static Widget loading({required bool grid, bool circle = false}) => grid
      ? SliverLoadingGrid(circle: circle)
      : SliverToBoxAdapter(
          child: LoadingSegments(circle: circle, songs: false),
        );

  @override
  Widget build(BuildContext context) {
    VoidCallback? open(MediaEntity e) =>
        onOpen == null ? null : () => onOpen!(e);
    if (grid) {
      return SliverCoverGrid(
        itemCount: items.length,
        itemBuilder: (context, i) {
          onBuilt?.call(i);
          final e = items[i];
          return CoverCard(
            key: ValueKey(e.id),
            entity: e,
            onTap: open(e),
            omitArtist: omitArtist,
            sign: sign?.call(e),
            onFavoriteChanged: onFavoriteChanged,
            onPlaylistDeleted: onPlaylistDeleted,
            onRenamePlaylist: onRenamePlaylist == null
                ? null
                : () => onRenamePlaylist!(e),
          );
        },
      );
    }
    return SliverRows(
      itemCount: items.length,
      itemBuilder: (context, i, place) {
        onBuilt?.call(i);
        return EntityRow(
          key: ValueKey(items[i].id),
          entity: items[i],
          place: place,
          onTap: open(items[i]),
          omitArtist: omitArtist,
          sign: sign?.call(items[i]),
          onFavoriteChanged: onFavoriteChanged,
          onPlaylistDeleted: onPlaylistDeleted,
          onRenamePlaylist: onRenamePlaylist == null
              ? null
              : () => onRenamePlaylist!(items[i]),
        );
      },
    );
  }
}

/// A lazy list of [TrackRow]s or [EntityRow]s as segments: each is told its
/// place, and brings the page's inset and the gap under it by itself
/// ([RowFrame]).
class SliverRows extends StatelessWidget {
  final int itemCount;
  final Widget Function(BuildContext context, int index, RowPlace place)
  itemBuilder;

  /// A row as tall as all the others: the list can then go anywhere without
  /// laying out what is before it.
  final Widget? prototype;

  /// Of the sliver with a [prototype].
  final Key? listKey;

  const SliverRows({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.prototype,
    this.listKey,
  });

  @override
  Widget build(BuildContext context) {
    Widget row(BuildContext context, int i) =>
        itemBuilder(context, i, RowPlace.of(i, itemCount));
    final prototype = this.prototype;
    return prototype == null
        ? SliverList.builder(itemCount: itemCount, itemBuilder: row)
        : SliverPrototypeExtentList.builder(
            key: listKey,
            prototypeItem: prototype,
            itemCount: itemCount,
            itemBuilder: row,
          );
  }
}

/// The segments of a list on its way, on the page's inset: each as tall as
/// the row that takes its place, at any text size.
class LoadingSegments extends StatelessWidget {
  final int count;

  /// A cover before the words; without one the row is a numbered track's.
  final bool lead;
  final bool circle;

  /// A second line under the name.
  final bool subtitle;

  /// Songs, whose rows are taller where the text is very large
  /// ([TrackRow.tallOf]).
  final bool songs;

  const LoadingSegments({
    super.key,
    this.count = 10,
    this.lead = true,
    this.circle = false,
    this.subtitle = true,
    this.songs = true,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).commonLoading,
    child: ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++) row(RowPlace.of(i, count), i),
        ],
      ),
    ),
  );

  /// One of them, in its place.
  Widget row(RowPlace place, int i) => RowFrame(
    place: place,
    child: HoverRow(
      place: place,
      minHeight: lead ? TrackRow.coverRowHeight : 52,
      picture: lead ? EntityRow.coverSize : null,
      circle: circle,
      child: Row(
        children: [
          if (lead)
            LoadingBlock(
              width: EntityRow.coverSize,
              height: EntityRow.coverSize,
              radius: artworkBorderRadius(EntityRow.coverSize),
              circle: circle,
            )
          else
            const LoadingBlock(width: 16, height: 14),
          SizedBox(width: lead ? FlumaelTokens.controlGap : 20),
          // The words' own height, unseen, behind their shapes.
          Expanded(
            child: Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [
                Visibility.maintain(
                  visible: false,
                  child: Builder(
                    builder: (context) => RowWords(
                      ' ',
                      subtitle: subtitle ? ' ' : null,
                      tall: songs && TrackRow.tallOf(context),
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LoadingBlock(width: 120.0 + (i * 37) % 70, height: 14),
                    if (subtitle) ...[
                      const SizedBox(height: FlumaelTokens.inlineGap),
                      LoadingBlock(width: 70.0 + (i * 23) % 50, height: 12),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
