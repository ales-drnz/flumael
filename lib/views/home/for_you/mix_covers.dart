import 'dart:math' as math;

import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:material_ui/material_ui.dart';

/// The mix's covers as individual album refs, front first.
///
/// **Not a composite.** Each id is an album id, so `ArtworkRef(serverId,
/// itemId: albumId)` hits the same cache entry the album grids already
/// populated — the covers cost no fetch and no blend.
List<ArtworkRef> mixCoverRefs(ForYouMixResult mix, String? serverId) {
  if (serverId == null) return const [];
  return [
    for (final albumId in mix.coverAlbumIds.take(3))
      ArtworkRef(serverId: serverId, itemId: albumId),
  ];
}

/// Three covers of what is in a mix: the first one large and square, the other two
/// slices of theirs beside it, two parts and one of what it leaves.
class MixCovers extends StatelessWidget {
  final List<ArtworkRef> covers;
  final double width;
  final double height;

  const MixCovers({
    super.key,
    required this.covers,
    required this.width,
    required this.height,
  });

  static const double _gap = 4;

  @override
  Widget build(BuildContext context) {
    // In a square, a page's own, the large one gives them some of its width.
    final third = width > height
        ? (width - height - 2 * _gap) / 3
        : width * 28 / 260;
    final side = math.max(height, width - 3 * third - 2 * _gap);
    Widget slice(int i) => ClipRRect(
      borderRadius: BorderRadius.circular(FlumaelShape.cover),
      child: OverflowBox(
        minWidth: side,
        maxWidth: side,
        minHeight: side,
        maxHeight: side,
        child: i < covers.length
            ? CommonImage(
                artwork: covers[i],
                placeholderIcon: AppIcons.album,
                width: side,
                height: side,
                borderRadius: 0,
                iconSize: i == 0 ? null : 0,
              )
            : LoadingBlock(width: side, height: side, radius: 0),
      ),
    );
    return SizedBox(
      width: width,
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [
          // Where the cover goes that the mix was opened from.
          Expanded(child: CoverLanding(child: slice(0))),
          SizedBox(width: 2 * third, child: slice(1)),
          SizedBox(width: third, child: slice(2)),
        ],
      ),
    );
  }
}
