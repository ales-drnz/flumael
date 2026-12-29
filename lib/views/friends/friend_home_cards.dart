import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_actions.dart';
import 'package:flumael/views/friends/friend_entries.dart';
import 'package:flumael/views/friends/friend_profile_page.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The cover of what a friend plays, the friend over its corner with a rim
/// of the card's own colour. It takes the cover's room alone.
class _CoverWithFriend extends StatelessWidget {
  final String? coverKey;
  final Friend friend;
  final bool listening;

  const _CoverWithFriend({
    required this.coverKey,
    required this.friend,
    required this.listening,
  });

  static const double cover = 60;
  static const double _avatar = 28;
  static const double _rim = 3;

  /// How far the friend goes past the cover, to the right and below alike:
  /// with its rim, well inside the card's own [FriendEntryTile._pad].
  static const double _out = 3;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: cover,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        FriendCover(coverKey: coverKey, size: cover),
        Positioned(
          right: -_out,
          bottom: -_out,
          child: FriendAvatar(
            friend: friend,
            size: _avatar,
            live: listening,
            rim: FlumaelTokens.of(context).ground,
            rimWidth: _rim,
          ),
        ),
      ],
    ),
  );
}

/// One of Home's friends, whichever kind [entry] is: a card in the colour of
/// the cover they are playing, with who they are in the cover's corner, and
/// under it the way to listen with them. Played last is a grey card without
/// the button. Opens their page.
///
/// It fills the box it is given: the page keeps the gap between two. Every
/// live card has the same lines, and so has every other: a row of them keeps
/// one height.
class FriendEntryTile extends ConsumerWidget {
  final FriendEntry entry;
  const FriendEntryTile({super.key, required this.entry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    switch (entry) {
      case FriendSolo(:final friend, :final live):
        final last = friend.history.firstOrNull;
        // Not the place in the track, which moves with every word of theirs.
        final (:title, :artist, :coverKey, :playing, :listening, :ago) = ref
            .watch(
              friendsControllerProvider.select((s) {
                final a = friendActivity(s, friend);
                return (
                  title: a.now?.title,
                  artist: a.now?.artist,
                  coverKey: a.now?.coverKey,
                  playing: a.now?.playing ?? true,
                  listening: a.listening,
                  ago: a.online
                      ? l10n.friendsOnline.toLowerCase()
                      : a.lastAtMs == null
                      ? null
                      : friendAgo(l10n, a.lastAtMs!).toLowerCase(),
                );
              }),
            );
        return _card(
          friend: friend,
          name: live || ago == null ? friend.name : '${friend.name}, $ago',
          live: live,
          listening: live && listening,
          paused: live && !playing,
          coverKey: live ? coverKey : last?.coverKey,
          title: live ? title : last?.title,
          artist: live ? artist : last?.artist,
          foot: live
              ? FlumaelButton(
                  icon: AppIcons.headphones,
                  label: l10n.roomListenTogether,
                  expand: true,
                  onTap: () => listenWithFriend(context, ref, friend),
                )
              : null,
        );
      // Friends in one room are one: the way in is through the host when it
      // is a friend and reachable. When the room is somebody else's there is
      // no button (a guest never hands out the code) and its place says
      // whose it is.
      case final FriendRoomGroup room:
        final host = room.host;
        final now = room.now;
        return _card(
          friend: host ?? room.friends.first,
          name: l10n.friendsRoomCount(room.name, room.count),
          live: true,
          listening: now?.playing ?? true,
          paused: !(now?.playing ?? true),
          coverKey: now?.coverKey,
          title: now?.title ?? room.friends.map((f) => f.name).join(', '),
          artist: now?.artist,
          foot: host != null
              ? FlumaelButton(
                  icon: AppIcons.headphones,
                  label: l10n.friendsEnterRoom,
                  expand: true,
                  onTap: () => listenWithFriend(context, ref, host),
                )
              : _Words(l10n.friendsInRoomOf(room.hostName ?? room.name)),
        );
    }
  }

  Widget _card({
    required Friend friend,
    required String name,
    required bool live,
    required bool listening,
    required bool paused,
    required String? coverKey,
    required String? title,
    required String? artist,
    required Widget? foot,
  }) => FriendCoverScope(
    // What they played last is a memory: only now has a colour.
    coverKey: live ? coverKey : null,
    child: Builder(
      builder: (context) {
        final t = FlumaelTokens.of(context);
        final l10n = AppLocalizations.of(context);
        Widget line(String text) => Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: FlumaelTokens.body(color: t.inkMuted),
        );
        return Pressable(
          onTap: () =>
              openPage(context, FriendProfilePage(friendId: friend.id)),
          pressedScale: 1,
          shape: const ControlShape.rounded(_corner),
          pressedShape: const ControlShape.rounded(FlumaelShape.l),
          fill: t.ground,
          overlayColor: t.ink,
          child: Padding(
            padding: const EdgeInsets.all(_pad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _CoverWithFriend(
                      coverKey: coverKey,
                      friend: friend,
                      listening: listening,
                    ),
                    const SizedBox(width: _beside),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: line(name)),
                              // At the end: the song under it stays put.
                              if (paused) const LiveMark(playing: false),
                            ],
                          ),
                          Text(
                            title ?? l10n.friendsNothingShared,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FlumaelTokens.titleS(
                              color: title == null ? t.inkMuted : t.ink,
                            ),
                          ),
                          // Kept while there is nothing to say: one height.
                          line(artist ?? ' '),
                        ],
                      ),
                    ),
                  ],
                ),
                if (foot != null) ...[const SizedBox(height: _pad), foot],
              ],
            ),
          ),
        );
      },
    ),
  );

  static const double _pad = 12;

  /// Concentric with the cover's.
  static const double _corner = FlumaelShape.m + _pad;

  /// Between the cover and the words, clear of the friend at its corner.
  static const double _beside = 16;
}

