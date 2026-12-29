import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Under the names in a room, the host's own too: who is in it, its name and
/// how many they are. A press opens its page. Outside a room there is nothing.
class RoomLine extends ConsumerWidget {
  /// In the pill, in the artist's place: the name alone, and no press.
  final bool _pill;

  const RoomLine({super.key}) : _pill = false;
  const RoomLine.pill({super.key}) : _pill = true;

  /// Above and below the words, for the finger.
  static const double _pad = 4;

  static double heightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(20) + 2 * _pad;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room =
        ref.watch(
          roomGuestProvider.select(
            (s) => s?.room == null ? null : (s!.room!.name, s.room!.members),
          ),
        ) ??
        ref.watch(
          roomHostProvider.select(
            (s) => s == null ? null : (s.name, s.members),
          ),
        );
    if (room == null) return const SizedBox.shrink();
    final (name, members) = room;
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (members.isNotEmpty) ...[
          ExcludeSemantics(
            child: RoomAvatarStack(
              members: [
                ...members.where((m) => m.isHost),
                ...members.where((m) => !m.isHost),
              ],
              size: 18,
              max: _pill ? 3 : 2,
            ),
          ),
          const SizedBox(width: FlumaelTokens.glyphGap),
        ],
        Flexible(
          child: Text(
            _pill || members.isEmpty
                ? name
                : '$name, ${l10n.roomPeople(members.length)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.meta(
              color: t.inkMuted,
              height: _pill ? 1.25 : 20 / 14,
            ),
          ),
        ),
      ],
    );
    if (_pill) return line;
    return SizedBox(
      height: heightOf(context),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          hint: l10n.roomOpen,
          child: Pressable(
            onTap: () => requestPlayerView(PlayerView.room),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: _pad),
              child: line,
            ),
          ),
        ),
      ),
    );
  }
}
