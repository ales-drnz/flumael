import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_actions.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

// Friends on the album and artist pages. Their libraries are not this one,
// so everything is matched by name (friendMatchKey, friendArtistKeys) —
// a wrong match costs an avatar in the wrong place, never a wrong sound.

/// Friends listening to something now, and who listened to it lately
/// (newest first, one entry per friend).
@immutable
class FriendMatches {
  final List<Friend> now;
  final List<(Friend, int)> past;
  const FriendMatches(this.now, this.past);

  static const none = FriendMatches([], []);

  bool get isEmpty => now.isEmpty && past.isEmpty;

  /// What the widget shows, for `select`: a page must not rebuild on every
  /// friend's status beat.
  List<Object> get _shown => [
    for (final f in now) ...[f.id, f.name, f.color],
    '|',
    for (final (f, at) in past) ...[f.id, f.name, f.color, at],
  ];

  @override
  bool operator ==(Object other) =>
      other is FriendMatches && listEquals(other._shown, _shown);

  @override
  int get hashCode => Object.hashAll(_shown);
}

/// Whether two [friendMatchKey]s name the same album. The album must be
/// the same; the artist the same too, or one contained in the other —
/// a history entry carries the *track's* artist ("Neon Harbour, Luca
/// Brandi"), the album page the album's ("Neon Harbour"). Within one album
/// title the looser test is safe.
@visibleForTesting
bool sameAlbumKey(String a, String b) {
  final ia = a.indexOf('|');
  final ib = b.indexOf('|');
  if (ia < 0 || ib < 0) return false;
  if (a.substring(ia + 1) != b.substring(ib + 1)) return false;
  final x = a.substring(0, ia);
  final y = b.substring(0, ib);
  return x == y || x.isEmpty || y.isEmpty || x.contains(y) || y.contains(x);
}

bool _sameAlbum(String key, String? artist, String? album) {
  final k = friendMatchKey(artist, album);
  return k != null && sameAlbumKey(key, k);
}

FriendMatches _matches(
  FriendsState s,
  Set<String> exclude,
  bool Function(String? artist, String? album) hit,
) {
  final now = <Friend>[];
  final past = <(Friend, int)>[];
  for (final f in s.friends) {
    if (exclude.contains(f.id)) continue;
    final playing = s.online[f.id]?.nowPlaying;
    if (playing != null && hit(playing.artist, playing.album)) {
      now.add(f);
      continue;
    }
    for (final p in f.history) {
      if (hit(p.artist, p.album)) {
        past.add((f, p.atMs));
        break; // History is newest first.
      }
    }
  }
  past.sort((a, b) => b.$2.compareTo(a.$2));
  return FriendMatches(now, past);
}

/// Which friends listen or listened to the album [album] by [artist].
///
/// [together] (`friendsTogetherProvider`) are left out: they are listening
/// with this device, so what they play is what it plays — "Marco is
/// listening now" about the track Marco hears *with me* is not news.
FriendMatches albumFriendMatches(
  FriendsState s, {
  required String? artist,
  required String? album,
  Set<String> together = const {},
}) {
  final key = friendMatchKey(artist, album);
  if (key == null) return FriendMatches.none;
  return _matches(s, together, (ar, al) => _sameAlbum(key, ar, al));
}

/// Which friends listen or listened to [artist] — any credit naming them
/// ("Neon Harbour, Luca Brandi" counts for both).
/// [together] as in [albumFriendMatches].
FriendMatches artistFriendMatches(
  FriendsState s, {
  required String? artist,
  Set<String> together = const {},
}) {
  final keys = friendArtistKeys(artist);
  if (keys.isEmpty) return FriendMatches.none;
  return _matches(
    s,
    together,
    (ar, _) => friendArtistKeys(ar).any(keys.contains),
  );
}

/// One friend on one track of an album: playing it now, or when they last
/// played it.
@immutable
class TrackFriendMark {
  final Friend friend;
  final bool live;
  final int atMs;
  const TrackFriendMark(this.friend, {required this.live, this.atMs = 0});
}

/// The marks of an album's tracks, by title ([friendTrackKey],
/// without the artist: a featured artist on one copy of the track must not lose it).
@immutable
class TrackFriendMarks {
  final Map<String, TrackFriendMark> _byTitle;
  const TrackFriendMarks(this._byTitle);

  static const none = TrackFriendMarks({});

  bool get isEmpty => _byTitle.isEmpty;

  TrackFriendMark? operator [](String title) {
    final k = friendTrackKey(title);
    return k == null ? null : _byTitle[k];
  }

  List<Object> get _shown => [
    for (final e in _byTitle.entries) ...[
      e.key,
      e.value.friend.id,
      e.value.friend.name,
      e.value.live,
      e.value.atMs,
    ],
  ];

  @override
  bool operator ==(Object other) =>
      other is TrackFriendMarks && listEquals(other._shown, _shown);

  @override
  int get hashCode => Object.hashAll(_shown);
}

