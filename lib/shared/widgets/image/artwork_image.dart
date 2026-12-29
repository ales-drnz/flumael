import 'dart:typed_data';

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart'
    show artworkCacheSize;
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart'
    show artworkBorderRadius;
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Server-scoped artwork widget — the canonical way to render an
/// item's artwork.
///
/// Watches [artworkBytesProvider] (NOT `artworkPathProvider` directly) and
/// renders the resolved bytes via `Image.memory`. Flutter keys a file image by
/// its path, and a cover fetched again is written at the same one: a file image
/// would keep showing the stale bitmap. See `artwork_bytes_provider.dart` for
/// the full rationale.
///
/// Resolution, caching and fetching all live in [artworkBytesProvider] (which
/// itself awaits `artworkPathProvider`). Multiple instances watching the same
/// [artwork] share a single resolution future via Riverpod's family cache: no
/// duplicate fetches when the same item appears in many widgets at once.
class ArtworkImage extends ConsumerStatefulWidget {
  /// Width, in physical pixels, to decode a cover drawn [logicalExtent]
  /// wide at [devicePixelRatio] — or null to decode it as stored.
  ///
  /// Every cover on disk is 512 px on its shortest side, about 1 MiB decoded,
  /// so Flutter's 100 MiB image cache would hold about a hundred of them: a
  /// scroll through the album grid would evict the covers above it, and the
  /// scroll back decode them all again. A 56 pt list tile at 2× needs 128 px, a
  /// sixteenth of that.
  ///
  /// Rounded up to 64 px steps so tiles of nearly the same size share one
  /// decoded entry instead of fragmenting the cache, and never above the
  /// stored size — that would be an upscale, and a second copy of the same
  /// pixels.
  static int? decodeWidthFor(double logicalExtent, double devicePixelRatio) {
    if (!logicalExtent.isFinite || logicalExtent <= 0) return null;
    final px = (logicalExtent * devicePixelRatio).ceil();
    final bucket = ((px + 63) ~/ 64) * 64;
    return bucket >= artworkCacheSize ? null : bucket;
  }

  /// From this width, in physical pixels, the kept cover would be enlarged by
  /// more than a quarter: the large copy is asked for (`largeArtworkBytes`).
  static const double largeFrom = artworkCacheSize * 1.25;

  /// A cover ready within this from its first frame was here already, on disk
  /// or in memory: it is shown at once, since a fade would only delay it.
  static const atOnce = Duration(milliseconds: 100);

  final ArtworkRef artwork;

  /// Whether the large copy may be asked for. Not where most of the cover is
  /// out of sight, however large it is drawn.
  final bool sharp;

  final double? width;
  final double? height;

  /// `null` → auto: derived from the rendered width via
  /// [artworkBorderRadius], same rule as [CommonImage]. The widget
  /// uses a [LayoutBuilder] internally when [width] isn't a finite
  /// literal so the radius scales with the parent's constraint.
  final double? borderRadius;

  final BoxShape shape;
  final IconData placeholderIcon;
  final double? iconSize;

  /// Default `false`: a cover that comes later than [atOnce], from the network,
  /// fades in over 300 ms instead of popping. One that was here already is
  /// shown at once. Pass `true` where the fade fights another
  /// transition (the player's cover, which fades with its track).
  final bool disableFade;

  /// Accessibility label for the rendered artwork.
  ///
  /// `null` — the default — means **decorative**: the image is excluded
  /// from the semantics tree entirely, so a screen reader walks straight
  /// past it to the title beside it instead of stopping on an anonymous
  /// "image". That is the right answer almost everywhere in this app,
  /// because artwork is nearly always paired with the same name in text.
  ///
  /// Pass a label only where the artwork carries information nothing else on
  /// screen does: the cover-only Home tiles, the player's album art.
  final String? semanticLabel;

  const ArtworkImage({
    super.key,
    required this.artwork,
    this.width,
    this.height,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.placeholderIcon = AppIcons.music_note,
    this.iconSize,
    this.disableFade = false,
    this.semanticLabel,
    this.sharp = true,
  });

  @override
  ConsumerState<ArtworkImage> createState() => _ArtworkImageState();
}

class _ArtworkImageState extends ConsumerState<ArtworkImage> {
  /// Latched on the first non-null frame so the fade never re-fires for
  /// the lifetime of this widget — Flutter's `_ImageState` resets its
  /// own `_wasSynchronouslyLoaded` flag on any re-resolve triggered by
  /// `didChangeDependencies` (e.g. TickerMode toggling when a parent
  /// route pops), which would otherwise replay the 300 ms fade-in on
  /// what is, to the user, the same already-visible artwork.
  ///
  /// Deliberately NOT reset when [ArtworkImage.artwork] changes: songs
  /// promote `albumId` to their cache key, so sibling tracks of one
  /// album reuse this element with a "new" ref that resolves to the
  /// same bytes — replaying the fade there would flicker on every
  /// track change. Genuinely different artwork under a reused element
  /// swaps via `gaplessPlayback` instead (an instant cut, accepted).
  bool _hasEverPainted = false;

