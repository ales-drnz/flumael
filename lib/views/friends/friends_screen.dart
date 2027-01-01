import 'dart:async';

import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/friends_together.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/people/fingerprint.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/add_friend_sheet.dart';
import 'package:flumael/views/friends/block_person.dart';
import 'package:flumael/views/friends/friend_actions.dart';
import 'package:flumael/views/friends/friend_entries.dart';
import 'package:flumael/views/friends/friend_live_card.dart';
import 'package:flumael/views/friends/friend_profile_page.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The Friends section: the requests, who is listening, everyone else.
/// Where there is room the list stands beside the page of the one chosen;
/// elsewhere a tap opens it.
///
/// A link into the section ([tab], [friendId]) does the same: beside the
/// list, or over it.
class FriendsScreen extends ConsumerStatefulWidget {
  /// `requests`, or any other: the list itself, whatever is open over it.
  final String? tab;

  /// The friend whose page a link asks for.
  final String? friendId;

  const FriendsScreen({super.key, this.tab, this.friendId});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  static const double _listWidth = 320;

  /// From here the friend beside the list has a page's room: under it a name
  /// would break inside a word.
  static const double _besideFrom = 760;

  bool get _beside => MediaQuery.sizeOf(context).width >= _besideFrom;

  /// The friend beside the list. Until one is chosen it is the first of the
  /// list when it was first shown, and stays: the list is sorted by who is
  /// listening, and the page must not change under the reader.
  String? _chosen;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(FriendsScreen old) {
    super.didUpdateWidget(old);
    if (widget.tab != old.tab || widget.friendId != old.friendId) _follow();
  }