/// Words in the place of a card's button, and of its height.
class _Words extends StatelessWidget {
  final String text;
  const _Words(this.text);

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: ControlSize.m.height),
    child: Center(
      heightFactor: 1,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: FlumaelTokens.titleS(color: FlumaelTokens.of(context).ink),
      ),
    ),
  );
}

/// A friend on a phone's Home: who, a petal while listening, and in a word
/// or two what they are up to. Opens their page.
class FriendBubble extends ConsumerWidget {
  final Friend friend;
  const FriendBubble({super.key, required this.friend});

  static const double width = 76;
  static const double _avatar = 64;

  /// The room beside the picture, each way.
  static const double side = (width - _avatar) / 2;

  static double heightFor(BuildContext context) =>
      _avatar +
      FlumaelTokens.controlGap +
      MediaQuery.textScalerOf(context).scale(20) +
      MediaQuery.textScalerOf(context).scale(16) +
      2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final (state, listening) = ref.watch(
      friendsControllerProvider.select((s) {
        final a = friendActivity(s, friend);
        final state = a.room != null || a.inRoom != null
            ? l10n.friendsInRoomShort
            : a.now?.title ??
                  (a.online
                      ? l10n.friendsOnline
                      : a.lastAtMs == null
                      ? ''
                      : friendAgo(l10n, a.lastAtMs!).toLowerCase());
        return (state, a.listening);
      }),
    );
    return Pressable(
      onTap: () => openPage(context, FriendProfilePage(friendId: friend.id)),
      child: Column(
        children: [
          FriendAvatar(friend: friend, size: _avatar, live: listening),
          const SizedBox(height: FlumaelTokens.controlGap),
          Text(
            friend.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlumaelTokens.titleS(color: t.ink),
          ),
          Text(
            state,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: FlumaelTokens.caption(color: t.inkMuted),
          ),
        ],
      ),
    );
  }
}
