import 'dart:math' as math;

import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/genre_icon.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/piece_flights.dart';
import 'package:flumael/shared/widgets/sheets/cover_wall.dart';
import 'package:flumael/shared/widgets/wall/wall_grid.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A genre as a piece that travels.
String genrePiece(GenreChoice genre) => 'genre:${genre.key}';

/// The genres, each with the cover it had on the wall: the squares beside the
/// covers went, and the genre's name has their place. In the cover's colour
/// once chosen.
class GenreWall extends StatelessWidget {
  final WallGrid grid;
  final List<GenreChoice> genres;
  final bool Function(GenreChoice genre) chosen;
  final ValueChanged<GenreChoice> onTap;

  /// Seconds since the wall began to turn into this; null once it has.
  final ValueListenable<double?> turning;

  const GenreWall({
    super.key,
    required this.grid,
    required this.genres,
    required this.chosen,
    required this.onTap,
    required this.turning,
  });

  /// How many squares a genre has: its cover's, and its name's.
  static int acrossOf(BuildContext context, WallGrid grid) =>
      MediaQuery.textScalerOf(context).scale(16) <= 21
      ? 2
      : grid.wide
      ? grid.columns ~/ 2
      : grid.columns;

  /// The square of a genre's cover.
  static WallCell cellOf(BuildContext context, WallGrid grid, int i) {
    final across = acrossOf(context, grid);
    final perRow = grid.columns ~/ across;
    return (i % perRow * across, i ~/ perRow);
  }

  @override
  Widget build(BuildContext context) {
    final across = acrossOf(context, grid);
    final rows = (genres.length / (grid.columns ~/ across)).ceil();
    return SizedBox(
      width: grid.width,
      height: rows * grid.pitch - grid.gap,
      child: Stack(
        children: [
          for (final (i, g) in genres.indexed)
            Positioned.fromRect(
              key: ValueKey(g.key),
              rect: grid
                  .rect(cellOf(context, grid, i), across: across)
                  .translate(-grid.left, -grid.top),
              child: ValueListenableBuilder(
                valueListenable: turning,
                builder: (context, time, child) {
                  // From the edges in, as the squares beside them go.
                  final far = grid
                      .fromHeart(cellOf(context, grid, i))
                      .clamp(0.0, 3.5);
                  final own = time == null
                      ? 9.0
                      : time - 0.3 - (3.5 - far) * 0.05;
                  return _Opening(
                    side: grid.side,
                    corner: grid.corner,
                    open: _GenreTile._spring.x(math.max(0, own)),
                    child: child!,
                  );
                },
                child: _GenreTile(
                  genre: g,
                  grid: grid,
                  chosen: chosen(g),
                  onTap: () => onTap(g),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A tile as wide as its cover, then whole.
class _Opening extends StatelessWidget {
  final double side;
  final double corner;
  final double open;
  final Widget child;

  const _Opening({
    required this.side,
    required this.corner,
    required this.open,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    clipBehavior: open < 1 ? Clip.antiAlias : Clip.none,
    clipper: _Door(side, corner, open),
    child: child,
  );
}

class _Door extends CustomClipper<RRect> {
  final double side;
  final double corner;
  final double open;

  const _Door(this.side, this.corner, this.open);

  @override
  RRect getClip(Size size) => RRect.fromLTRBR(
    0,
    0,
    side + (size.width - side) * open,
    size.height,
    Radius.circular(corner),
  );

  @override
  bool shouldReclip(_Door old) => old.open != open || old.side != side;
}

class _GenreTile extends ConsumerWidget {
  final GenreChoice genre;
  final WallGrid grid;
  final bool chosen;
  final VoidCallback onTap;

  const _GenreTile({
    required this.genre,
    required this.grid,
    required this.chosen,
    required this.onTap,
  });

  static final _spring = ArrivingSpring(FlumaelSprings.calm);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = FlumaelTokens.of(context);
    final cover = genre.covers.firstOrNull;
    final artwork = cover?.toArtworkRef(ref.watch(currentServerIdProvider));
    final color = ref.watch(coverColorProvider(artwork)).value;
    // The colour comes with the choice, as strong as the player's.
    final on = color == null
        ? page.onContainer
        : FlumaelTokens.field(color, page.brightness);
    final t = chosen ? on : page;
    final wide = grid.wide;
    final move = !FlumaelMotion.reduced(context);
    return TokenScope(
      tokens: t,
      child: Pressable(
        onTap: onTap,
        toggled: chosen,
        semanticLabel: genre.name,
        shape: ControlShape.rounded(grid.corner),
        pressedShape: const ControlShape.rounded(FlumaelShape.m),
        fill: chosen ? on.ground : page.surfaceContainerHighest,
        overlayColor: t.ink,
        child: Row(
          children: [
            SizedBox.square(
              dimension: grid.side,
              child: SpringTo.number(
                value: chosen ? 1 : 0,
                child: PieceSpot(
                  id: genrePiece(genre),
                  picture: cover,
                  icon: genreIcon(genre.name),
                  corner: grid.corner,
                  becomes: true,
                  child: artwork == null
                      ? Icon(
                          genreIcon(genre.name),
                          size: grid.side * 0.4,
                          color: t.ink,
                        )
                      : CommonImage(
                          artwork: artwork,
                          placeholderIcon: genreIcon(genre.name),
                          width: grid.side,
                          height: grid.side,
                          borderRadius: grid.corner,
                          disableFade: true,
                        ),
                ),
                builder: (context, v, cover) => Stack(
                  fit: StackFit.expand,
                  children: [
                    // The colour is seen all round it.
                    Transform.scale(
                      scale: move ? 1 - 0.14 * v : 1,
                      child: cover,
                    ),
                    if (v > 0)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Opacity(
                          opacity: v.clamp(0, 1),
                          child: Transform.scale(
                            scale: move ? v : 1,
                            child: ChosenMark(size: wide ? 32 : 26),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  wide ? 12 : 8,
                  0,
                  wide ? 12 : 4,
                  0,
                ),
                child: ControlInk(
                  color: t.ink,
                  builder: (context, ink) => Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TitleText(
                      genre.name,
                      role: TitleRole.group,
                      color: ink,
                      maxLines: 2,
                      wholeWords: true,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
