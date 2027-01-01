import 'dart:math' as math;

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/utils/duration_utils.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_button.dart';
import 'package:flumael/shared/widgets/collection/collection_sign.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/touch_room.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_card.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/library/music_visualizer.dart';
import 'package:flumael/shared/widgets/library/row_swipe.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/field_color.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A track in a list: its number or its cover, its name, its length and ⋯.
/// The one playing stands on its cover's colour (as a segment) or is written
/// in it, its bars moving where the number was.
class TrackRow extends ConsumerWidget {
  final MediaEntity track;

  /// Shown in place of the cover: a track's number, a rank.
  final int? number;

  /// Its place in a list of the most played: the number before the cover, and
  /// nothing at the end.
  final int? rank;

  /// Null for a row that cannot be played (its file is gone): greyed, no
  /// focus, no menu.
  final VoidCallback? onTap;

  /// An artist everybody can see already (the album's own): only a
  /// different one is written.
  final String? omitArtist;

  /// The list is one artist's: a row with no room for the album's column
  /// says the album under the name, where the artist would be.
  final bool ofArtist;

  /// When it was heard, in the place of its length.
  final String? when;

  /// Something about the track that is not the track: a friend's listen.
  final Widget? mark;

  /// Whether a tick says it is on this device: not where everything is. A
  /// download on its way shows all the same.
  final bool downloaded;

  /// Whether a heart after its name says it is a favourite: not where all of
  /// them are.
  final bool heart;

  /// Owned by a list whose rows move, so the focus moves with them.
  final FocusNode? focusNode;
  final String? excludeAlbumId;
  final String? playlistId;
  final void Function(String trackId)? onRemovedFromPlaylist;

  /// Picked among the others.
  final bool chosen;

  /// Picks it, or lets it go, from its menu; null in a list without a choice.
  final VoidCallback? onSelect;

  /// Its place among the segments of a list; null = a row between hairlines.
  final RowPlace? place;

  /// Whether it says if the song is in the Library: only where it may not be.
  final SignShow? sign;

  const TrackRow({
    super.key,
    required this.track,
    required this.onTap,
    this.number,
    this.rank,
    this.omitArtist,
    this.ofArtist = false,
    this.when,
    this.mark,
    this.downloaded = true,
    this.heart = true,
    this.focusNode,
    this.excludeAlbumId,
    this.playlistId,
    this.onRemovedFromPlaylist,
    this.chosen = false,
    this.onSelect,
    this.place,
    this.sign,
  });

  /// The width from which a row says its album too, unless the list is an
  /// album's own or a ranking.
  static const double albumFrom = 560;

  /// The width from which the artist, the album, the year and the plays each
  /// have a place of their own, at the usual text size.
  static const double columnsFrom = 860;

  /// The least height of a row with a cover.
  static const double coverRowHeight = 60;

  /// Where the album starts, of the row's width.
  static const double _albumAt = 0.55;

  /// Whether the text is so large that a name has no room beside its length: it
  /// then takes two lines, and the length goes after the artist, where that
  /// leaves the artist whole.
  static bool tallOf(BuildContext context) =>
      !context.isWide && MediaQuery.textScalerOf(context).scale(16) >= 24;

  /// The room of a track's number and of the space after it: it grows with the
  /// text, or 10 is read as 1.
  static double numberWidthOf(BuildContext context) =>
      math.max(38, 10 + MediaQuery.textScalerOf(context).scale(28));

  /// The artists a row writes, or null when there is nothing to add.
  static String? artistLine(MediaEntity track, {String? omit}) {
    final names = track.artistNames.join(', ');
    final line = names.isNotEmpty ? names : (track.artist ?? '');
    return line.isEmpty || line.trim() == omit?.trim() ? null : line;
  }

