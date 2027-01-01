import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_actions.dart';
import 'package:flumael/views/friends/friend_entries.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Who is listening now, in the Friends list: a card in the colour of the
/// cover they play, and a button that joins them. Friends in one room are
/// one card. A tap opens the friend, or asks which one.
class FriendLiveCard extends ConsumerWidget {
  final List<Friend> friends;

  /// Null: they listen with this device, and there is nothing to join.
  final FriendEntry? entry;

  /// The friend whose page is beside the list.
  final String? chosen;
  final ValueChanged<String> onChosen;
  final ValueChanged<Friend> onJoin;

  const FriendLiveCard({
    super.key,
    required this.friends,
    required this.entry,
    required this.chosen,
    required this.onChosen,
    required this.onJoin,
  });

  static const double _cover = 72;
  static const double _pad = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final entry = this.entry;
    final now = entry is FriendRoomGroup
        ? entry.now
        : ref.watch(
            friendsControllerProvider.select(
              (s) => friends
                  .map((f) => s.online[f.id]?.nowPlaying)
                  .nonNulls
                  .firstOrNull,
            ),
          );
    final playing = now?.playing ?? true;
    // What they play, then where; the place alone while nothing is known.
    final (String title, String? under) = switch (entry) {
      null when now == null => (l10n.friendsWithYou, null),
      null => (now!.title, l10n.friendsWithYou),
      FriendSolo() => (now?.title ?? l10n.friendsNothingShared, now?.artist),
      FriendRoomGroup(host: null, :final name, :final hostName) => (
        now?.title ?? name,
        l10n.friendsInRoomOf(hostName ?? name),
      ),
      FriendRoomGroup(:final name, :final count) =>
        now == null
            ? (name, l10n.roomPeople(count))
            : (now.title, l10n.friendsRoomCount(name, count)),
    };
    final (Friend, String)? join = switch (entry) {
      FriendSolo(:final friend) => (
        friend,
        l10n.friendsListenWithName(friend.name),
      ),
      FriendRoomGroup(:final host?) => (host, l10n.friendsEnterRoom),
      _ => null,
    };
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.2;

    Widget card(VoidCallback onTap) => FriendCoverScope(
      coverKey: now?.coverKey,
      child: Builder(
        builder: (context) {
          final t = FlumaelTokens.of(context);
          Widget line(String text) => Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.body(color: t.inkMuted),
          );
          final selected = friends.any((f) => f.id == chosen);
          return Pressable(
            onTap: onTap,
            selected: chosen == null ? null : selected,
            pressedScale: 1,
            shape: const ControlShape.rounded(FlumaelShape.xl),
            pressedShape: const ControlShape.rounded(FlumaelShape.l),
            fill: t.ground,
            side: selected
                ? BorderSide(color: t.primary, width: 2)
                : BorderSide.none,
            overlayColor: t.ink,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                _pad,
                _pad,
                FlumaelTokens.rowInset,
                _pad,
              ),
              child: Row(
                children: [
                  CoverWithFriend(
                    coverKey: now?.coverKey,
                    friend: friends.first,
                    listening: playing,
                    size: _cover,
                  ),
                  const SizedBox(width: FlumaelTokens.itemGap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: line(
                                friends.map((f) => f.name).join(', '),
                              ),
                            ),
                            if (!playing) const LiveMark(playing: false),
                          ],
                        ),
                        Text(
                          title,
                          maxLines: large ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: FlumaelTokens.titleM(color: t.ink),
                        ),
                        if (under != null) line(under),
                      ],
                    ),
                  ),
                  if (join case (final friend, final label)) ...[
                    const SizedBox(width: FlumaelTokens.controlGap),
                    FlumaelIconButton(
                      icon: AppIcons.headphones,
                      tooltip: label,
                      filled: true,
                      onTap: () => onJoin(friend),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );

    if (friends.length == 1) {
      final friend = friends.single;
      return AppMenuRegion(
        contextMenuBuilder: (context) => friendMenuItems(context, ref, friend),
        child: card(() => onChosen(friend.id)),
      );
    }
    return MenuDrop(
      menuBuilder: (_) => [
        for (final f in friends)
          AppMenuItem(
            leading: FriendAvatar(friend: f, size: 24),
            label: f.name,
            selected: f.id == chosen,
            onPressed: () => onChosen(f.id),
          ),
      ],
      builder: (context, toggle) => card(toggle),
    );
  }
}