  /// Goes where the link says, then back to the section's plain location,
  /// so the same link asks again.
  void _follow() {
    final friend = widget.friendId;
    if (friend == null && widget.tab == null) return;
    if (friend != null) _chosen = friend;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      GoRouter.maybeOf(context)?.go('/friends');
      if (_beside || friend == null) return;
      openPage(context, FriendProfilePage(friendId: friend));
    });
  }

  /// The covers whose colour was asked for ahead of the page that shows them.
  final Set<String> _warmed = {};

  void _warm(FriendsState s, Iterable<Friend> friends) {
    final c = ref.read(friendsControllerProvider.notifier);
    for (final f in friends.take(24)) {
      final key = (friendActivity(s, f).now ?? f.lastNowPlaying)?.coverKey;
      if (key != null && _warmed.add(key)) {
        unawaited(FriendCoverColors.warm(c, key));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(friendsControllerProvider);
    final listed = _Listed.of(s, ref.watch(friendsTogetherProvider));
    _warm(s, listed.all);
    final inset = FlumaelTokens.gutter(context);
    if (s.loaded && listed.all.isEmpty) {
      _chosen = null;
      return Scaffold(
        body: PageInset(inset: inset, child: const _Nobody()),
      );
    }
    final title = PageOpener.hasSidebar(context)
        ? PageTitle(
            l10n.navFriends,
            role: TitleRole.section,
            actions: [
              FlumaelIconButton(
                icon: AppIcons.add,
                tooltip: l10n.friendsAdd,
                onTap: () => showAddFriendSheet(context),
              ),
            ],
          )
        : null;

    if (!_beside) {
      return Scaffold(
        body: PageInset(
          inset: inset,
          child: _List(
            title: title,
            listed: listed,
            chosen: null,
            onChosen: (f) => openPage(context, FriendProfilePage(friendId: f)),
          ),
        ),
      );
    }

    if (s.loaded && s.data.friend(_chosen ?? '') == null) {
      _chosen = listed.all.firstOrNull?.id;
    }
    final chosen = _chosen;
    return Scaffold(
      // One bar over the two, which scroll each on its own.
      body: PageBar.over(
        context,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The room between the two is one gutter, the page's own.
            SizedBox(
              width: _listWidth,
              child: OverflowBox(
                alignment: AlignmentDirectional.centerStart,
                maxWidth: _listWidth + inset,
                child: PageInset(
                  inset: inset,
                  child: _List(
                    title: title,
                    listed: listed,
                    chosen: chosen,
                    onChosen: (f) => setState(() => _chosen = f),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageInset(
                inset: inset,
                child: SectionChange(
                  of: chosen ?? '',
                  child: chosen == null
                      ? const SizedBox.expand()
                      : FriendView(friendId: chosen),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the bar offers over the friends: adding one. While there is nobody
/// the page itself is for that.
class FriendsBarActions extends ConsumerWidget {
  const FriendsBarActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(
      friendsControllerProvider.select((s) => s.data.friends.isEmpty),
    )) {
      return const SizedBox.shrink();
    }
    return DockAlone(
      name: AppLocalizations.of(context).friendsAdd,
      onTap: () => showAddFriendSheet(context),
      glyph: (ink) => Icon(AppIcons.add, size: 24, color: ink),
    );
  }
}

/// Nobody yet: with Friends off that is said, and turned on; with it on, the
/// page is the way to add the first one.
class _Nobody extends ConsumerWidget {
  const _Nobody();

  static const double _width = 460;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (on, asked) = ref.watch(
      friendsControllerProvider.select(
        (s) => (
          s.settings.enabled,
          s.data.incoming.isNotEmpty || s.data.outgoing.isNotEmpty,
        ),
      ),
    );
    Widget column(Widget child) => PageSliver(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _width),
          child: child,
        ),
      ),
    );
    return PageScroll(
      slivers: [
        if (!on && !asked)
          SliverPageMessage(
            child: PageMessage(
              icon: AppIcons.group,
              title: l10n.friendsOffTitle,
              message: l10n.friendsOffBody,
              actionLabel: l10n.friendsTurnOn,
              onAction: () => unawaited(turnFriendsOn(context, ref)),
            ),
          )
        else ...[
          if (PageOpener.hasSidebar(context))
            column(PageTitle(l10n.navFriends)),
          if (!on) column(const _OffLine()),
          column(const _Requests()),
          if (on)
            column(
              FriendWays(
                onAsked: (who) => unawaited(showFriendAsked(context, who)),
              ),
            ),
        ],
      ],
    );
  }
}

/// The friends in the order they are listed.
class _Listed {
  /// Listening with this device.
  final List<Friend> withMe;

  /// Listening now: the rooms, then who is on their own.
  final List<FriendEntry> live;
  final List<Friend> others;

  const _Listed(this.withMe, this.live, this.others);

  Iterable<Friend> get all =>
      withMe.followedBy(live.expand((e) => e.friends)).followedBy(others);

  factory _Listed.of(FriendsState s, Set<String> together) {
    final entries = friendEntries(s, together);
    return _Listed(
      friendsWithMe(s, together),
      [
        for (final e in entries)
          if (e.live) e,
      ],
      [
        for (final e in entries)
          if (!e.live) ...e.friends,
      ],
    );
  }
}

class _List extends ConsumerWidget {
  final Widget? title;
  final _Listed listed;
  final String? chosen;
  final ValueChanged<String> onChosen;

  /// With more who listen than this, the others are rows: a page of many
  /// colours says nothing with any of them.
  static const int _mostCards = 5;

  const _List({
    required this.title,
    required this.listed,
    required this.chosen,
    required this.onChosen,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final off = ref.watch(
      friendsControllerProvider.select((s) => s.loaded && !s.settings.enabled),
    );
    Widget rows(List<Friend> friends) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FlumaelTokens.segmentGap,
      children: [
        for (final (i, f) in friends.indexed)
          _FriendRow(
            key: ValueKey(f.id),
            friend: f,
            place: RowPlace.of(i, friends.length),
            selected: f.id == chosen,
            onTap: () => onChosen(f.id),
          ),
      ],
    );
    FriendLiveCard card(List<Friend> friends, FriendEntry? entry) =>
        FriendLiveCard(
          key: ValueKey(friends.first.id),
          friends: friends,
          entry: entry,
          chosen: chosen,
          onChosen: onChosen,
          // From here: the card may be gone before they answer.
          onJoin: (f) => unawaited(listenWithFriend(context, ref, f)),
        );
    final withMe = listed.withMe;
    final live = listed.live;
    final most = withMe.isEmpty ? _mostCards : _mostCards - 1;
    final rest = [for (final e in live.skip(most)) ...e.friends];
    return PageScroll(
      slivers: [
        if (title != null) PageSliver(child: title!),
        // Everyone reads as away while this device reaches nobody.
        if (off && listed.all.isNotEmpty) const PageSliver(child: _OffLine()),
        const PageSliver(child: _Requests()),
        if (withMe.isNotEmpty || live.isNotEmpty) ...[
          PageSliver(child: _Label(l10n.friendsListeningGroup)),
          PageSliver(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: FlumaelTokens.inlineGap,
              children: [
                if (withMe.isNotEmpty) card(withMe, null),
                for (final e in live.take(most)) card(e.friends, e),
                if (rest.isNotEmpty) rows(rest),
              ],
            ),
          ),
        ],
        if (listed.others.isNotEmpty) ...[
          PageSliver(child: _Label(l10n.friendsOthersGroup)),
          PageSliver(child: rows(listed.others)),
        ],
      ],
    );
  }
}

/// Who asks to be friends, and who was asked.
class _Requests extends ConsumerWidget {
  const _Requests();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(friendsControllerProvider.select((s) => s.data));
    return HeightFollow(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final r in data.incoming)
            _IncomingCard(key: ValueKey(r.id), request: r),
          if (data.outgoing.isNotEmpty)
            RowGroup(
              children: [
                for (final r in data.outgoing)
                  HoverRow(
                    key: ValueKey(r.id),
                    minHeight: _FriendRow.height,
                    picture: 40,
                    circle: true,
                    child: _OutgoingRow(request: r),
                  ),
              ],
            ),
          // Before the ways to add another.
          if (data.friends.isEmpty &&
              (data.incoming.isNotEmpty || data.outgoing.isNotEmpty))
            const SizedBox(height: FlumaelTokens.sectionGapDense),
        ],
      ),
    );
  }
}

