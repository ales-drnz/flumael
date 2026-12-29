import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/theme/field_color.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The colour of the pictures: the playing cover's, whatever the choice, since
/// they show the others too, a grey one as well. An invented one only where
/// nothing plays, or its cover has none to take.
class ExampleColour extends Notifier<Color> {
  @override
  Color build() {
    final artwork = ref.watch(playingArtworkProvider);
    if (artwork == null) return exampleCover;
    final read = ref.watch(coverColorProvider(artwork));
    if (read.isLoading && !read.hasValue) return stateOrNull ?? exampleCover;
    return read.value ?? exampleCover;
  }
}

final exampleColourProvider =
    NotifierProvider.autoDispose<ExampleColour, Color>(ExampleColour.new);

/// The theme, chosen by its looks: the app small in each. A drawing, with an
/// invented cover, in the colour of what plays.
class ThemeCards extends ConsumerWidget {
  const ThemeCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(themeControllerProvider.select((s) => s.mode));
    final colour = ref.watch(
      themeControllerProvider.select((s) => s.albumColour),
    );
    return _Cards(
      label: l10n.settingsAppearanceThemeSection,
      cards: [
        for (final (value, label) in [
          (ThemeMode.system, l10n.settingsAppearanceThemeModeSystem),
          (ThemeMode.light, l10n.settingsAppearanceThemeModeLight),
          (ThemeMode.dark, l10n.settingsAppearanceThemeModeDark),
        ])
          (
            label: label,
            selected: value == mode,
            onTap: () =>
                ref.read(themeControllerProvider.notifier).setThemeMode(value),
            picture: (wide) => switch (value) {
              ThemeMode.light => _Miniature(Brightness.light, colour, wide),
              ThemeMode.dark => _Miniature(Brightness.dark, colour, wide),
              ThemeMode.system => Stack(
                fit: StackFit.expand,
                children: [
                  _Miniature(Brightness.light, colour, wide),
                  ClipPath(
                    clipper: _HalfClip(),
                    child: _Miniature(Brightness.dark, colour, wide),
                  ),
                ],
              ),
            },
          ),
      ],
    );
  }
}

