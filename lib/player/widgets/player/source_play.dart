import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/widgets/player/queue_from.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Play of something a queue can be started from: a page, a mix, a tile.
/// Of what the player has it pauses and goes on; of anything else it starts.
class SourcePlay {
  /// Whether the queue came from it.
  final bool now;
  final bool playing;

  const SourcePlay._({required this.now, required this.playing});

  /// The queue is [source]'s when id, type and server agree. A guest's queue
  /// is the host's, and nobody's here.
  ///
  /// A queue that came from nowhere is of [orElse], where one is given.
  factory SourcePlay.watch(
    WidgetRef ref,
    QueueSource? source, {
    bool orElse = false,
  }) {
    final from = watchQueueSource(ref);
    final now = from == null
        ? orElse
        : from.id == source?.id && from.type == source?.type;
    return SourcePlay._(
      now: now,
      playing:
          now &&
          ref.watch(
            playerControllerProvider.select(
              (s) => s.value?.playWhenReady ?? false,
            ),
          ),
    );
  }

  IconData get icon => playing ? AppIcons.pause : AppIcons.play_arrow;

  String label(AppLocalizations l10n) => playing ? l10n.pause : l10n.play;

  /// The word it has in its other state, whose room it keeps.
  String otherLabel(AppLocalizations l10n) => playing ? l10n.play : l10n.pause;

  /// What a press does; [start] is for what is not in the player.
  VoidCallback? press(WidgetRef ref, VoidCallback? start) {
    if (!now) return start;
    final player = ref.read(playerControllerProvider.notifier);
    return playing ? player.pause : player.play;
  }
}
