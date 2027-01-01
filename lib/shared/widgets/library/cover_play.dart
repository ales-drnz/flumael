import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/player/widgets/player/source_play.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_handler.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/library/playing_album.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Play on the corner of a cover the pointer is on ([shown]), in that cover's
/// colour; of what is playing it pauses. A mouse's alone: the keyboard and a
/// screen reader have it in the cover's menu.
class CoverPlay extends StatelessWidget {
  final MediaEntity entity;
  final bool shown;

  const CoverPlay({super.key, required this.entity, required this.shown});

  static const double size = 40;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    child: ExcludeSemantics(
      child: IgnorePointer(
        ignoring: !shown,
        child: LayoutBuilder(
          builder: (context, c) => CoverCorner(
            shown: shown,
            // On an artist's round picture it stands on the edge.
            inset: entity.type == MediaItemType.artist
                ? math.max(0, (c.maxWidth * (1 - math.sqrt1_2) - size) / 2)
                : PlayingAlbumMark.inset,
            child: _Play(entity),
          ),
        ),
      ),
    ),
  );
}

class _Play extends ConsumerWidget {
  final MediaEntity entity;

  const _Play(this.entity);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final play = SourcePlay.watch(
      ref,
      QueueSource.of(entity),
      orElse: watchPlayingAlbum(ref, entity),
    );
    final page = FlumaelTokens.of(context);
    final color = ref.watch(
      fieldColorOfProvider(
        entity.toArtworkRef(ref.watch(currentServerIdProvider)),
      ),
    );
    final t = color == null
        ? page
        : FlumaelTokens.cover(color, page.brightness).onContainer;
    return Tooltip(
      message: play.label(AppLocalizations.of(context)),
      child: Pressable(
        onTap: play.press(
          ref,
          () => unawaited(
            EntityMenuHandler.handleAction(
              context: context,
              ref: ref,
              entity: entity,
              action: 'play',
              isFavorite: entity.isFavorite ?? false,
            ),
          ),
        ),
        fill: t.ground,
        overlayColor: t.ink,
        shape: const ControlShape.pill(),
        child: SizedBox.square(
          dimension: CoverPlay.size,
          child: Icon(play.icon, size: 24, color: t.ink),
        ),
      ),
    );
  }
}
