import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/image/greyed.dart';
import 'package:flumael/theme/field_color.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Somewhere music comes from, as a tile in the colour of one of its covers.
/// Chosen, its cover grows until it fills the tile; one that is [away] is grey.
class SourceTile extends ConsumerWidget {
  final ArtworkRef? artwork;

  /// Stands where there is no cover.
  final IconData icon;
  final String title;
  final String subtitle;

  /// The [subtitle] says something is wrong.
  final bool wrong;
  final bool inUse;
  final bool away;
  final bool busy;

  /// How much of it has been read, while it is.
  final double? read;
  final VoidCallback? onTap;
  final List<Widget> Function(BuildContext context)? menu;

  const SourceTile({
    super.key,
    required this.artwork,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.wrong = false,
    this.inUse = false,
    this.away = false,
    this.busy = false,
    this.read,
    this.onTap,
    this.menu,
  });

  static const double _pad = FlumaelTokens.boxPad;
  static const double _foot = 14;
  static const double _cover = 60;
  static const double _gap = 20;

  /// The two sizes of a name: in a tile among others, and in the one that
  /// fills the page's width.
  static const double _name = 18;
  static const double _chosen = 22;
  static const double _alone = 32;
  static const double _line = 1.3;

  static double _words(BuildContext context, {bool large = false}) {
    final scaler = MediaQuery.textScalerOf(context);
    return scaler.scale(large ? _alone : _chosen) * _line +
        scaler.scale(14) * (20 / 14);
  }

  /// The least height a tile's cover and words stand in.
  static double leastHeight(BuildContext context) =>
      _pad + _cover + _gap + _words(context) + _foot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = away ? null : artwork;
    final colour = shown == null
        ? null
        : ref.watch(coverColorProvider(shown)).value;
    final region = CoverScope.surface(
      artwork: shown,
      child: Builder(
        builder: (context) => LayoutBuilder(
          builder: (context, box) => SpringTo.number(
            value: inUse ? 1 : 0,
            spring: FlumaelSprings.calm,
            builder: (context, share, _) =>
                _draw(context, box.biggest, share.clamp(0.0, 1.0), colour),
          ),
        ),
      ),
    );
    return menu == null
        ? region
        : AppMenuRegion(contextMenuBuilder: menu!, child: region);
  }

  Widget _draw(BuildContext context, Size size, double on, Color? colour) {
    final t = FlumaelTokens.of(context);
    final page = FlumaelTokens.page(context);
    // In use it is a field of its cover's colour, with the ink that reads on
    // it; without one, of the page's strongest.
    final field = colour == null ? page.primary : fieldFor(colour);
    final fieldInkOf = colour == null ? page.onPrimary : fieldInk(field);
    final ink = Color.lerp(t.ink, fieldInkOf, on)!;
    final quiet = Color.lerp(t.inkMuted, fieldInkOf, on)!;
    final large = size.height >= 200 && size.width >= 280;
    final radius = ui.lerpDouble(FlumaelShape.pane, FlumaelShape.lPlus, on)!;
    final small = math.max(
      0.0,
      size.height - _pad - _gap - _words(context, large: large) - _foot,
    );
    final from = Rect.fromLTWH(_pad, _pad, small, small);
    final to = Offset.zero & size;
    final reading = read;

    return Pressable(
      onTap: busy ? null : onTap,
      selected: inUse,
      shape: ControlShape.rounded(radius),
      pressedScale: FlumaelTokens.pressLarge,
      overlayColor: ink,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          color: Color.lerp(
            t.ground,
            reading == null ? field : coverTone(field, 0.18),
            on,
          )!,
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              children: [
                if (artwork case final artwork?)
                  _at(
                    Rect.lerp(from, to, on)!,
                    _Read(
                      share: on == 0 ? null : reading,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          ui.lerpDouble(FlumaelShape.lPlus, 0, on)!,
                        ),
                        child: _Cover(
                          artwork: artwork,
                          icon: icon,
                          // One size all the way: it is drawn, not read
                          // again, as it grows.
                          drawn: inUse || on > 0 ? size.longestSide : small,
                          away: away,
                        ),
                      ),
                    ),
                  )
                else
                  // Out of the way of what says it is in use.
                  PositionedDirectional(
                    start: _pad + (size.width - 2 * _pad - _cover) * on,
                    top: _pad,
                    child: SizedBox.square(
                      dimension: _cover,
                      child: Icon(icon, size: 36, color: quiet),
                    ),
                  ),
                if (on > 0) ...[
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: math.min(
                      size.height,
                      math.max(
                        _words(context, large: large) + 60,
                        size.height / 2,
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            field.withValues(alpha: 0),
                            field.withValues(alpha: 0.9 * on),
                            field.withValues(alpha: on),
                          ],
                          stops: const [0, 0.48, 1],
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: FlumaelTokens.controlGap,
                    top: FlumaelTokens.controlGap,
                    child: Opacity(
                      opacity: on,
                      child: _InUse(fill: fieldInkOf, ink: field),
                    ),
                  ),
                ],
                PositionedDirectional(
                  start: _pad,
                  end: _pad,
                  bottom: _foot,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FlumaelTokens.text(
                          large
                              ? ui.lerpDouble(_chosen, _alone - 4, on)!
                              : ui.lerpDouble(_name, _chosen, on)!,
                          color: ink,
                          weight: FontWeight.w600,
                          height: _line,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FlumaelTokens.meta(
                          color: wrong && !inUse ? page.danger : quiet,
                        ),
                      ),
                    ],
                  ),
                ),
                PositionedDirectional(
                  end: FlumaelTokens.inlineGap,
                  top: FlumaelTokens.inlineGap,
                  child: AnimatedSwitcher(
                    duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
                    child: busy
                        ? const SizedBox.square(
                            dimension: FlumaelTokens.controlM,
                            child: Center(child: FlumaelLoading()),
                          )
                        : menu == null || inUse
                        ? null
                        : MenuDrop(
                            menuBuilder: menu!,
                            builder: (context, toggle) => FlumaelIconButton(
                              icon: AppIcons.more_horiz,
                              color: ink,
                              tooltip: AppLocalizations.of(
                                context,
                              ).menuMoreOptionsFor(title),
                              onTap: toggle,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _at(Rect rect, Widget child) => PositionedDirectional(
    start: rect.left,
    top: rect.top,
    width: rect.width,
    height: rect.height,
    child: child,
  );
}

class _InUse extends StatelessWidget {
  final Color fill;
  final Color ink;

  const _InUse({required this.fill, required this.ink});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: FlumaelTokens.controlS),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
    child: Text(
      AppLocalizations.of(context).settingsServersInUse,
      style: FlumaelTokens.titleS(color: ink),
    ),
  );
}

/// A square cover that fills what it is given, a little of its head kept.
class _Cover extends StatelessWidget {
  final ArtworkRef artwork;
  final IconData icon;
  final double drawn;
  final bool away;

  const _Cover({
    required this.artwork,
    required this.icon,
    required this.drawn,
    required this.away,
  });

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.cover,
    alignment: const Alignment(0, -0.2),
    clipBehavior: Clip.hardEdge,
    child: ColorFiltered(
      colorFilter: away ? Greyed.on : Greyed.off,
      child: CommonImage(
        artwork: artwork,
        placeholderIcon: icon,
        width: drawn,
        height: drawn,
        borderRadius: 0,
      ),
    ),
  );
}