/// The friends feature is off: says so, and turns it on.
class _OffLine extends ConsumerWidget {
  const _OffLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.friendsOffLine,
            style: FlumaelTokens.body(
              color: FlumaelTokens.of(context).inkMuted,
            ),
          ),
        ),
        const SizedBox(width: FlumaelTokens.controlGap),
        FlumaelButton(
          label: l10n.friendsTurnOn,
          size: ControlSize.s,
          style: FlumaelButtonStyle.soft,
          onTap: () => unawaited(turnFriendsOn(context, ref)),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: FlumaelTokens.titleGap,
      bottom: FlumaelTokens.inlineGap,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: FlumaelTokens.titleS(color: FlumaelTokens.of(context).inkMuted),
      ),
    ),
  );
}

/// What a row of the list says: a picture and two lines.
class _Row extends StatelessWidget {
  final Widget avatar;
  final String title;
  final Widget? mark;
  final String? subtitle;
  final Widget? end;

  const _Row({
    required this.avatar,
    required this.title,
    required this.subtitle,
    this.mark,
    this.end,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      avatar,
      const SizedBox(width: FlumaelTokens.controlGap),
      Expanded(
        child: MarkedWords(title, mark: mark, line: subtitle),
      ),
      ?end,
    ],
  );
}

/// A friend and, in one line, what they are doing or when they were here.
class _FriendRow extends ConsumerWidget {
  final Friend friend;
  final RowPlace place;
  final bool selected;
  final VoidCallback onTap;

  const _FriendRow({
    super.key,
    required this.friend,
    required this.place,
    required this.selected,
    required this.onTap,
  });

