import 'dart:ui' show lerpDouble;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/wall/wall_covers.dart';
import 'package:flumael/shared/widgets/wall/wall_grid.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where a square of the wall goes, and its corner there.
typedef WallPlace = ({Rect rect, double corner});

/// The wall: grey squares, then a cover on each as it comes, then the ones
/// that stay alone. In the first run those are the genres' covers, which the
/// genres' own tiles take over in place; on Home they fly to their [places].
class WallView extends StatelessWidget {
  final WallGrid grid;
  final WallCovers covers;

  /// The ones that stay when the others go.
  final Set<WallCell> stay;

  /// Where some of those go, and how much of the way they have made.
  final Map<WallCell, WallPlace> places;
  final double way;

  /// Where something else stands: nothing is drawn there.
  final Set<WallCell> taken;

  /// Over the title too, once there is none.
  final bool whole;

  /// The squares nothing hangs on are gone: a small library stands alone.
  final bool bare;

  /// Seconds since the others began to go; null before that.
  final double? going;

  const WallView({
    super.key,
    required this.grid,
    required this.covers,
    required this.stay,
    required this.whole,
    required this.bare,
    required this.going,
    this.places = const {},
    this.way = 0,
    this.taken = const {},
  });

  static const double _apart = 0.065;
  static const double _goes = 0.24;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final cells = [
      for (final c in grid.cells)
        if (!taken.contains(c)) c,
    ];
    final most = grid.fromHeart(cells.last);
    return ExcludeSemantics(
      child: Stack(
        children: [
          // What travels goes over the rest.
          for (final cell in [
            ...cells.where((c) => !places.containsKey(c)),
            ...cells.where(places.containsKey),
          ])
            Positioned.fromRect(
              key: ValueKey(cell),
              rect: switch (places[cell]) {
                final place? => Rect.lerp(grid.rect(cell), place.rect, way)!,
                null => grid.rect(cell),
              },
              child: _Square(
                album: cell.$2 < 0 && !whole ? null : covers[cell],
                ground:
                    cell.$2 < 0 ||
                        places.containsKey(cell) ||
                        (bare && !covers.holds(cell))
                    ? null
                    : Color.lerp(
                        t.surfaceContainerHigh,
                        t.surfaceContainer,
                        (grid.fromHeart(cell) / (most + 2)).clamp(0, 1),
                      ),
                corner: switch (places[cell]) {
                  final place? => lerpDouble(grid.corner, place.corner, way)!,
                  null => grid.corner,
                },
                left: _left(cell, most),
              ),
            ),
        ],
      ),
    );
  }

  /// How much of a square is still there.
  double _left(WallCell cell, double most) {
    final going = this.going;
    if (going == null || stay.contains(cell)) return 1;
    // The farthest first, so the genres are seen from the edges in; and
    // whatever stands where the title will.
    final away = cell.$2 < 0 ? most : grid.fromHeart(cell);
    final v = ((going - (most - away) * _apart) / _goes).clamp(0.0, 1.0);
    return 1 - Curves.easeInOut.transform(v);
  }
}

class _Square extends ConsumerWidget {
  final MediaEntity? album;
  final Color? ground;
  final double corner;
  final double left;

  const _Square({
    required this.album,
    required this.ground,
    required this.corner,
    required this.left,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) => Opacity(
    opacity: left,
    child: Transform.scale(
      scale: 0.86 + 0.14 * left,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedOpacity(
            opacity: ground == null ? 0 : 1,
            duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ground ?? FlumaelTokens.of(context).surfaceContainer,
                borderRadius: BorderRadius.circular(corner),
              ),
            ),
          ),
          SpringTo.number(
            value: album == null ? 0 : 1,
            spring: FlumaelSprings.calm,
            builder: (context, v, child) => Opacity(
              opacity: (v * 3).clamp(0, 1),
              child: Transform.scale(scale: 0.7 + 0.3 * v, child: child),
            ),
            child: album == null
                ? null
                : CommonImage(
                    key: ValueKey(album!.id),
                    artwork: album!.toArtworkRef(
                      ref.watch(currentServerIdProvider),
                    ),
                    placeholderIcon: AppIcons.album,
                    width: double.infinity,
                    height: double.infinity,
                    borderRadius: corner,
                  ),
          ),
        ],
      ),
    ),
  );
}
