import 'dart:math' as math;

import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/genre_icon.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/library/piece_flights.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/welcome/taste/genre_wall.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A piece as the dock draws it.
typedef Piece = ({String id, MediaEntity? picture, IconData icon, bool round});

Piece pieceOf(MediaEntity e) => (
  id: e.id,
  picture: e,
  icon: entityIcon(e),
  round: e.type == MediaItemType.artist,
);

Piece pieceOfGenre(GenreChoice g) => (
  id: genrePiece(g),
  picture: g.covers.firstOrNull,
  icon: genreIcon(g.name),
  round: false,
);

/// One kind of what was picked, and the way back to where it was.
typedef PieceGroup = ({String label, List<Piece> pieces, VoidCallback onTap});

/// The foot of the start: what was picked in the other steps, beside the one
/// button. As the first grows the second draws in; the whole stays as wide.
class TasteDock extends StatelessWidget {
  final List<PieceGroup> groups;
  final String label;

  /// Nothing was picked here: the button is a quiet one.
  final bool quiet;
  final bool loading;
  final VoidCallback onGo;

  const TasteDock({
    super.key,
    required this.groups,
    required this.label,
    required this.quiet,
    required this.loading,
    required this.onGo,
  });

  static const double _pad = FlumaelTokens.inlineGap;
  static const double _button = FlumaelTokens.controlXL;
  static const double height = _button + 2 * _pad;
  static const double maxWidth = 520;

  static const double _piece = 40;

  /// How far a piece stands from the one before, and from another kind's.
  static const double _step = 28;
  static const double _apart = 12;

  /// The pill's round end asks more room than its sides.
  static const double _end = 16;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final large = MediaQuery.textScalerOf(context).scale(16) > 22;
        final most = c.maxWidth * (large ? 0.36 : 0.58);
        final shown = [
          for (final g in groups)
            if (g.pieces.isNotEmpty) g,
        ];
        final gaps = shown.isEmpty ? 0.0 : (shown.length - 1) * _apart;
        final steps = [
          for (final g in shown) g.pieces.length - 1,
        ].fold(0, (a, b) => a + b);
        final least = shown.length * _piece + gaps + _end + _pad;
        final step = steps == 0
            ? _step
            : ((most - least) / steps).clamp(4.0, _step);
        final tray = shown.isEmpty ? 0.0 : least + steps * step;
        return AnimatedContainer(
          duration: FlumaelMotion.state,
          // The button alone needs nothing round it.
          decoration: ShapeDecoration(
            color: t.surfaceContainerHighest.withValues(
              alpha: shown.isEmpty ? 0 : 1,
            ),
            shape: const StadiumBorder(),
          ),
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: _pad),
              child: Row(
                children: [
                  SpringTo.number(
                    value: math.min(tray, most),
                    spring: FlumaelSprings.calm,
                    builder: (context, width, child) =>
                        SizedBox(width: math.max(0, width), child: child),
                    child: _Tray(groups: shown, step: step),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _pad),
                      child: FlumaelButton(
                        label: label,
                        size: ControlSize.l,
                        style: quiet
                            ? FlumaelButtonStyle.soft
                            : FlumaelButtonStyle.primary,
                        loading: loading,
                        expand: true,
                        shrinks: true,
                        onTap: onGo,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Tray extends StatelessWidget {
  final List<PieceGroup> groups;
  final double step;

  const _Tray({required this.groups, required this.step});

  @override
  Widget build(BuildContext context) {
    var left = TasteDock._end;
    final places = <Widget>[];
    for (final g in groups) {
      final width = TasteDock._piece + (g.pieces.length - 1) * step;
      places.add(
        _Moving(
          key: ValueKey(g.label),
          left: left,
          width: width,
          child: Pressable(
            onTap: g.onTap,
            semanticLabel: '${g.label}, ${g.pieces.length}',
            shape: const ControlShape.rounded(FlumaelShape.s),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (i, p) in g.pieces.indexed)
                  _Moving(
                    key: ValueKey(p.id),
                    left: i * step,
                    width: TasteDock._piece,
                    child: _DockPiece(p),
                  ),
              ],
            ),
          ),
        ),
      );
      left += width + TasteDock._apart;
    }
    return Stack(clipBehavior: Clip.none, children: places);
  }
}

/// Where something stands in the dock, reached by a spring.
class _Moving extends StatelessWidget {
  final double left;
  final double width;
  final Widget child;

  const _Moving({
    super.key,
    required this.left,
    required this.width,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => SpringTo.number(
    value: left,
    spring: FlumaelSprings.calm,
    builder: (context, left, child) =>
        Positioned(left: left, top: 0, bottom: 0, width: width, child: child!),
    child: child,
  );
}

/// One piece, with a line of the dock's own colour round it: they overlap.
class _DockPiece extends ConsumerWidget {
  final Piece piece;

  const _DockPiece(this.piece);

  static const double _line = 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final corner = piece.round
        ? TasteDock._piece / 2
        : artworkBorderRadius(TasteDock._piece);
    return Center(
      child: SizedBox.square(
        dimension: TasteDock._piece,
        child: PieceSpot(
          id: piece.id,
          picture: piece.picture,
          icon: piece.icon,
          corner: corner,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -_line,
                top: -_line,
                right: -_line,
                bottom: -_line,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: FlumaelTokens.of(context).surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(corner + _line),
                  ),
                ),
              ),
              CommonImage(
                artwork: piece.picture?.toArtworkRef(
                  ref.watch(currentServerIdProvider),
                ),
                placeholderIcon: piece.icon,
                width: TasteDock._piece,
                height: TasteDock._piece,
                borderRadius: corner,
                disableFade: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
