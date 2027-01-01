import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/shared/widgets/library/music_visualizer.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether [entity] is the album the playing track is of, on the server that
/// track came from.
bool watchPlayingAlbum(WidgetRef ref, MediaEntity entity) {
  if (entity.type != MediaItemType.album) return false;
  final serverId = ref.watch(currentServerIdProvider);
  return ref.watch(
    currentTrackProvider.select((s) {
      final playing = s.value;
      return playing != null &&
          playing.track.albumId == entity.id &&
          playing.sourceServerId(serverId) == serverId;
    }),
  );
}

/// What comes and goes on the bottom corner of a cover, growing a little. While
/// it is not there nothing of it is built.
class CoverCorner extends StatelessWidget {
  final bool shown;
  final double inset;
  final Widget child;

  const CoverCorner({
    super.key,
    required this.shown,
    this.inset = PlayingAlbumMark.inset,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => SpringTo.number(
    value: shown ? 1 : 0,
    builder: (context, v, child) => v < 0.01
        ? const SizedBox.shrink()
        : Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: Padding(
              padding: EdgeInsets.all(inset),
              child: Opacity(
                opacity: v.clamp(0, 1),
                child: Transform.scale(scale: 0.8 + 0.2 * v, child: child),
              ),
            ),
          ),
    child: child,
  );
}

/// On the corner of the playing album's cover: the bars of a playing row, on
/// a disc in that cover's colour.
class PlayingAlbumMark extends ConsumerStatefulWidget {
  final bool shown;

  const PlayingAlbumMark({super.key, required this.shown});

  static const double size = 36;
  static const double inset = 8;

  @override
  ConsumerState<PlayingAlbumMark> createState() => _PlayingAlbumMarkState();
}

class _PlayingAlbumMarkState extends ConsumerState<PlayingAlbumMark> {
  /// Its cover's colour, kept while it goes: the player has the next one's.
  Color? _color;

  @override
  Widget build(BuildContext context) {
    if (widget.shown) _color = ref.watch(playerFieldColorProvider);
    final page = FlumaelTokens.of(context);
    final color = _color;
    final t = color == null
        ? page
        : FlumaelTokens.cover(color, page.brightness).onContainer;
    return CoverCorner(
      shown: widget.shown,
      child: Container(
        width: PlayingAlbumMark.size,
        height: PlayingAlbumMark.size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: t.ground, shape: BoxShape.circle),
        child: MusicVisualizer(color: t.ink),
      ),
    );
  }
}
