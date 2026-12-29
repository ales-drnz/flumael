import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/cover_morph.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/music_visualizer.dart';
import 'package:flumael/shared/widgets/library/pin_drag.dart';
import 'package:flumael/shared/widgets/library/playing_album.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A row of a list on the page's inset, with the hairline under it.
class LinedRow extends StatelessWidget {
  final Widget child;

  const LinedRow({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: FlumaelTokens.of(context).line),
        ),
      ),
      child: Padding(padding: const EdgeInsets.only(bottom: 1), child: child),
    ),
  );
}

/// The frame of a list's row: with a [place] a segment on the page's inset,
/// without one a [LinedRow].
class RowFrame extends StatelessWidget {
  final RowPlace? place;
  final Widget child;

  const RowFrame({super.key, required this.place, required this.child});

  @override
  Widget build(BuildContext context) => place == null
      ? LinedRow(child: child)
      : Padding(
          padding: EdgeInsets.fromLTRB(
            PageInset.of(context),
            0,
            PageInset.of(context),
            place!.isLast ? 0 : FlumaelTokens.segmentGap,
          ),
          child: child,
        );
}

/// A name and the muted line under it, one ellipsis each.
class RowWords extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Color? color;

  /// Beside the title, on its line.
  final Widget? before;
  final Widget? after;

  /// Ends the subtitle's line where both of them are whole; where they are
  /// not, it is left out before the subtitle is cut.
  final String? whole;

  /// Room for a title of two lines, taken by a short one too: the rows of a
  /// list are as tall as one another.
  final bool tall;

  const RowWords(
    this.title, {
    super.key,
    this.subtitle,
    this.color,
    this.before,
    this.after,
    this.whole,
    this.tall = false,
  });

  static double _tallHeight(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    double line(TextStyle s) => scaler.scale(s.fontSize!) * s.height!;
    return (2 * line(FlumaelTokens.titleM()) + line(FlumaelTokens.meta()))
            .ceilToDouble() +
        1;
  }

  @override
  Widget build(BuildContext context) {
    final words = _words(context);
    return tall ? SizedBox(height: _tallHeight(context), child: words) : words;
  }

  Widget _words(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Column(
      mainAxisSize: tall ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ?before,
            Flexible(
              child: Text(
                title,
                maxLines: tall ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                textWidthBasis: TextWidthBasis.longestLine,
                style: FlumaelTokens.titleM(color: color ?? t.ink),
              ),
            ),
            ?after,
          ],
        ),
        if (whole case final whole? when whole.isNotEmpty)
          if (subtitle case final s? when s.isNotEmpty)
            LayoutBuilder(
              builder: (context, c) => _line(
                _widthOf(context, '$s, $whole') <= c.maxWidth
                    ? '$s, $whole'
                    : s,
                t,
              ),
            )
          else
            _line(whole, t)
        else if (subtitle case final s? when s.isNotEmpty)
          _line(s, t),
      ],
    );
  }

  static double _widthOf(BuildContext context, String line) {
    final painter = TextPainter(
      text: TextSpan(
        text: line,
        style: DefaultTextStyle.of(context).style.merge(FlumaelTokens.meta()),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  static Widget _line(String text, FlumaelTokens t) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: FlumaelTokens.meta(color: t.inkMuted),
  );
}

/// An album, an artist or a playlist in a list. A tap opens its page (or
/// [onTap]); [trailing] is a picker's own mark.
class EntityRow extends ConsumerWidget {
  final MediaEntity entity;
  final VoidCallback? onTap;
  final String? omitArtist;
  final Widget? trailing;

  /// A playlist's own actions in its menu.
  final void Function(MediaEntity updated, bool newFavorite)? onFavoriteChanged;
  final void Function(String id)? onPlaylistDeleted;
  final VoidCallback? onRenamePlaylist;

  /// Off in a picker, where a row is a choice.
  final bool menu;

  /// Its place among the segments of a list; null = a row between hairlines.
  final RowPlace? place;

  /// Whether it says if it is in the Library, and how.
  final SignShow? sign;

  const EntityRow({
    super.key,
    required this.entity,
    this.onTap,
    this.omitArtist,
    this.trailing,
    this.onFavoriteChanged,
    this.onPlaylistDeleted,
    this.onRenamePlaylist,
    this.menu = true,
    this.place,
    this.sign,
  });

  static const double coverSize = 44;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final page = FlumaelTokens.of(context);
    // The playing album, as a playing track's row: in its cover's container.
    final playing = place != null && watchPlayingAlbum(ref, entity);
    final field = playing ? ref.watch(playerFieldColorProvider) : null;
    final t = field == null
        ? page
        : FlumaelTokens.cover(field, page.brightness).onContainer;
    final row = RowFrame(
      place: place,
      child: TokenScope(
        tokens: t,
        child: HoverRow(
          color: field == null ? null : t.ground,
          selected: playing ? true : null,
          place: place,
          onTap: onTap ?? () => openEntity(context, entity),
          minHeight: 60,
          picture: coverSize,
          circle: entity.type == MediaItemType.artist,
          child: Row(
            children: [
              MorphCover(
                id: entity.id,
                artwork: entity.toArtworkRef(
                  ref.watch(currentServerIdProvider),
                ),
                circle: entity.type == MediaItemType.artist,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CommonImage(
                      artwork: entity.toArtworkRef(
                        ref.watch(currentServerIdProvider),
                      ),
                      placeholderIcon: entityIcon(entity),
                      width: coverSize,
                      height: coverSize,
                      shape: entity.type == MediaItemType.artist
                          ? BoxShape.circle
                          : BoxShape.rectangle,
                    ),
                    if (playing)
                      Container(
                        width: coverSize,
                        height: coverSize,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: FlumaelTokens.coverVeil,
                          borderRadius: BorderRadius.circular(
                            artworkBorderRadius(coverSize),
                          ),
                        ),
                        child: const MusicVisualizer(
                          color: FlumaelTokens.onCoverVeil,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: FlumaelTokens.controlGap),
              Expanded(
                child: RowWords(
                  entity.name,
                  subtitle: entitySubtitle(
                    l10n,
                    entity,
                    omitArtist: omitArtist,
                  ),
                  after: EntityMarks(entity: entity),
                ),
              ),
              if (sign case final sign?)
                SongSign(track: entity, show: sign, color: t.ink),
              if (trailing != null) ...[
                const SizedBox(width: FlumaelTokens.controlGap),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
    if (!menu) return row;
    final whole = AppMenuRegion(
      contextMenuBuilder: (context) => EntityMenu.buildItems(
        context: context,
        ref: ref,
        entity: entity,
        onFavoriteChanged: onFavoriteChanged,
        onPlaylistDeleted: onPlaylistDeleted,
        onRenamePlaylist: onRenamePlaylist,
      ),
      child: PinDrag(item: entity, child: row),
    );
    return sign == null ? whole : RowHover(child: whole);
  }
}
