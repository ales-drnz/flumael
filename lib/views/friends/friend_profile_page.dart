import 'dart:math' as math;

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/friends_together.dart';
import 'package:flumael/player/widgets/player/track_fade.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_actions.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// [FriendView] as a page of its own.
class FriendProfilePage extends StatelessWidget {
  final String friendId;
  const FriendProfilePage({super.key, required this.friendId});

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: FriendView(friendId: friendId));
}

/// One friend: who they are, what they are playing with the one way to
/// listen with them, their artists of the week and what they played lately.
/// Everything here is what they chose to share — a copy when they are
/// offline.
class FriendView extends ConsumerWidget {
  final String friendId;
  const FriendView({super.key, required this.friendId});

  static const double _gap = FlumaelTokens.sectionGapDense;
  static const double _artist = 96;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(friendsControllerProvider);
    final friend = s.data.friend(friendId);
    if (friend == null) {
      return s.loaded
          ? PageScroll(
              slivers: [
                SliverPageMessage(
                  child: PageMessage(
                    icon: AppIcons.person_off,
                    title: l10n.friendsNotAFriend,
                  ),
                ),
              ],
            )
          : const PageScroll(slivers: []);
    }

    final a = friendActivity(s, friend);
    // A track of theirs is on the page: "nothing shared" would deny it.
    final track = a.now ?? (a.online ? null : friend.lastNowPlaying);
    final week = _weekArtists(friend.history);
    final recent = friend.history.take(30).toList();
    final name = MediaQuery.textScalerOf(context).scale(20);