/// As much of [child] as has been read, from the start; all of it with no
/// [share].
class _Read extends StatelessWidget {
  final double? share;
  final Widget child;

  const _Read({required this.share, required this.child});

  @override
  Widget build(BuildContext context) => SpringTo.number(
    value: share ?? 1,
    spring: FlumaelSprings.calm,
    builder: (context, share, child) => ClipRect(
      clipper: _FromStart(share.clamp(0.0, 1.0), Directionality.of(context)),
      child: child,
    ),
    child: child,
  );
}

class _FromStart extends CustomClipper<Rect> {
  final double share;
  final TextDirection direction;

  const _FromStart(this.share, this.direction);

  @override
  Rect getClip(Size size) {
    final width = size.width * share;
    return direction == TextDirection.ltr
        ? Rect.fromLTWH(0, 0, width, size.height)
        : Rect.fromLTWH(size.width - width, 0, width, size.height);
  }

  @override
  bool shouldReclip(_FromStart old) =>
      old.share != share || old.direction != direction;
}

/// [SourceTile]s two and two, or one that is as wide as the page.
class SourceGrid extends StatelessWidget {
  final List<Widget> tiles;

  /// A single tile takes the whole width.
  final bool fills;

  const SourceGrid({super.key, required this.tiles, this.fills = false});

  /// From this width of a tile there is room for one more beside it.
  static const double _tile = 320;

  /// The least a tile is wide, at the usual text size.
  static const double _least = 120;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = FlumaelTokens.paneGap;
      final alone = fills && tiles.length == 1;
      final least = MediaQuery.textScalerOf(context).scale(_least);
      final across = alone || (box.maxWidth - gap) / 2 < least
          ? 1
          : math.max(2, ((box.maxWidth + gap) / (_tile + gap)).floor());
      final width = (box.maxWidth - gap * (across - 1)) / across;
      final height = math.max(
        SourceTile.leastHeight(context),
        alone
            ? math.min(width * 0.89, 320.0)
            : across == 1
            ? 0.0
            : width * 0.715,
      );
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final tile in tiles)
            SizedBox(
              key: tile.key,
              // The last of a line must not fall off it for a rounding.
              width: (width * 100).floorToDouble() / 100,
              height: height,
              child: tile,
            ),
        ],
      );
    },
  );
}