/// Who played which track of the album [album] by [artist]: whoever plays
/// it now first, else the most recent listen. [together] as in
/// [albumFriendMatches].
TrackFriendMarks albumTrackFriendMarks(
  FriendsState s, {
  required String? artist,
  required String? album,
  Set<String> together = const {},
}) {
  final key = friendMatchKey(artist, album);
  if (key == null) return TrackFriendMarks.none;
  final marks = <String, TrackFriendMark>{};
  final friends = [
    for (final f in s.friends)
      if (!together.contains(f.id)) f,
  ];
  for (final f in friends) {
    final playing = s.online[f.id]?.nowPlaying;
    if (playing != null && _sameAlbum(key, playing.artist, playing.album)) {
      final k = friendTrackKey(playing.title);
      if (k != null) marks[k] = TrackFriendMark(f, live: true);
    }
  }
  for (final f in friends) {
    for (final p in f.history) {
      if (!_sameAlbum(key, p.artist, p.album)) continue;
      final k = friendTrackKey(p.title);
      if (k == null) continue;
      final had = marks[k];
      if (had == null || (!had.live && had.atMs < p.atMs)) {
        marks[k] = TrackFriendMark(f, live: false, atMs: p.atMs);
      }
    }
  }
  return TrackFriendMarks(marks);
}

/// "Marco is listening now, Giulia yesterday", with a way to listen with
/// Marco: the aside of the album and artist pages. Built only when there is
/// a match.
///
/// One row of one height, whoever is listening: both lines and the button
/// keep their room, so a live friend arriving or leaving changes words,
/// never the page.
class ListeningFriends extends ConsumerWidget {
  final FriendMatches matches;

  /// Says "listened" rather than "played it": the page is a person, not a
  /// record.
  final bool artistPage;

  const ListeningFriends({
    super.key,
    required this.matches,
    this.artistPage = false,
  });

  static const double avatarSize = 32;

  /// Below this width the button is a glyph with its words as tooltip.
  static const double labelledActionMinWidth = 440;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = matches.now;
    final past = matches.past;
    String when(int at) => friendAgo(l10n, at).toLowerCase();
    // "Sara played it 2 h ago": one friend's listen.
    String pastOne((Friend, int) p) => artistPage
        ? l10n.friendsArtistPast(p.$1.name, when(p.$2))
        : l10n.friendsAlbumPast(p.$1.name, when(p.$2));
    // Under a live friend: everyone who listened before, in one line.
    String pastLine() {
      final (f, _) = past.first;
      if (past.length == 1) return pastOne(past.first);
      return artistPage
          ? l10n.friendsArtistPastMany(f.name, past.length - 1)
          : l10n.friendsAlbumPastMany(f.name, past.length - 1);
    }

    final first = now.firstOrNull;
    final people = [...now, for (final (f, _) in past) f];
    // Live: who plays it now, then who listened before. Idle: the latest
    // listen whole, then "Also Giulia, yesterday".
    final String title;
    final String? subtitle;
    if (first != null) {
      title = now.length == 1
          ? l10n.friendsAlbumNow(first.name)
          : l10n.friendsAlbumNowMany(first.name, now.length - 1);
      subtitle = past.isEmpty ? null : pastLine();
    } else {
      title = pastOne(past.first);
      subtitle = switch (past.length) {
        1 => null,
        2 => l10n.friendsAlsoListened(past[1].$1.name, when(past[1].$2)),
        _ => l10n.friendsAlsoListenedMany(past[1].$1.name, past.length - 2),
      };
    }

    return LayoutBuilder(
      builder: (context, c) => Row(
        children: [
          friendAvatarStack(
            people,
            size: avatarSize,
            listening: {for (final f in now) f.id},
          ),
          const SizedBox(width: FlumaelTokens.controlGap),
          Expanded(
            child: Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [
                // The room of two lines, whether there are two or one: the
                // page under it never moves, and one stands in the middle.
                const ExcludeSemantics(child: RowWords(' ', subtitle: ' ')),
                RowWords(
                  title,
                  subtitle: subtitle,
                  before: first == null
                      ? null
                      : const Padding(
                          padding: EdgeInsetsDirectional.only(
                            end: LiveMark.gap,
                          ),
                          child: LiveMark(),
                        ),
                ),
              ],
            ),
          ),
          if (first == null)
            const SizedBox(height: FlumaelTokens.controlM)
          else ...[
            const SizedBox(width: FlumaelTokens.controlGap),
            if (c.maxWidth >= labelledActionMinWidth)
              // At most half the row: a long name ellipsizes in the button
              // rather than squeezing the lines to nothing.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth / 2),
                child: FlumaelButton(
                  icon: AppIcons.headphones,
                  label: l10n.friendsListenWithName(first.name),
                  style: FlumaelButtonStyle.soft,
                  onTap: () => listenWithFriend(context, ref, first),
                ),
              )
            else
              FlumaelIconButton(
                icon: AppIcons.headphones,
                style: FlumaelButtonStyle.soft,
                tooltip: l10n.friendsListenWithName(first.name),
                onTap: () => listenWithFriend(context, ref, first),
              ),
          ],
        ],
      ),
    );
  }
}

/// A track row's "Marco, now" / "Giulia, yesterday": the friend's avatar,
/// and the words where the row has room for them. Ink while live.
class TrackFriendMarkView extends StatelessWidget {
  final TrackFriendMark mark;
  const TrackFriendMarkView({super.key, required this.mark});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final f = mark.friend;
    final text = l10n.friendsTrackMark(
      f.name,
      mark.live
          ? l10n.friendsNow.toLowerCase()
          : friendAgo(l10n, mark.atMs).toLowerCase(),
    );
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FriendAvatar(friend: f, size: 24, live: mark.live),
            if (context.isWide) ...[
              const SizedBox(width: FlumaelTokens.inlineGap),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.meta(
                    color: mark.live ? t.ink : t.inkMuted,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