    return PageScroll(
      slivers: [
        PageSliver(
          child: Row(
            children: [
              FriendAvatar(
                friend: friend,
                size: context.isWide ? 96 : 72,
                live: a.listening,
              ),
              const SizedBox(width: FlumaelTokens.itemGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: TitleText(
                        friend.name,
                        role: TitleRole.page,
                        maxLines: 2,
                        wholeWords: true,
                      ),
                    ),
                    Text(
                      [
                        if (a.online)
                          l10n.friendsOnline
                        else if (friend.lastSeenMs > 0)
                          l10n.friendsSeen(
                            friendAgo(l10n, friend.lastSeenMs).toLowerCase(),
                          ),
                        if (friend.device.isNotEmpty) friend.device,
                        if (friend.hideMyActivity) l10n.friendsHiddenFrom,
                        if (friend.canJoinWithoutAsking) l10n.friendsMayJoin,
                      ].join(', '),
                      style: FlumaelTokens.body(color: t.inkMuted),
                    ),
                  ],
                ),
              ),
              MenuButton(
                icon: AppIcons.more_horiz,
                tooltip: l10n.menuMoreOptionsFor(friend.name),
                menuBuilder: (context) => friendMenuItems(context, ref, friend),
              ),
            ],
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: _gap)),
        PageSliver(child: _NowCard(friend: friend)),
        if (week.isNotEmpty) ...[
          _title(l10n.friendsWeekArtists),
          SliverToBoxAdapter(
            child: Rail(
              itemCount: week.length,
              itemExtent: _artist,
              height: _artist + 8 + name + 2,
              gap: 20,
              fit: false,
              itemBuilder: (context, i) {
                final (artist, cover) = week[i];
                return Pressable(
                  // Looked up in the library being browsed.
                  onTap: () => ref
                      .read(globalSearchProvider.notifier)
                      .open(seed: artist),
                  pressedScale: FlumaelTokens.pressLarge,
                  child: Column(
                    children: [
                      FriendCover(coverKey: cover, size: _artist, circle: true),
                      const SizedBox(height: 8),
                      Text(
                        artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FlumaelTokens.titleS(color: t.ink),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
        if (recent.isNotEmpty || track == null)
          _title(l10n.friendsRecentListens),
        if (recent.isEmpty && track == null)
          PageSliver(
            child: Text(
              l10n.friendsNothingShared,
              style: FlumaelTokens.body(color: t.inkMuted),
            ),
          )
        else
          SliverSegments(
            itemCount: recent.length,
            itemBuilder: (context, i, place) =>
                _PlayRow(play: recent[i], place: place),
          ),
      ],
    );
  }

  static Widget _title(String text) => PageSliver(
    child: Padding(
      padding: const EdgeInsets.only(top: _gap, bottom: FlumaelTokens.titleGap),
      child: SectionHeader(text),
    ),
  );
}

/// The artists of the last seven days, most played first (at most eight),
/// each with the cover of their last listen.
List<(String artist, String? coverKey)> _weekArtists(List<FriendPlay> history) {
  final cutoff =
      DateTime.now().millisecondsSinceEpoch - 7 * Duration.millisecondsPerDay;
  final counts = <String, int>{};
  final covers = <String, String>{};
  for (final p in history) {
    final artist = p.artist;
    if (p.atMs < cutoff || artist == null) continue;
    counts[artist] = (counts[artist] ?? 0) + 1;
    if (p.coverKey != null) covers.putIfAbsent(artist, () => p.coverKey!);
  }
  final list = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in list.take(8)) (e.key, covers[e.key])];
}

/// What they are playing, in its cover's colour as the player is — or the
/// room they opened, or what they played last — and the way to listen. The
/// next track fades in place of the one before: its names have their two
/// lines and one whatever they are, so nothing under them moves.
class _NowCard extends ConsumerWidget {
  final Friend friend;
  const _NowCard({required this.friend});

  /// The height of the line under the title ([FlumaelTokens.body]).
  static const double _line = 20;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final a = friendActivity(ref.watch(friendsControllerProvider), friend);
    final live = a.now != null || a.room != null || a.inRoom != null;
    final now = a.now ?? (a.online ? null : friend.lastNowPlaying);

    if (now == null && !live) {
      final t = FlumaelTokens.of(context);
      return Row(
        children: [
          Expanded(
            child: Text(
              a.online
                  ? l10n.friendsOnlineIdle
                  : l10n.friendsOffline(friend.name),
              style: FlumaelTokens.body(color: t.inkMuted),
            ),
          ),
          if (a.online) ...[
            const SizedBox(width: FlumaelTokens.controlGap),
            _ListenAction(friend: friend),
          ],
        ],
      );
    }
    final title = now?.title ?? a.room?.name ?? a.inRoom!.name;
    final under =
        now?.artist ??
        (a.room == null ? '' : l10n.friendsRoomOpen(a.room!.count));
    const role = TitleRole.section;
    final names =
        role.scalerOf(context).scale(role.sizeFor(context)) * role.height * 2 +
        MediaQuery.textScalerOf(context).scale(_line) +
        2;
    // As tall as the words beside it, so nothing is left under it.
    final cover = math.min(_line + 2 + names, 128.0);
    return FriendCoverScope(
      coverKey: now?.coverKey,
      child: FriendPicture(
        pictureKey: now?.coverKey,
        builder: (context, bytes) {
          final t = FlumaelTokens.of(context);
          return Container(
            padding: const EdgeInsets.all(FlumaelTokens.boxPad),
            decoration: BoxDecoration(
              color: t.ground,
              borderRadius: BorderRadius.circular(FlumaelShape.pane),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox.square(
                      dimension: cover,
                      child: TrackFade(
                        track: (now?.coverKey, bytes != null),
                        child: FriendCover(
                          coverKey: now?.coverKey,
                          size: cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: FlumaelTokens.itemGap),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              // Offline the stored `playing` is stale: the mark
                              // is at rest.
                              LiveMark(
                                playing: live && (now?.playing ?? true),
                                idle: !live,
                              ),
                              const SizedBox(width: LiveMark.gap),
                              Expanded(
                                child: Text(
                                  live
                                      ? l10n.friendsNowGroup
                                      : l10n.friendsLastPlaying,
                                  style: FlumaelTokens.meta(color: t.ink),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          SizedBox(
                            height: names,
                            width: double.infinity,
                            child: TrackFade(
                              track: (title, under),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TitleText(title, role: role, maxLines: 2),
                                  Text(
                                    under,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: FlumaelTokens.body(
                                      color: t.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (live) ...[
                  const SizedBox(height: FlumaelTokens.boxPad),
                  _ListenAction(friend: friend, expand: true),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The page's one action: listen with them, enter the room they are in
/// (through its host), or — when they are in this device's room — say so
/// and offer nothing: a tap would make someone leave the room.
class _ListenAction extends ConsumerWidget {
  final Friend friend;

  /// As wide as the card.
  final bool expand;
  const _ListenAction({required this.friend, this.expand = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(friendsControllerProvider);
    final a = friendActivity(s, friend);
    final together = ref.watch(
      friendsTogetherProvider.select((t) => t.contains(friend.id)),
    );
    Widget button(String label, Friend through) => FlumaelButton(
      icon: AppIcons.headphones,
      label: label,
      expand: expand,
      onTap: () => listenWithFriend(context, ref, through),
    );
    // Of the button's height, so the card does not change size.
    Widget quiet(String text) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: FlumaelTokens.controlM),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          text,
          style: FlumaelTokens.titleS(color: FlumaelTokens.of(context).ink),
        ),
      ),
    );

    if (together) return quiet(l10n.friendsWithYou);
    // A guest in someone's room: the way in is the host — through them
    // when they are a friend here, else none (no code travels).
    if (a.inRoom case final room?) {
      final host = s.data.friend(room.hostId);
      return host != null && s.online[host.id]?.room != null
          ? button(l10n.friendsEnterRoom, host)
          : quiet(l10n.friendsInRoomOf(room.hostName ?? room.name));
    }
    return button(
      a.room != null
          ? l10n.friendsEnterRoom
          : l10n.friendsListenWithName(friend.name),
      friend,
    );
  }
}

/// A listen of theirs, and how long ago.
class _PlayRow extends StatelessWidget {
  final FriendPlay play;
  final RowPlace place;
  const _PlayRow({required this.play, required this.place});

  static const double _cover = 40;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return MergeSemantics(
      child: HoverRow(
        place: place,
        picture: _cover,
        child: Row(
          children: [
            FriendCover(coverKey: play.coverKey, size: _cover),
            const SizedBox(width: FlumaelTokens.controlGap),
            Expanded(child: RowWords(play.title, subtitle: play.artist)),
            const SizedBox(width: FlumaelTokens.controlGap),
            Text(
              friendAgo(AppLocalizations.of(context), play.atMs),
              style: FlumaelTokens.meta(color: t.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}