  static const double height = 64;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final a = friendActivity(ref.watch(friendsControllerProvider), friend);
    final together = ref.watch(
      friendsTogetherProvider.select((t) => t.contains(friend.id)),
    );
    final now = a.now;
    final inRoom = a.inRoom;
    final live = together || now != null || a.room != null || inRoom != null;
    return AppMenuRegion(
      contextMenuBuilder: (context) => friendMenuItems(context, ref, friend),
      child: HoverRow(
        place: place,
        onTap: onTap,
        selected: selected,
        minHeight: height,
        picture: 40,
        circle: true,
        child: _Row(
          avatar: FriendAvatar(
            friend: friend,
            live: a.listening || (together && now == null),
          ),
          title: friend.name,
          mark: live ? LiveMark(playing: now?.playing ?? true) : null,
          subtitle: together
              ? l10n.friendsWithYou
              : inRoom != null
              ? l10n.friendsInRoomWith(inRoom.hostName ?? inRoom.name)
              : now != null
              ? [now.title, ?now.artist].join(', ')
              : a.room != null
              ? l10n.friendsRoomOpen(a.room!.count)
              : friendLastSong(l10n, friend, online: a.online) ??
                    (a.online
                        ? l10n.friendsOnlineIdle
                        : friend.lastSeenMs > 0
                        ? l10n.friendsSeen(
                            friendAgo(l10n, friend.lastSeenMs).toLowerCase(),
                          )
                        : l10n.friendsNothingShared),
        ),
      ),
    );
  }
}

/// Somebody asks to be friends: who, the symbols to compare, yes or no.
class _IncomingCard extends ConsumerWidget {
  final FriendRequest request;
  const _IncomingCard({super.key, required this.request});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final c = ref.read(friendsControllerProvider.notifier);
    final r = request;
    return Container(
      margin: const EdgeInsets.only(bottom: FlumaelTokens.inlineGap),
      padding: const EdgeInsets.all(FlumaelTokens.rowInset),
      decoration: BoxDecoration(
        color: t.surfaceContainer,
        borderRadius: BorderRadius.circular(FlumaelShape.pane),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FlumaelTokens.controlGap,
        children: [
          Row(
            children: [
              RoomAvatar(name: r.name, color: r.color),
              const SizedBox(width: FlumaelTokens.controlGap),
              Expanded(
                child: SettingWords(
                  title: r.name,
                  description: l10n.friendsAsksYou,
                ),
              ),
              MenuButton(
                icon: AppIcons.more_horiz,
                tooltip: l10n.menuMoreOptionsFor(r.name),
                menuBuilder: (_) => [
                  AppMenuItem(
                    icon: AppIcons.person_off,
                    label: l10n.blockPerson,
                    isDestructive: true,
                    onPressed: () async {
                      await blockPerson(
                        context,
                        ref,
                        id: r.id,
                        name: r.name,
                        color: r.color,
                        device: r.device,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          FingerprintSymbols(publicKey: r.publicKey, size: 28),
          Text(
            l10n.friendsFingerprintHelp(r.name),
            style: FlumaelTokens.caption(color: t.inkMuted),
          ),
          Row(
            spacing: FlumaelTokens.inlineGap,
            children: [
              Expanded(
                child: FlumaelButton(
                  label: l10n.friendsAccept,
                  expand: true,
                  onTap: () => unawaited(c.accept(r.id)),
                ),
              ),
              Expanded(
                child: FlumaelButton(
                  label: l10n.roomDecline,
                  style: FlumaelButtonStyle.soft,
                  expand: true,
                  onTap: () => c.decline(r.id),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A request sent and not answered yet.
class _OutgoingRow extends ConsumerWidget {
  final FriendRequest request;
  const _OutgoingRow({required this.request});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _Row(
      avatar: RoomAvatar(name: request.name, color: request.color),
      title: request.name,
      subtitle: l10n.friendsWaitingAnswer,
      end: FlumaelIconButton(
        icon: AppIcons.close,
        size: FlumaelTokens.controlS,
        iconSize: 18,
        tooltip: l10n.commonCancel,
        onTap: () => ref
            .read(friendsControllerProvider.notifier)
            .cancelRequest(request.id),
      ),
    );
  }
}
