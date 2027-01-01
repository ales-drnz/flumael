import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A quiet shape where something is on its way. It stands still: the content
/// takes its place in the same spot.
class LoadingBlock extends StatelessWidget {
  final double? width;
  final double? height;
  final double radius;
  final bool circle;

  const LoadingBlock({
    super.key,
    this.width,
    this.height,
    this.radius = FlumaelTokens.radiusThumb,
    this.circle = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: FillLevel.of(context) == FillSurface.dialog
          ? FlumaelTokens.of(context).softStrong
          : FlumaelTokens.of(context).soft,
      shape: circle ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: circle ? null : BorderRadius.circular(radius),
    ),
  );
}

/// A few rows on their way: a cover (or nothing) and two lines each.
class LoadingRows extends StatelessWidget {
  final int count;
  final bool lead;

  const LoadingRows({super.key, this.count = 4, this.lead = true});

  @override
  Widget build(BuildContext context) => _Announced(
    child: Column(
      children: [
        for (var i = 0; i < count; i++)
          SizedBox(
            height: 60,
            child: Row(
              children: [
                if (lead) ...[
                  const LoadingBlock(
                    width: 44,
                    height: 44,
                    radius: FlumaelShape.m,
                  ),
                  const SizedBox(width: FlumaelTokens.controlGap),
                ],
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LoadingBlock(width: 120.0 + (i * 37) % 70, height: 14),
                    const SizedBox(height: FlumaelTokens.inlineGap),
                    LoadingBlock(width: 70.0 + (i * 23) % 50, height: 12),
                  ],
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// The first rows of a list, as a sliver on the page's inset.
class SliverLoadingRows extends StatelessWidget {
  final bool lead;

  const SliverLoadingRows({super.key, this.lead = true});

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
    sliver: SliverToBoxAdapter(child: LoadingRows(count: 10, lead: lead)),
  );
}

/// The first covers of a grid.
class SliverLoadingGrid extends StatelessWidget {
  final bool circle;

  const SliverLoadingGrid({super.key, this.circle = false});

  @override
  Widget build(BuildContext context) => SliverCoverGrid(
    itemCount: 15,
    itemBuilder: (context, i) => LoadingCover(circle: circle),
  );
}

/// A cover and its two lines on their way.
class LoadingCover extends StatelessWidget {
  final bool circle;

  const LoadingCover({super.key, this.circle = false});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Column(
      crossAxisAlignment: circle
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: LoadingBlock(radius: FlumaelShape.cover, circle: circle),
        ),
        const SizedBox(height: FlumaelTokens.controlGap),
        const LoadingBlock(width: 96, height: 13),
        const SizedBox(height: FlumaelTokens.inlineGap),
        const LoadingBlock(width: 64, height: 12),
      ],
    ),
  );
}

class _Announced extends StatelessWidget {
  final Widget child;

  const _Announced({required this.child});

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).commonLoading,
    child: ExcludeSemantics(child: child),
  );
}