/// How far the playing album's colour goes, chosen by its looks, and what the
/// choice means in a line under them.
class AlbumColourCards extends ConsumerWidget {
  const AlbumColourCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = FlumaelTokens.of(context);
    final chosen = ref.watch(
      themeControllerProvider.select((s) => s.albumColour),
    );
    final brightness = Theme.of(context).brightness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Cards(
          label: l10n.settingsAppearanceAlbumColour,
          cards: [
            for (final (value, label) in [
              (AlbumColour.off, l10n.settingsAppearanceAlbumColourOff),
              (AlbumColour.player, l10n.settingsAppearanceAlbumColourPlayer),
              (
                AlbumColour.everywhere,
                l10n.settingsAppearanceAlbumColourEverywhere,
              ),
            ])
              (
                label: label,
                selected: value == chosen,
                onTap: () => ref
                    .read(themeControllerProvider.notifier)
                    .setAlbumColour(value),
                picture: (wide) => _Miniature(brightness, value, wide),
              ),
          ],
        ),
        const SizedBox(height: FlumaelTokens.controlGap),
        // All three laid out, one shown: a choice moves nothing under it.
        Stack(
          children: [
            for (final (value, words) in [
              (AlbumColour.off, l10n.settingsAppearanceAlbumColourOffBody),
              (
                AlbumColour.player,
                l10n.settingsAppearanceAlbumColourPlayerBody,
              ),
              (
                AlbumColour.everywhere,
                l10n.settingsAppearanceAlbumColourEverywhereBody,
              ),
            ])
              Semantics(
                excludeSemantics: value != chosen,
                liveRegion: value == chosen,
                child: AnimatedOpacity(
                  opacity: value == chosen ? 1 : 0,
                  duration: FlumaelMotion.swap(context, FlumaelMotion.state),
                  child: Text(
                    words,
                    style: FlumaelTokens.meta(color: t.inkMuted, height: 1.35),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

typedef _Card = ({
  String label,
  bool selected,
  VoidCallback onTap,
  Widget Function(bool wide) picture,
});

/// Cards of one size, side by side across the room there is.
class _Cards extends StatelessWidget {
  /// What is chosen, for a screen reader.
  final String label;
  final List<_Card> cards;

  const _Cards({required this.label, required this.cards});

  /// From here a picture has the shape of a computer's window.
  static const double wideFrom = 480;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: label,
    child: LayoutBuilder(
      builder: (context, c) => Row(
        spacing: FlumaelTokens.inlineGap,
        children: [
          for (final card in cards)
            Expanded(child: _LookCard(card, wide: c.maxWidth >= wideFrom)),
        ],
      ),
    ),
  );
}

class _LookCard extends StatelessWidget {
  final _Card card;
  final bool wide;

  const _LookCard(this.card, {required this.wide});

  /// The picture's corners are the card's less the room between them.
  static const double _pad = FlumaelTokens.inlineGap;
  static const double _corner = FlumaelShape.lPlus;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        child: Pressable(
          onTap: card.onTap,
          semanticLabel: card.label,
          selected: card.selected,
          shape: const ControlShape.rounded(_corner),
          pressedShape: const ControlShape.rounded(FlumaelShape.m),
          fill: card.selected ? t.secondaryContainer : t.surfaceContainerHigh,
          side: card.selected
              ? BorderSide(color: t.primary, width: 2)
              : BorderSide.none,
          overlayColor: t.ink,
          child: Padding(
            padding: const EdgeInsets.all(_pad),
            child: Column(
              children: [
                ClipRRect(
                  // Cut together, or the light half shows round the dark one.
                  clipBehavior: Clip.antiAliasWithSaveLayer,
                  borderRadius: BorderRadius.circular(_corner - _pad),
                  child: AspectRatio(
                    aspectRatio: wide ? 1.6 : 1.3,
                    child: card.picture(wide),
                  ),
                ),
                const SizedBox(height: FlumaelTokens.inlineGap),
                Text(
                  card.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.meta(
                    color: card.selected ? t.onSecondaryContainer : t.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// From the top right corner to the bottom left one.
class _HalfClip extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_HalfClip old) => false;
}

/// The app, very small: on a wide window the sidebar's lines, a page and the
/// player; on a phone a page and the player's pill. The cover is drawn as well:
/// only its colour is that of the one that plays.
class _Miniature extends ConsumerWidget {
  final Brightness brightness;
  final AlbumColour colour;
  final bool wide;

  const _Miniature(this.brightness, this.colour, this.wide);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = ref.watch(exampleColourProvider);
    final (page, frame) = AlbumTones.of(
      colour == AlbumColour.everywhere ? cover : null,
      brightness,
    );
    final player = FlumaelTokens.field(
      colour == AlbumColour.off ? neutralField : cover,
      brightness,
    );
    return LayoutBuilder(
      builder: (context, c) {
        final p = _Plan(c.biggest, wide: wide);
        return CustomPaint(
          size: Size.infinite,
          painter: _MiniaturePainter(page, frame, player, cover, p),
        );
      },
    );
  }
}

/// Where the parts of a miniature stand.
class _Plan {
  final Size size;
  final bool wide;

  const _Plan(this.size, {required this.wide});

  double get u => size.shortestSide / 24;

  Rect get player => wide
      ? Rect.fromLTRB(size.width * 0.72, u, size.width - u, size.height - u)
      : Rect.fromLTRB(
          u * 2,
          size.height - u * 6.5,
          size.width - u * 2,
          size.height - u * 2,
        );

  double get playerCorner => wide ? u * 3 : player.height / 2;

  Rect get page => wide
      ? Rect.fromLTRB(size.width * 0.2, u, player.left - u, size.height - u)
      : Offset.zero & size;

  Rect get cover {
    final gap = wide ? u * 1.5 : u * 0.75;
    final side = wide ? player.width - gap * 2 : player.height - gap * 2;
    return Rect.fromLTWH(player.left + gap, player.top + gap, side, side);
  }

  double get coverCorner => wide ? u * 1.5 : cover.height / 2;
}

class _MiniaturePainter extends CustomPainter {
  final FlumaelTokens page;
  final FlumaelTokens frame;
  final FlumaelTokens player;
  final Color cover;
  final _Plan plan;

  const _MiniaturePainter(
    this.page,
    this.frame,
    this.player,
    this.cover,
    this.plan,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final u = plan.u;
    void block(Rect r, double radius, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(radius)),
      Paint()..color = color,
    );
    void line(double x, double y, double w, Color color, [double h = 1.4]) =>
        block(Rect.fromLTWH(x, y, w, u * h), u, color);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = plan.wide ? frame.surfaceContainer : page.surface,
    );
    final p = plan.page;
    if (plan.wide) {
      final w = p.left - u * 4;
      block(
        Rect.fromLTWH(u, u * 2, p.left - u * 2, u * 3),
        u * 1.5,
        frame.surfaceContainerHighest,
      );
      for (var i = 0; i < 4; i++) {
        line(u * 2, u * (7 + i * 3), w * (i.isEven ? 1 : 0.7), frame.inkMuted);
      }
      block(p, u * 3, page.surface);
    }

    final left = p.left + u * 2;
    final width = p.width - u * 4;
    line(left, p.top + u * 2, width * 0.45, page.ink, 2);
    final covers = plan.wide ? 3 : 2;
    final side = (width - u * (covers - 1)) / covers;
    final top = p.top + u * 6;
    final high = plan.wide ? side : plan.player.top - u * 1.5 - top;
    for (var i = 0; i < covers; i++) {
      block(
        Rect.fromLTWH(left + i * (side + u), top, side, high),
        u * 1.5,
        page.surfaceContainerHighest,
      );
    }
    if (plan.wide) {
      // A list under them, as far as the page goes.
      final from = top + high + u * 1.5;
      block(
        Rect.fromLTRB(left, from, left + width, p.bottom - u * 2),
        u * 1.5,
        page.surfaceContainer,
      );
    }

    final f = plan.player;
    block(f, plan.playerCorner, player.surface);
    final c = plan.cover;
    paintExampleCover(canvas, c, plan.coverCorner, cover);
    if (plan.wide) {
      line(c.left, c.bottom + u * 1.5, c.width * 0.7, player.ink);
      line(c.left, c.bottom + u * 3.7, c.width * 0.45, player.inkMuted, 1);
      block(
        Rect.fromLTRB(c.left, f.bottom - u * 5, c.right, f.bottom - u * 1.5),
        u * 1.4,
        player.primary,
      );
    } else {
      line(c.right + u, f.center.dy - u * 0.6, f.width * 0.35, player.ink, 1.2);
      canvas.drawCircle(
        f.centerRight - Offset(f.height / 2, 0),
        c.height / 2,
        Paint()..color = player.primary,
      );
    }
  }

  @override
  bool shouldRepaint(_MiniaturePainter old) =>
      old.page != page ||
      old.frame != frame ||
      old.player != player ||
      old.cover != cover ||
      old.plan.size != plan.size;
}

/// A shape on its way to another, step by step, in tones of [cover]: the
/// language of the invented covers in the project's pictures.
void paintExampleCover(Canvas canvas, Rect r, double corner, Color cover) {
  const steps = 5;
  final side = r.shortestSide;
  canvas
    ..save()
    ..clipRRect(RRect.fromRectAndRadius(r, Radius.circular(corner)))
    ..drawRect(r, Paint()..color = cover);
  for (var i = 0; i < steps; i++) {
    final k = i / (steps - 1);
    double way(double from, double to) => from + (to - from) * k;
    canvas.drawPath(
      StarBorder(
        points: 6,
        innerRadiusRatio: way(0.9, 0.66),
        pointRounding: way(0.7, 0.5),
        valleyRounding: way(0.1, 0.35),
      ).getOuterPath(
        Rect.fromCircle(
          center:
              r.topLeft +
              Offset(side * way(0.25, 0.64), side * way(0.75, 0.36)),
          radius: side * way(0.19, 0.37),
        ),
      ),
      Paint()..color = coverTone(cover, way(-0.55, 0.78)),
    );
  }
  canvas.restore();
}

/// The invented cover of a picture, where nothing plays.
class ExampleCover extends StatelessWidget {
  final double size;

  const ExampleCover({super.key, required this.size});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _ExampleCoverPainter(artworkBorderRadius(size)),
  );
}

class _ExampleCoverPainter extends CustomPainter {
  final double corner;

  const _ExampleCoverPainter(this.corner);

  @override
  void paint(Canvas canvas, Size size) =>
      paintExampleCover(canvas, Offset.zero & size, corner, exampleCover);

  @override
  bool shouldRepaint(_ExampleCoverPainter old) => old.corner != corner;
}
