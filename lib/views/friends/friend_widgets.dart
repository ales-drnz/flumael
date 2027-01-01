import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/music_visualizer.dart';
import 'package:flumael/shared/widgets/people/friend_picture.dart';
import 'package:flumael/shared/widgets/people/room_widgets.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A friend's avatar: their picture when they sent one, else their initial
/// on their colour; a circle, and a petal while they are [live].
class FriendAvatar extends StatelessWidget {
  final Friend friend;
  final double size;
  final bool live;

  /// A border in the colour of what it stands on, outside [size].
  final Color? rim;
  final double rimWidth;

  const FriendAvatar({
    super.key,
    required this.friend,
    this.size = 40,
    this.live = false,
    this.rim,
    this.rimWidth = 4,
  });

  @override
  Widget build(BuildContext context) => FriendPicture(
    pictureKey: friend.avatarKey,
    avatar: true,
    builder: (context, bytes) => RoomAvatar(
      name: friend.name,
      color: friend.color,
      size: size,
      live: live,
      rim: rim,
      rimWidth: rimWidth,
      image: bytes,
    ),
  );
}

/// The cover of what a friend plays, the friend over its corner with a rim
/// of the card's own colour. It takes the cover's room alone.
class CoverWithFriend extends StatelessWidget {
  final String? coverKey;
  final Friend friend;
  final bool listening;
  final double size;

  const CoverWithFriend({
    super.key,
    required this.coverKey,
    required this.friend,
    required this.listening,
    this.size = 60,
  });

  static const double _avatar = 28;
  static const double _rim = 3;

  /// How far the friend goes past the cover, to the right and below alike:
  /// with its rim, well inside the card's own padding.
  static const double _out = 3;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        FriendCover(coverKey: coverKey, size: size),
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

/// [RoomAvatarStack] of friends, each with their picture. Those in
/// [listening] (by id) are petals.
Widget friendAvatarStack(
  List<Friend> friends, {
  required double size,
  int max = 3,
  Color? surface,
  Set<String> listening = const {},
}) {
  final byId = {for (final f in friends) f.id: f};
  return RoomAvatarStack(
    members: friendMembers(friends),
    size: size,
    max: max,
    surface: surface,
    avatarBuilder: (m, size, rim, rimWidth) {
      final f = byId[m.id];
      return f == null
          ? RoomAvatar(
              name: m.name,
              color: m.color,
              size: size,
              rim: rim,
              rimWidth: rimWidth,
            )
          : FriendAvatar(
              friend: f,
              size: size,
              live: listening.contains(f.id),
              rim: rim,
              rimWidth: rimWidth,
            );
    },
  );
}

/// This device's own avatar: the picture picked in the profile, else the
/// initial and colour.
class MyAvatar extends ConsumerWidget {
  final String name;
  final int color;
  final double size;
  const MyAvatar({
    super.key,
    required this.name,
    required this.color,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = ref.watch(
      friendsControllerProvider.select((s) => s.data.myAvatarKey),
    );
    return FriendPicture(
      pictureKey: key,
      avatar: true,
      builder: (context, bytes) =>
          RoomAvatar(name: name, color: color, size: size, image: bytes),
    );
  }
}

/// A friend's status, before the title of what they play: three bars while
/// it plays, a pause glyph while paused, three low bars for a track known
/// from before (offline). Always [width] wide, so the title beside it never
/// moves when a friend pauses or resumes.
///
/// It stands still, in [MusicVisualizer]'s look: only this device's own
/// music moves anything on screen.
class LiveMark extends StatelessWidget {
  final bool playing;

  /// A track known from before (the friend is offline): neither playing
  /// nor paused now.
  final bool idle;
  const LiveMark({super.key, this.playing = true, this.idle = false});

  /// The mark's width: three 3 pt bars, each followed by 2 pt.
  static const double width = 3 * (_bar + _barGap);

  /// Its height (the pause glyph's box).
  static const double height = 13;

  /// The gap between the mark and the title beside it.
  static const double gap = 6;

