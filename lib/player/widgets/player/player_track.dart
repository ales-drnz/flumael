import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/widgets/player/cover_flight.dart';
import 'package:flumael/player/widgets/player/playing_choices.dart';
import 'package:flumael/player/widgets/player/track_deck.dart';
import 'package:flumael/player/widgets/player/track_words.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_button.dart';
import 'package:flumael/shared/widgets/app_menu/song_artists.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The cover of [track], at the size it is given.
class TrackCover extends ConsumerWidget {
  final PlayableTrack? track;
  final double size;

  /// The corners; null = those of any cover this large.
  final double? radius;

  /// Read out as the playing one's.
  final bool _playing;

  const TrackCover({super.key, required this.track, required this.size})
    : radius = null,
      _playing = false;

  const TrackCover.playing({
    super.key,
    required this.track,
    required this.size,
    this.radius,
  }) : _playing = true;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final track = this.track;
    final radius = this.radius ?? artworkBorderRadius(size);
    if (track == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: t.soft,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Icon(
          AppIcons.music_note,
          size: size * 0.3,
          color: t.inkDisabled,
        ),
      );
    }
    final serverId = ref.watch(currentServerIdProvider);
    return SizedBox.square(
      dimension: size,
      child: CommonImage(
        artwork: track.track.toArtworkRef(track.sourceServerId(serverId)),
        imageBytes: track.artworkBytes,
        placeholderIcon: AppIcons.music_note,
        width: size,
        height: size,
        borderRadius: radius,
        semanticLabel: _playing
            ? AppLocalizations.of(context).playerAlbumArtworkLabel(track.title)
            : null,
        disableFade: true,
      ),
    );
  }
}

/// The playing track's cover, turning to the new one on a track change
/// ([CoverTurn]). The cut is its own and stands still; the pictures move in it.
class PlayingCover extends StatelessWidget {
  final double size;
  final double? radius;

  /// The one of its player that goes to the other's place ([CoverFlight]).
  final bool flies;

  const PlayingCover({
    super.key,
    required this.size,
    this.radius,
    this.flies = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = this.radius ?? artworkBorderRadius(size);
    final cut = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CoverTurn(
        builder: (track) =>
            TrackCover.playing(track: track, size: size, radius: 0),
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: flies ? CoverSpot(radius: radius, child: cut) : cut,
    );
  }
}

/// The ⋯ of the playing track: inert with nothing playing, and only with what
/// is about the player for a track whose id is not of the server in use, a
/// room's or one of another server.
class PlayingMenu extends ConsumerWidget {
  final double size;

  /// A fill, where it stands on the cover.
  final FlumaelButtonStyle? style;

  /// Whether the heart is in sight too: where it is not, the menu has it.
  final bool heart;

  const PlayingMenu({
    super.key,
    this.size = FlumaelTokens.controlL,
    this.style,
    this.heart = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(currentTrackProvider.select((s) => s.value));
    if (track == null) {
      return FlumaelIconButton(
        icon: AppIcons.more_horiz,
        size: size,
        style: style,
        tooltip: AppLocalizations.of(context).menuMoreOptions,
      );
    }
    List<Widget> choices(BuildContext context) =>
        playingChoices(context, inRoom: ref.read(roomControlsProvider).inRoom);
    if (!track.isFromOwnServer(ref.watch(ownServerIdProvider))) {
      return MenuDrop(
        builder: (context, toggle) => FlumaelIconButton(
          icon: AppIcons.more_horiz,
          size: size,
          style: style,
          tooltip: AppLocalizations.of(context).menuMoreOptions,
          onTap: toggle,
        ),
        menuBuilder: choices,
      );
    }
    return EntityMenuButton(
      after: choices,
      entity: track.track,
      size: size,
      style: style,
      // It is what plays, and the player has a page of its details.
      beside: {
        BesideMenu.play,
        BesideMenu.queue,
        BesideMenu.details,
        if (heart) BesideMenu.favourite,
      },
    );
  }
}

/// The playing track's name over its artist, in a zone whose height never
/// changes with the title: nothing around it moves on a track change. A
/// title too long for one line at [size] takes two, a step smaller.
class PlayingTitle extends StatelessWidget {
  final double size;
  final double artistSize;

  /// The album beside the artist.
  final bool album;

  /// In the middle of a place whose height is given: the two lines are as
  /// tall as they are, so a short title is not low in it.
  final bool centred;

  /// The deck of covers it goes with.
  final DeckSlide? slide;

  const PlayingTitle({
    super.key,
    this.size = 22,
    this.artistSize = 16,
    this.album = false,
    this.centred = false,
    this.slide,
  });

  static const double _lineHeight = 1.15;

  /// Large titles follow the text's size only so far.
  static TextScaler _scalerOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

  /// How tall its two lines are at the usual size, where it is [centred].
  static double leastHeight(BuildContext context) =>
      (_scalerOf(context).scale(22) * _lineHeight).ceilToDouble() +
      2 +
      (MediaQuery.textScalerOf(context).scale(16) * 1.3).ceilToDouble() +
      1;

