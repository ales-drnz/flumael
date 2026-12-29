import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/friends_together.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/section_frame.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_entries.dart';
import 'package:flumael/views/friends/friend_home_cards.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What friends are listening to. Where there is room, the ones listening
/// now and the way in (or, with nobody listening, who was heard of last);
/// on a phone everyone, as people. Friends listening with this device are
/// left out: there is nothing to offer them.
class FriendsSection extends ConsumerWidget {
  const FriendsSection({super.key});

  static const int _most = 4;

  /// The least a card is wide in three columns.
  static const double _card = 220;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final together = ref.watch(friendsTogetherProvider);
    final entries = ref
        .watch(
          friendsControllerProvider.select(
            (s) => _Entries(friendEntries(s, together), s),
          ),
        )
        .all;
    if (!context.isWide) {
      final people = [
        for (final e in entries)
          ...switch (e) {
            FriendSolo(:final friend) => [friend],
            FriendRoomGroup(:final friends) => friends,
          },
      ].take(20).toList();
      return SectionFrame(
        title: l10n.navFriends,
        all: '/friends',
        rail: true,
        // A picture is narrower than its name's room: the first one stands
        // under the title.
        child: PageInset(
          inset: PageInset.of(context) - FriendBubble.side,
          child: Rail(
            itemCount: people.length,
            itemExtent: FriendBubble.width,
            height: FriendBubble.heightFor(context),
            gap: FlumaelTokens.controlGap,
            fit: false,
            itemBuilder: (context, i) => FriendBubble(friend: people[i]),
          ),
        ),
      );
    }
    final live = [
      for (final e in entries)
        if (e.live) e,
    ];
    final shown = live.isEmpty
        ? entries.take(2).toList()
        : live.take(_most).toList();
    return SectionFrame(
      title: live.isEmpty ? l10n.navFriends : l10n.homeFriendsListening,
      all: '/friends',
      child: LayoutBuilder(
        builder: (context, c) => EvenColumns(
          // Whole rows: two, or two over two, not three and one.
          count: shown.length != 3 || c.maxWidth < 3 * _card ? 2 : 3,
          gap: FlumaelTokens.inlineGap,
          alike: true,
          children: [for (final e in shown) FriendEntryTile(entry: e)],
        ),
      ),
    );
  }
}

/// The friends' cards, the same while nothing they show changed: a friend who
/// listens says so again every half minute.
@immutable
class _Entries {
  final List<FriendEntry> all;
  final List<Object?> _shown;

  _Entries(this.all, FriendsState s)
    : _shown = [
        for (final e in all)
          ...switch (e) {
            FriendSolo(:final friend, :final live) => [_who(friend, s), live],
            FriendRoomGroup(:final now) => [
              e.name,
              e.hostName,
              e.host?.id,
              e.count,
              now?.title,
              now?.artist,
              now?.coverKey,
              now?.playing,
              for (final f in e.friends) _who(f, s),
            ],
          },
      ];

  static Object _who(Friend f, FriendsState s) => (
    f.id,
    f.name,
    f.color,
    f.avatarKey,
    f.history.firstOrNull,
    s.online.containsKey(f.id) ? null : f.lastSeenMs,
  );

  @override
  bool operator ==(Object other) =>
      other is _Entries && listEquals(other._shown, _shown);

  @override
  int get hashCode => Object.hashAll(_shown);
}
