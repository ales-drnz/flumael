import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart'
    show largeArtworkSize;
import 'package:flumael/shared/widgets/image/artwork_image.dart';
import 'package:flumael/shared/widgets/image/cover_source.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The corner of a cover drawn at [size], wherever it stands: one for every
/// cover that is more than a small one ([FlumaelShape.cover]), less for those
/// of the rows. Nothing else gives a cover its corner.
double artworkBorderRadius(double size) => switch (size) {
  <= 24 => FlumaelShape.xs,
  <= 48 => FlumaelShape.s,
  <= 64 => FlumaelShape.m,
  <= 88 => FlumaelShape.l,
  _ => FlumaelShape.cover,
};

/// Thin dispatcher between the artwork sources used across the
/// app:
///
/// - `imageBytes` → in-memory `Image.memory` (a downloaded track's cover, read
///   from the offline store)
/// - `artwork` (an [ArtworkRef]) → [ArtworkImage], which resolves
///   single OR composite via the unified `artworkPathProvider`
///
/// When none of the above is set, renders the placeholder with
/// [placeholderIcon].
///
/// The display-only props (width, height, border, shape) are the same for both;
/// all artwork resolution, caching and fetching lives behind [ArtworkImage] and
/// `artworkPathProvider`.
class CommonImage extends StatelessWidget {
  /// Server-scoped artwork reference (single or composite).
  final ArtworkRef? artwork;

  /// Raw bytes: the cover of a downloaded track, read from the offline store.
  /// Wins over [artwork], so the player shows it instantly without going
  /// through the cache pipeline.
  final Uint8List? imageBytes;

  final IconData placeholderIcon;
  final double? width;
  final double? height;

  /// `null` → auto: derived from the rendered width via
  /// [artworkBorderRadius]. The widget falls back to a [LayoutBuilder]
  /// when [width] isn't a finite literal so the radius adapts to
  /// whatever the parent hands us. Pass a value only where another
  /// shape does the cutting (0), or for a picture that is not a cover.
  final double? borderRadius;

  final BoxShape shape;
  final double? iconSize;

  /// Default `false`: the 300 ms opacity fade runs on cold decode (after a
  /// clear and refetch, or first-ever paint) and gives newly-loaded artwork a
  /// soft entry instead of popping in. Cache hits are unaffected:
  /// `wasSynchronouslyLoaded` short-circuits the AnimatedOpacity, so scrolling
  /// through grids of already-decoded covers pays nothing. Pass `true` where
  /// the fade fights another transition (the player's cover, which fades with
  /// its track).
  final bool disableFade;

  /// Accessibility label for the rendered artwork.
  ///
  /// `null` — the default — means **decorative**: the image is excluded
  /// from the semantics tree, so a screen reader goes straight to the
  /// title next to it rather than announcing an anonymous "image" first.
  /// Almost every artwork surface in this app sits beside a `Text` with
  /// the same name, which is why the default is the silent one.
  ///
  /// Pass a label only where the artwork is the *only* thing carrying the
  /// item's identity: the cover-only Home grid tiles, the player art.
  final String? semanticLabel;

  /// See [ArtworkImage.sharp].
  final bool sharp;

  const CommonImage({
    super.key,
    this.artwork,
    this.imageBytes,
    required this.placeholderIcon,
    this.width,
    this.height,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.iconSize,
    this.disableFade = false,
    this.semanticLabel,
    this.sharp = true,
  });

  // ─── Helpers ──────────────────────────────────────────────────────────────

  static double? _finiteOr(double? v) => v != null && v.isFinite ? v : null;

  /// Adds the single image semantics node, or none at all. [Semantics] is
  /// a proxy widget — it annotates without laying out — so this never
  /// changes what is painted or where.
  ///
  /// Not applied to the [ArtworkImage] branch: that widget takes the
  /// label itself and annotates its own subtree, and two nested nodes
  /// carrying the same label would be read out twice.
  Widget _annotate(Widget child) {
    final label = semanticLabel;
    if (label == null) return child;
    return Semantics(container: true, image: true, label: label, child: child);
  }

  Widget _placeholder(BuildContext context, double radius) {
    // A tone of the ink over whatever it stands on (ground, card, a
    // tinted face), and a muted glyph: no Material surface roles.
    final t = FlumaelTokens.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: t.softStrong,
        borderRadius: shape == BoxShape.circle
            ? BorderRadius.circular(1000)
            : BorderRadius.circular(radius),
      ),
      child: Center(
        child: Icon(
          placeholderIcon,
          size:
              iconSize ?? ((_finiteOr(width) ?? _finiteOr(height) ?? 80) * 0.4),
          color: t.inkMuted,
        ),
      ),
    );
  }

  Widget _clipFromMemory(BuildContext context, Uint8List bytes, double radius) {
    // Whatever the file holds, no larger than it is drawn, or than a large copy.
    final drawn = _finiteOr(width) ?? _finiteOr(height);
    final most = drawn == null
        ? largeArtworkSize
        : math.min(
            largeArtworkSize,
            (drawn * MediaQuery.devicePixelRatioOf(context) / 64).ceil() * 64,
          );
    return ClipRRect(
      borderRadius: shape == BoxShape.circle
          ? BorderRadius.circular(1000)
          : BorderRadius.circular(radius),
      child: Image.memory(
        bytes,
        cacheWidth: most,
        width: width,
        height: height,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        // The node is applied once, around the whole widget, by
        // [_annotate] — the image and its error placeholder have to read
        // the same and only one of them may own the label.
        excludeFromSemantics: true,
        errorBuilder: (ctx, _, _) => _placeholder(ctx, radius),
      ),
    );
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  Widget _build(BuildContext context, double radius) {
    if (imageBytes != null) {
      return _annotate(_clipFromMemory(context, imageBytes!, radius));
    }

    if (artwork != null) {
      return ArtworkImage(
        artwork: artwork!,
        width: width,
        height: height,
        // Pass the resolved radius down so ArtworkImage doesn't need
        // its own LayoutBuilder when chained from CommonImage.
        borderRadius: radius,
        shape: shape,
        placeholderIcon: placeholderIcon,
        iconSize: iconSize,
        disableFade: disableFade,
        semanticLabel: semanticLabel,
        sharp: sharp,
      );
    }

    return _annotate(_placeholder(context, radius));
  }

  @override
  Widget build(BuildContext context) => CoverSource(child: _sized(context));

  Widget _sized(BuildContext context) {
    final explicit = borderRadius;
    if (explicit != null) return _build(context, explicit);

    // Width-bound short circuit: if [width] is a finite literal we can
    // resolve the radius without paying for a LayoutBuilder. This is
    // the common case (track tile, row covers)
    // since callers usually know the artwork size.
    final finiteWidth = _finiteOr(width);
    if (finiteWidth != null) {
      return _build(context, artworkBorderRadius(finiteWidth));
    }

    // [width] is null or `double.infinity` (e.g. a cover card's
    // grid-sized artwork). Defer to layout: the LayoutBuilder reads
    // the actual paint width and feeds it into [artworkBorderRadius].
    return LayoutBuilder(
      builder: (ctx, c) => _build(ctx, artworkBorderRadius(c.maxWidth)),
    );
  }
}