  @override
  Widget build(BuildContext context) => TrackWords(
    slide: slide,
    alignment: Alignment.centerLeft,
    builder: (context, track, _) => _names(context, track),
  );

  Widget _names(BuildContext context, PlayableTrack? track) {
    final t = FlumaelTokens.of(context);
    final title =
        track?.title ?? AppLocalizations.of(context).playerNoTrackPlaying;
    final scaler = _scalerOf(context);
    final color = track == null ? t.inkMuted : t.ink;
    final large = FlumaelTokens.text(
      size,
      color: color,
      weight: FontWeight.w700,
      height: _lineHeight,
    );
    final small = FlumaelTokens.text(
      size * 0.78,
      color: color,
      weight: FontWeight.w700,
      height: _lineHeight,
    );
    final artistStyle = FlumaelTokens.text(
      artistSize,
      color: t.inkMuted,
      height: 1.3,
    );
    // Two lines only where there is the height for them and the artist.
    Widget name({double room = double.infinity}) {
      final two =
          scaler.scale(size * 0.78) * _lineHeight * 2 +
              2 +
              MediaQuery.textScalerOf(context).scale(artistSize) * 1.3 <=
          room;
      return LayoutBuilder(
        builder: (context, c) {
          final fits = _fits(context, title, large, scaler, c.maxWidth);
          return Text(
            title,
            maxLines: fits || !two ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            textScaler: scaler,
            style: fits ? large : small,
          );
        },
      );
    }

    final byline = track == null
        ? const SizedBox.shrink()
        : TrackByline(track: track, style: artistStyle, album: album);
    if (centred) {
      return LayoutBuilder(
        builder: (context, c) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            name(room: c.maxHeight),
            const SizedBox(height: 2),
            byline,
          ],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: scaler.scale(size * 0.78) * _lineHeight * 2 + 1,
          child: Align(alignment: Alignment.bottomLeft, child: name()),
        ),
        const SizedBox(height: 2),
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(artistSize) * 1.3 + 1,
          child: Align(alignment: Alignment.topLeft, child: byline),
        ),
      ],
    );
  }

  static bool _fits(
    BuildContext context,
    String text,
    TextStyle style,
    TextScaler scaler,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final fits = painter.width <= width;
    painter.dispose();
    return fits;
  }
}

/// A track's artist, and its [album] after a comma, each opening its page;
/// several artists open a menu of them. A room's track carries the host's ids:
/// its names open the host's pages while its library is the one browsed, and
/// are plain text otherwise, like those of a server no longer in use.
class TrackByline extends ConsumerWidget {
  final PlayableTrack track;
  final TextStyle style;
  final bool album;

  const TrackByline({
    super.key,
    required this.track,
    required this.style,
    this.album = false,
  });

  /// The least of an album's name worth showing.
  static const double _leastAlbum = 56;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = track.track;
    final room = track.room?.serverId;
    final opens = room == null
        ? track.isFromOwnServer(ref.watch(ownServerIdProvider))
        : ref.watch(roomPagesOpenProvider(room));
    final artistName = track.artist ?? '';
    final albumName = this.album ? track.album ?? '' : '';
    VoidCallback? open(String? id, MediaEntity Function(String id) page) =>
        !opens || id == null || id.isEmpty
        ? null
        : () => openEntity(context, page(id));
    final artist = opens && SongArtists.several(e)
        ? MenuDrop(
            menuBuilder: (_) => [SongArtists(song: e, host: context)],
            builder: (_, toggle) =>
                TextLink(artistName, style: style, onTap: toggle),
          )
        : TextLink(
            artistName,
            style: style,
            onTap: open(
              e.artistId,
              (id) => MediaEntity(
                id: id,
                name: artistName,
                type: MediaItemType.artist,
              ),
            ),
          );
    final album = TextLink(
      albumName,
      style: style,
      onTap: open(
        e.albumId,
        (id) => MediaEntity(
          id: id,
          name: albumName,
          type: MediaItemType.album,
          artist: e.artist,
          artistId: e.artistId,
        ),
      ),
    );
    // As wide as its words: a press beside them is not theirs.
    Widget line(List<Widget> words) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: words,
    );
    if (artistName.isEmpty || albumName.isEmpty) {
      return line([Flexible(child: artistName.isEmpty ? album : artist)]);
    }
    return LayoutBuilder(
      builder: (context, c) {
        double wide(String text) => TitleText.widthOf(context, text, style);
        // The artist is whole, and the album has what is left: one that would
        // be cut to a stump is not there.
        final left = c.maxWidth - wide('$artistName, ');
        return left < math.min(_leastAlbum, wide(albumName))
            ? line([Flexible(child: artist)])
            : line([artist, Text(', ', style: style), Flexible(child: album)]);
      },
    );
  }
}