  /// The album a row writes, or null when none is known.
  static String? albumLine(MediaEntity track) {
    final name = track.album;
    // Written by the indexers, never localized.
    return name == null || name.isEmpty || name == 'Unknown Album'
        ? null
        : name;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = FlumaelTokens.of(context);
    final enabled = onTap != null;
    final host = watchHostLibrary(context, ref) != null;
    final playing = ref.watch(
      currentTrackProvider.select((s) => s.value?.itemId == track.id),
    );
    final cover = playing && enabled
        ? ref.watch(playerFieldColorProvider)
        : null;
    // A segment in the cover's container, or words in the cover's colour.
    final filled = cover != null && place != null;
    final t = filled
        ? FlumaelTokens.cover(cover, page.brightness).onContainer
        : page;
    final color = !enabled
        ? t.inkDisabled
        : cover == null
        ? null
        : filled
        ? t.ink
        : readableOn(t.ground, cover);
    final numbered = number != null;
    final tall = tallOf(context);
    final length =
        when ??
        switch (track.durationTicks) {
          final ticks? when rank == null => formatDuration(
            Duration(microseconds: ticks ~/ 10),
          ),
          _ => null,
        };
    final menu = numbered ? 36.0 : EntityRow.coverSize;

    final loved = heart ? EntityMarks(entity: track, color: color) : null;
    RowWords words({required bool album}) {
      final line = album
          ? albumLine(track)
          : artistLine(track, omit: omitArtist);
      return RowWords(
        track.name,
        subtitle: line,
        whole: tall ? length : null,
        after: loved,
        color: color,
        tall: tall,
      );
    }

    // Null [albumLeft]: no room for the album, or no place for it. [columns]:
    // room for everything, each in its place.
    Widget content(double? albumLeft, {bool columns = false}) => Row(
      children: [
        if (numbered)
          SizedBox(
            width: numberWidthOf(context),
            child: chosen
                ? const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _Tick(),
                  )
                : playing
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: MusicVisualizer(color: color),
                  )
                : Text(
                    '$number',
                    maxLines: 1,
                    style: FlumaelTokens.figures(
                      size: 15,
                      color: enabled ? t.inkMuted : t.inkDisabled,
                    ),
                  ),
          )
        else ...[
          if (rank != null) ...[
            SizedBox(
              width: 18,
              child: Text(
                '$rank',
                maxLines: 1,
                textAlign: TextAlign.end,
                style: FlumaelTokens.figures(color: t.inkMuted),
              ),
            ),
            const SizedBox(width: FlumaelTokens.controlGap),
          ],
          _Cover(track: track, playing: playing, chosen: chosen),
          const SizedBox(width: FlumaelTokens.controlGap),
        ],
        if (columns)
          Expanded(
            child: _Columns(
              track: track,
              enabled: enabled,
              // An artist's own list has only who else is on a song.
              artist: !ofArtist,
              plays: !host,
              words: ofArtist
                  ? words(album: false)
                  : RowWords(track.name, color: color, after: loved),
            ),
          )
        else if (albumLeft == null)
          Expanded(child: words(album: ofArtist))
        else ...[
          SizedBox(
            width:
                albumLeft - EntityRow.coverSize - 2 * FlumaelTokens.controlGap,
            child: words(album: false),
          ),
          const SizedBox(width: FlumaelTokens.controlGap),
          Expanded(
            child: _Album(track: track, enabled: enabled),
          ),
        ],
        if (mark != null) ...[
          const SizedBox(width: FlumaelTokens.controlGap),
          mark!,
        ],
        // The host's tracks have nothing to do with this device.
        if (!host)
          _OnDevice(track: track, tick: downloaded, holdsPlace: columns),
        if (sign case final sign? when enabled)
          SongSign(track: track, show: sign, color: color),
        if (length != null && !tall) ...[
          const SizedBox(width: FlumaelTokens.controlGap),
          ConstrainedBox(
            // The columns stand still beside a longer song.
            constraints: BoxConstraints(
              minWidth: columns
                  ? MediaQuery.textScalerOf(context).scale(40)
                  : 0,
            ),
            child: Text(
              length,
              textAlign: TextAlign.end,
              style: FlumaelTokens.figures(
                color: color ?? (enabled ? t.inkMuted : t.inkDisabled),
              ),
            ),
          ),
        ],
        if (rank == null) const SizedBox(width: FlumaelTokens.inlineGap),
        // A rank's menu is the right click's, or the long press's.
        if (rank != null)
          const SizedBox.shrink()
        else if (enabled)
          // What it lights up is as far from the end as from above and
          // below, as the cover is at the start.
          OnEdge(
            hang: 8,
            child: RowEnd(
              child: EntityMenuButton(
                entity: track,
                size: menu,
                corner: FlumaelShape.l - 8,
                color: t.inkMuted,
                currentPageId: excludeAlbumId,
                playlistId: playlistId,
                onRemovedFromPlaylist: onRemovedFromPlaylist,
                onSelect: onSelect,
                selected: chosen,
              ),
            ),
          )
        else
          SizedBox(width: menu),
      ],
    );

    // The scope is there for every row: one that comes and goes would build
    // the row again, and drop its focus.
    Widget swipe(Widget child) => enabled && rank == null
        ? RowSwipe(
            track: track,
            corners: (place ?? RowPlace.only).corners(FlumaelShape.l),
            child: child,
          )
        : child;
    final row = RowFrame(
      place: place,
      child: swipe(
        TokenScope(
          tokens: t,
          child: RowEndRoom(
            child: HoverRow(
              place: place,
              color: filled ? t.ground : null,
              onTap: onTap,
              focusNode: focusNode,
              selected: playing || chosen ? true : null,
              minHeight: numbered ? 52 : coverRowHeight,
              picture: numbered || rank != null ? null : EntityRow.coverSize,
              child: tall || numbered || rank != null || excludeAlbumId != null
                  ? content(null)
                  : LayoutBuilder(
                      builder: (context, c) => content(
                        c.maxWidth >= albumFrom ? c.maxWidth * _albumAt : null,
                        columns:
                            c.maxWidth >=
                            MediaQuery.textScalerOf(context).scale(columnsFrom),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    if (!enabled) return row;
    final whole = AppMenuRegion(
      contextMenuBuilder: (context) => EntityMenu.buildItems(
        context: context,
        ref: ref,
        entity: track,
        currentPageId: excludeAlbumId,
        playlistId: playlistId,
        onRemovedFromPlaylist: onRemovedFromPlaylist,
        onSelect: onSelect,
        selected: chosen,
      ),
      child: row,
    );
    return sign == null ? whole : RowHover(child: whole);
  }
}

/// What a wide row says of a track, each thing in its place: the name, the
/// artist, the album, the year and how often it was played.
class _Columns extends StatelessWidget {
  final MediaEntity track;
  final bool enabled;
  final Widget words;
  final bool artist;

  /// Whether the plays are the listener's own: not in a host's library.
  final bool plays;

  const _Columns({
    required this.track,
    required this.enabled,
    required this.words,
    required this.artist,
    required this.plays,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final names = track.artistNames;
    final played = track.playCount ?? 0;
    final style = FlumaelTokens.figures(
      color: enabled ? t.inkMuted : t.inkDisabled,
    );
    return Row(
      spacing: FlumaelTokens.itemGap,
      children: [
        Expanded(flex: 5, child: words),
        if (artist)
          Expanded(
            flex: 3,
            child: _Link(
              TrackRow.artistLine(track),
              // The one id a song has is of its first artist.
              id: names.length > 1 ? null : track.artistId,
              type: MediaItemType.artist,
              enabled: enabled,
            ),
          ),
        Expanded(
          flex: 3,
          child: _Album(track: track, enabled: enabled),
        ),
        SizedBox(
          width: scaler.scale(40),
          child: Text(
            '${track.productionYear ?? ''}',
            maxLines: 1,
            style: style,
          ),
        ),
        if (plays)
          SizedBox(
            width: scaler.scale(88),
            child: Text(
              // A server that does not say is not one that says never.
              played == 0
                  ? ''
                  : AppLocalizations.of(context).trackPlays(played),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
      ],
    );
  }
}

/// A track's album, as a link to it. The keyboard has it in the row's ⋯.
class _Album extends StatelessWidget {
  final MediaEntity track;
  final bool enabled;

  const _Album({required this.track, required this.enabled});

  @override
  Widget build(BuildContext context) => _Link(
    TrackRow.albumLine(track),
    id: track.albumId,
    type: MediaItemType.album,
    enabled: enabled,
  );
}

/// The name of what a track is of, as a link to it where its [id] is known.
class _Link extends StatelessWidget {
  final String? name;
  final String? id;
  final MediaItemType type;
  final bool enabled;

  const _Link(
    this.name, {
    required this.id,
    required this.type,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final name = this.name;
    if (name == null) return const SizedBox.shrink();
    final id = this.id;
    // As tall as a pointer needs: the row around it plays.
    return ExcludeFocus(
      child: SizedBox(
        height: FlumaelTokens.controlM,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextLink(
            name,
            style: FlumaelTokens.meta(
              color: enabled ? t.inkMuted : t.inkDisabled,
            ),
            onTap: !enabled || id == null || id.isEmpty
                ? null
                : () => openEntity(
                    context,
                    MediaEntity(id: id, name: name, type: type),
                  ),
          ),
        ),
      ),
    );
  }
}

/// A song is picked.
class _Tick extends StatelessWidget {
  const _Tick();

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(color: t.primary, shape: BoxShape.circle),
      child: Icon(AppIcons.check, size: 14, color: t.onPrimary),
    );
  }
}

class _Cover extends ConsumerWidget {
  final MediaEntity track;
  final bool playing;
  final bool chosen;

  const _Cover({
    required this.track,
    required this.playing,
    required this.chosen,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpringTo.number(
    value: chosen ? 1 : 0,
    child: _picture(ref),
    builder: (context, v, picture) {
      final move = !FlumaelMotion.reduced(context);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Transform.scale(scale: move ? 1 - 0.1 * v : 1, child: picture),
          if (v > 0)
            Positioned(
              right: -2,
              bottom: -2,
              child: Opacity(
                opacity: v.clamp(0, 1),
                child: Transform.scale(
                  scale: move ? v : 1,
                  child: const _Tick(),
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _picture(WidgetRef ref) => Stack(
    alignment: Alignment.center,
    children: [
      CommonImage(
        artwork: track.toArtworkRef(ref.watch(currentServerIdProvider)),
        placeholderIcon: AppIcons.music_note,
        width: EntityRow.coverSize,
        height: EntityRow.coverSize,
      ),
      if (playing)
        Container(
          width: EntityRow.coverSize,
          height: EntityRow.coverSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: FlumaelTokens.coverVeil,
            borderRadius: BorderRadius.circular(
              artworkBorderRadius(EntityRow.coverSize),
            ),
          ),
          child: const MusicVisualizer(color: FlumaelTokens.onCoverVeil),
        ),
    ],
  );
}

/// A track's download: a ring while it comes, a tick once it is here,
/// nothing while it streams.
class _OnDevice extends ConsumerWidget {
  final MediaEntity track;
  final bool tick;

  /// Nothing to say leaves its room empty: what is before it stays in line.
  final bool holdsPlace;

  const _OnDevice({
    required this.track,
    required this.tick,
    required this.holdsPlace,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (progress, here) = ref.watch(
      downloadServiceProvider.select(
        (s) => (s.progress[track.id], s.fullyDownloadedIds.contains(track.id)),
      ),
    );
    if (progress == null && !(here && tick)) {
      return SizedBox(width: holdsPlace ? FlumaelTokens.controlGap + 18 : 0);
    }
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: FlumaelTokens.controlGap),
      child: progress == null
          ? Icon(
              AppIcons.download_done,
              size: 18,
              color: t.inkMuted,
              semanticLabel: l10n.trackDownloaded,
            )
          : Semantics(
              label: progress >= 0
                  ? l10n.trackDownloadingPercent((progress * 100).round())
                  : l10n.trackDownloading,
              excludeSemantics: true,
              child: Container(
                width: 16,
                height: 16,
                margin: EdgeInsets.only(right: holdsPlace ? 2 : 0),
                child: CircularProgressIndicator(
                  value: progress >= 0
                      ? progress
                      : FlumaelMotion.reduced(context)
                      ? 0.7
                      : null,
                  strokeWidth: 2,
                  trackGap: 2,
                  color: t.primary,
                  backgroundColor: t.secondaryContainer,
                ),
              ),
            ),
    );
  }
}