  static const double _bar = 3;
  static const double _barGap = 2;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    Widget bars(Color color, List<double> heights) => Row(
      key: ValueKey(idle ? 'live_mark_idle' : 'live_mark_playing'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final h in heights)
          Container(
            width: _bar,
            height: h,
            margin: const EdgeInsetsDirectional.only(end: _barGap),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(_bar / 2),
            ),
          ),
      ],
    );
    final mark = idle
        ? bars(t.inkDisabled, const [4, 4, 4])
        : playing
        ? bars(t.ink, [
            for (final share in MusicVisualizer.restProfile.take(3))
              height * share,
          ])
        : Icon(
            AppIcons.pause,
            key: const ValueKey('live_mark_paused'),
            size: height,
            color: t.inkMuted,
          );
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: Align(alignment: AlignmentDirectional.bottomStart, child: mark),
      ),
    );
  }
}

/// "Now", "12 min ago", "2 h ago", "Yesterday", "3 days ago".
String friendAgo(AppLocalizations l10n, int atMs, {int? nowMs}) {
  final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final d = Duration(milliseconds: now - atMs);
  if (d.inMinutes < 2) return l10n.friendsNow;
  if (d.inMinutes < 60) return l10n.friendsMinutesAgo(d.inMinutes);
  if (d.inHours < 24) return l10n.friendsHoursAgo(d.inHours);
  if (d.inDays < 2) return l10n.friendsYesterday;
  return l10n.friendsDaysAgo(d.inDays);
}

/// The last song of a friend who is not listening and when it was, from what
/// this device already knows; null when that is nothing.
String? friendLastSong(
  AppLocalizations l10n,
  Friend f, {
  required bool online,
}) {
  final play = f.history.firstOrNull;
  final (String? title, int atMs) = switch (f.lastNowPlaying) {
    final last? when !online => (last.title, f.lastSeenMs),
    _ => (play?.title, play?.atMs ?? 0),
  };
  if (title == null) return null;
  return atMs > 0 ? '$title, ${friendAgo(l10n, atMs).toLowerCase()}' : title;
}

/// What the profile and the rows say a friend is doing. `listening` is true
/// while something plays for them now: not while they are paused.
({
  FriendNowPlaying? now,
  FriendRoom? room,
  FriendInRoom? inRoom,
  bool online,
  bool listening,
  int? lastAtMs,
})
friendActivity(FriendsState s, Friend f) {
  final st = s.online[f.id];
  final last = f.history.isNotEmpty ? f.history.first.atMs : null;
  return (
    now: st?.nowPlaying,
    room: st?.room,
    inRoom: st?.inRoom,
    online: st != null,
    listening:
        st?.nowPlaying?.playing ?? (st?.room != null || st?.inRoom != null),
    lastAtMs: st != null
        ? null
        : (last ?? (f.lastSeenMs > 0 ? f.lastSeenMs : null)),
  );
}

/// The friends of a room as [RoomMember]s, for [RoomAvatarStack].
List<RoomMember> friendMembers(Iterable<Friend> friends) => [
  for (final f in friends)
    RoomMember(id: f.id, name: f.name, color: f.color, device: f.device),
];

/// The friends listening now, two at most.
class FriendsListening extends ConsumerWidget {
  /// The row's own colour, around each picture.
  final Color surface;

  /// How many of them: one on the folded sidebar's glyph.
  final int most;
  final double size;

  const FriendsListening({
    super.key,
    required this.surface,
    this.most = 2,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // What is drawn of the two, not the friends: those change with every
    // beat of what they play.
    final (first, second) = ref.watch(
      friendsControllerProvider.select((s) {
        final listening = [
          for (final f in s.friends)
            if (s.online[f.id]?.nowPlaying != null)
              (id: f.id, name: f.name, color: f.color, picture: f.avatarKey),
        ];
        return (listening.firstOrNull, listening.elementAtOrNull(1));
      }),
    );
    if (first == null) return const SizedBox.shrink();
    final data = ref.read(friendsControllerProvider).data;
    return ExcludeSemantics(
      child: friendAvatarStack(
        [
          ?data.friend(first.id),
          if (second != null && most > 1) ?data.friend(second.id),
        ],
        size: size,
        surface: surface,
      ),
    );
  }
}