  /// The frame this was first drawn in, and whether the cover came so soon
  /// after it that it does not fade ([ArtworkImage.atOnce]); null until it came.
  Duration? _since;
  bool? _cameAtOnce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _since = _frameTime);
  }

  static Duration get _frameTime =>
      SchedulerBinding.instance.currentSystemFrameTimeStamp;

  bool _soon() {
    final since = _since;
    return since == null || _frameTime - since <= ArtworkImage.atOnce;
  }

  /// Another copy of this cover and the width it is decoded at, where it is on
  /// screen or was: it stands in while this size is decoded, and nothing
  /// fades. Looked for once, by the first picture shown.
  ({Uint8List bytes, int? width})? _standIn;
  bool _looked = false;

  /// Once drawn large it keeps the large copy, whatever it shrinks to.
  bool _large = false;

  void _lookForStandIn(Uint8List bytes, int? own, Uint8List kept) {
    if (_looked) return;
    _looked = true;
    bool has(Uint8List bytes, int? width) {
      final provider = ResizeImage.resizeIfNeeded(
        width,
        null,
        MemoryImage(bytes),
      );
      var here = false;
      // Answered at once: the key of an image in memory needs no wait.
      provider.obtainKey(ImageConfiguration.empty).then((key) {
        final status = imageCache.statusForKey(key);
        here = status.keepAlive || status.live && !status.pending;
      });
      return here;
    }

    if (has(bytes, own)) return;
    // The largest there is.
    for (final width in [
      null,
      for (var w = artworkCacheSize - 64; w > 0; w -= 64) w,
    ]) {
      if (!has(kept, width)) continue;
      _standIn = (bytes: kept, width: width);
      return;
    }
  }

  /// True once the cold-decode fade has fully completed (or was never
  /// needed): drops the behind-the-image placeholder from the tree so
  /// steady-state artwork doesn't pay permanent overdraw.
  bool _fadeDone = false;

  void _markFadeDone() {
    if (_fadeDone) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_fadeDone) setState(() => _fadeDone = true);
    });
  }

  static double? _finiteOr(double? v) => v != null && v.isFinite ? v : null;

  BorderRadius _borderRadius(double radius) => widget.shape == BoxShape.circle
      ? BorderRadius.circular(1000)
      : BorderRadius.circular(radius);

  Widget _placeholder(
    BuildContext context, {
    required bool showIcon,
    required double radius,
  }) {
    // On its way it is a `LoadingBlock`'s tone, so a cover does not darken
    // a step between the list's loading and its own; with no cover to come,
    // a stronger one under a muted glyph.
    final t = FlumaelTokens.of(context);
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: showIcon ? t.softStrong : t.soft,
        borderRadius: _borderRadius(radius),
      ),
      child: showIcon
          ? Center(
              child: Icon(
                widget.placeholderIcon,
                size:
                    widget.iconSize ??
                    ((_finiteOr(widget.width) ??
                            _finiteOr(widget.height) ??
                            80) *
                        0.4),
                color: t.inkMuted,
              ),
            )
          : null,
    );
  }

  /// The large copy's bytes, where there is one and this is drawn large.
  Uint8List? _largeBytes(BuildContext context, double? extent) {
    final artwork = widget.artwork;
    if (!widget.sharp || artwork is! SingleArtworkRef) return null;
    _large |=
        extent != null &&
        extent.isFinite &&
        extent * MediaQuery.devicePixelRatioOf(context) >
            ArtworkImage.largeFrom;
    return _large ? ref.watch(largeArtworkBytesProvider(artwork)).value : null;
  }

  Widget _buildMemoryImage(
    BuildContext context,
    Uint8List kept,
    double radius,
    double? extent,
  ) {
    final large = _largeBytes(context, extent);
    final bytes = large ?? kept;
    final own = extent == null || large != null
        ? null
        : ArtworkImage.decodeWidthFor(
            extent,
            MediaQuery.devicePixelRatioOf(context),
          );
    if (!_fadeDone) _lookForStandIn(bytes, own, kept);
    final standIn = _standIn;
    final image = ClipRRect(
      borderRadius: _borderRadius(radius),
      child: Image.memory(
        bytes,
        cacheWidth: own,
        width: widget.width,
        height: widget.height,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        // Semantics for the whole widget are applied once in [build] —
        // both the loaded image and the placeholder that stands in for
        // it must read the same, and only one node may carry the label.
        excludeFromSemantics: true,
        errorBuilder: (ctx, _, _) =>
            _placeholder(ctx, showIcon: false, radius: radius),
        frameBuilder: (ctx, child, frame, wasSynchronouslyLoaded) {
          if (standIn != null) {
            if (frame != null) _markFadeDone();
            return child;
          }
          if (frame != null && !_hasEverPainted) _cameAtOnce ??= _soon();
          if (widget.disableFade ||
              wasSynchronouslyLoaded ||
              (_cameAtOnce ?? false)) {
            _markFadeDone();
            return child;
          }

          // Latch on the first non-null frame so subsequent re-
          // resolves (e.g. TickerMode toggling when a parent route
          // pops, which makes Flutter's `_ImageState` reset its own
          // `_wasSynchronouslyLoaded` flag) don't replay the fade.
          // Important: the [AnimatedOpacity] must stay mounted even
          // after the latch flips — replacing it with the bare child
          // mid-animation would unmount the in-flight tween and the
          // artwork would snap to opacity 1 immediately, defeating
          // the fade. Instead we keep the same widget in the tree
          // and just freeze its target opacity at 1.
          if (frame != null && !_hasEverPainted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_hasEverPainted) {
                setState(() => _hasEverPainted = true);
              }
            });
          }
          // One shown at once never faded, and its large copy does not.
          final painted = _hasEverPainted || _fadeDone;
          final double targetOpacity = (frame == null && !painted) ? 0.0 : 1.0;
          return AnimatedOpacity(
            opacity: targetOpacity,
            duration: FlumaelMotion.swap(ctx, FlumaelMotion.artFade),
            curve: FlumaelMotion.artCurve,
            onEnd: _markFadeDone,
            child: child,
          );
        },
      ),
    );

    // While the cold-decode fade can still run, keep the grey
    // placeholder BEHIND the image so loading → data reads as a
    // placeholder → artwork crossfade instead of the page background
    // bleeding through the not-yet-opaque image. Dropped once the fade
    // completes so steady-state artwork pays no overdraw.
    if (_fadeDone || widget.disableFade && standIn == null) return image;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: standIn == null
              ? _placeholder(context, showIcon: false, radius: radius)
              : ClipRRect(
                  borderRadius: _borderRadius(radius),
                  child: Image.memory(
                    standIn.bytes,
                    cacheWidth: standIn.width,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
        ),
        image,
      ],
    );
  }

  /// [extent] is the logical size the cover is drawn at, when known — the
  /// larger of width and height, since covers are drawn `BoxFit.cover`.
  Widget _buildBody(BuildContext context, double radius, double? extent) {
    // `unwrapPrevious()` keeps showing the last `data` during a
    // transient re-evaluation (TickerMode toggle on parent route pop)
    // instead of swapping the rendered widget type from
    // `ClipRRect > Image.memory` to a placeholder Container — which
    // would remount `_ImageState` and replay the fade.
    final asyncBytes = ref
        .watch(artworkBytesProvider(widget.artwork))
        .unwrapPrevious();
    return asyncBytes.when(
      data: (bytes) => bytes == null
          ? _placeholder(context, showIcon: true, radius: radius)
          : _buildMemoryImage(context, bytes, radius, extent),
      loading: () => _placeholder(context, showIcon: false, radius: radius),
      error: (_, _) => _placeholder(context, showIcon: true, radius: radius),
    );
  }

  /// Adds the single image semantics node, or none at all. [Semantics] is
  /// a proxy — it annotates, it does not lay out — so this cannot move a
  /// pixel either way.
  Widget _annotate(Widget child) {
    final label = widget.semanticLabel;
    if (label == null) return child;
    return Semantics(container: true, image: true, label: label, child: child);
  }

  @override
  Widget build(BuildContext context) {
    // Same resolution chain as [CommonImage]: explicit value wins,
    // else compute from a finite [width], else defer to LayoutBuilder.
    final finiteWidth = _finiteOr(widget.width);
    final finiteHeight = _finiteOr(widget.height);
    final explicit = widget.borderRadius;
    if (finiteWidth != null || finiteHeight != null) {
      final extent = [
        ?finiteWidth,
        ?finiteHeight,
      ].reduce((a, b) => a > b ? a : b);
      final radius =
          explicit ??
          (finiteWidth != null ? artworkBorderRadius(finiteWidth) : null);
      if (radius != null) return _annotate(_buildBody(context, radius, extent));
    }
    // An explicit radius with no finite size needs no LayoutBuilder, and must
    // not have one: LayoutBuilder cannot answer intrinsic-size queries, and
    // this widget may sit under an IntrinsicHeight. It just decodes at the
    // stored size.
    if (explicit != null) return _annotate(_buildBody(context, explicit, null));

    return _annotate(
      LayoutBuilder(
        builder: (ctx, c) {
          final extent = [
            if (c.maxWidth.isFinite) c.maxWidth,
            if (c.maxHeight.isFinite) c.maxHeight,
          ].fold<double?>(null, (a, b) => a == null || b > a ? b : a);
          return _buildBody(
            ctx,
            explicit ?? artworkBorderRadius(c.maxWidth),
            extent,
          );
        },
      ),
    );
  }
}
