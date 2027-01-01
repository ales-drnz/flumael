import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/queued_servers.dart';
import 'package:flumael/player/audio/services/similar_music.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/queue_drop.dart';
import 'package:flumael/player/widgets/player/queue_from.dart';
import 'package:flumael/player/widgets/player/queue_row.dart';
import 'package:flumael/player/widgets/player/room_adders.dart';
import 'package:flumael/player/widgets/player/upcoming_row.dart';
import 'package:flumael/shared/providers/library_local_state.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/duration_utils.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/library/leaving_rows.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The player's queue around the current track, which the player names
/// itself: what already played (muted), and what comes next — reorderable by
/// its handle, removable (a swipe, its × under a pointer, Delete, a screen
/// reader's action), and as a whole cleared or saved as a playlist.
///
/// The scroll view is centred on what comes next (`center:`), so it opens
/// there without measuring anything; the played tracks grow upwards from it
/// and are one scroll away.
class PlayerQueue extends ConsumerStatefulWidget {
  const PlayerQueue({super.key});

  @override
  ConsumerState<PlayerQueue> createState() => _PlayerQueueState();
}

class _PlayerQueueState extends ConsumerState<PlayerQueue> {
  static const _nextKey = ValueKey('player_queue_next');

  /// An edit shown before the queue stream brings it back: the list the
  /// edit was made on, and the list it made. As soon as the stream
  /// publishes anything else, this is dropped and the stream is the truth.
  (List<PlayableTrack>, List<PlayableTrack>)? _pending;

  /// Each upcoming row's focus node, by its key. SliverReorderableList
  /// keys its items by index as well, so a moved row is always a new
  /// element: this node is handed to it, focus and all.
  final Map<Key, FocusNode> _rowFocus = {};

  /// Upcoming rows that just left: removed (×, Delete, a screen reader's
  /// action, Clear up next) or become the current track.
  late final LeavingRows<PlayableTrack> _rows = LeavingRows<PlayableTrack>(() {
    if (mounted) setState(() => _arrangement = null);
  });

  /// Rows that have just come, and how each does.
  Map<ValueKey<String>, RowArrival> _arriving = const {};

  /// So many new rows open their places, one under the other; more only fade.
  static const _unfoldMost = 3;

  /// What is drawn, kept until the queue, the current track or the leaving
  /// rows change.
  _Arrangement? _arrangement;

  _Arrangement _arrange(List<PlayableTrack> queue, int cur) {
    final known = _arrangement;
    if (known != null && identical(known.queue, queue) && known.cur == cur) {
      return known;
    }
    final upcoming = queue.sublist(cur + 1);
    // A stable key per entry: its id, and which occurrence of that id it
    // is (a track can be queued twice), never its index: a moved row keeps
    // its key. Counted here, in order, for the whole list: the rows are built
    // lazily and out of order.
    final seen = <String, int>{};
    final keys = <ValueKey<String>>[
      for (final track in upcoming)
        ValueKey(
          'queue_${track.id}#${seen[track.id] = (seen[track.id] ?? -1) + 1}',
        ),
    ];

    _noteArriving(keys, known, queue[cur].id);
    final display = _rows.arrange(context, keys, upcoming);
    _dropStaleFocus(_rows.order.toSet());
    // Only the songs nothing of the user's comes after.
    var similar = upcoming.length;
    while (similar > 0 && upcoming[similar - 1].similar) {
      similar--;
    }
    return _arrangement = _Arrangement(
      queue: queue,
      cur: cur,
      keys: keys,
      display: display,
      similarFrom: similar == upcoming.length
          ? display.length
          : display.indexOf(similar),
      time: upcoming.fold(
        Duration.zero,
        (a, b) => a + (b.duration ?? Duration.zero),
      ),
      oneServer: queue.every(
        (t) => t.room == null && t.serverId == queue.first.serverId,
      ),
    );
  }

  /// Nodes of rows that left the queue go after this frame, when their rows
  /// no longer hold them.
  void _dropStaleFocus(Set<Key> shown) {
    final stale = _rowFocus.keys.where((k) => !shown.contains(k)).toList();
    if (stale.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final k in stale) {
        if (!mounted) return;
        _rowFocus.remove(k)?.dispose();
      }
    });
  }

  /// Rows new to the same queue come in: "play next", "add to queue", a
  /// removal undone. Another queue is there at once.
  void _noteArriving(
    List<ValueKey<String>> keys,
    _Arrangement? before,
    String current,
  ) {
    _arriving = const {};
    if (before == null ||
        before.queue[before.cur].id != current ||
        FlumaelMotion.reduced(context)) {
      return;
    }
    final live = keys.toSet();
    if (_rows.live.keys.any((k) => !live.contains(k))) return;
    final fresh = [
      for (final k in keys)
        if (!_rows.live.containsKey(k)) k,
    ];
    final arrival = fresh.length <= _unfoldMost
        ? RowArrival.unfold
        : RowArrival.fade;
    _arriving = {for (final k in fresh) k: arrival};
  }

  FocusNode _focusFor(Key key) =>
      _rowFocus.putIfAbsent(key, () => FocusNode(debugLabel: '$key'));

  @override
  void dispose() {
    _rows.dispose();
    for (final n in _rowFocus.values) {
      n.dispose();
    }
    super.dispose();
  }

  List<PlayableTrack> _shown(List<PlayableTrack> queue) {
    final p = _pending;
    if (p != null && identical(p.$1, queue)) return p.$2;
    _pending = null;
    return queue;
  }

  /// Moves an entry, `to` as mpv's `playlist-move` target (the index before
  /// the removal) — see [PlayerController.moveQueueItem].
  void _move(
    List<PlayableTrack> base,
    List<PlayableTrack> shown,
    int from,
    int to,
  ) {
    final next = List<PlayableTrack>.from(shown);
    final item = next.removeAt(from);
    next.insert(to > from ? to - 1 : to, item);
    setState(() => _pending = (base, next));
    unawaited(
      ref.read(playerControllerProvider.notifier).moveQueueItem(from, to),
    );
  }

  void _remove(List<PlayableTrack> base, List<PlayableTrack> shown, int at) {
    final next = List<PlayableTrack>.from(shown);
    final gone = next.removeAt(at);
    setState(() => _pending = (base, next));
    unawaited(ref.read(playerControllerProvider.notifier).removeQueueItem(at));
    _offerUndo(
      AppLocalizations.of(context).queueRemoved(gone.title),
      [gone],
      at: at,
      after: shown[at - 1].id,
    );
  }

  Future<void> _clearUpcoming(List<PlayableTrack> shown, int cur) async {
    final l10n = AppLocalizations.of(context);
    final player = ref.read(playerControllerProvider.notifier);
    final gone = shown.sublist(cur + 1);
    // A room's guest cannot put them back: asked before, as ever.
    if (!player.canRestoreQueue()) {
      final ok = await showDestructiveConfirm(
        context,
        title: l10n.queueClearUpcomingTitle,
        message: l10n.queueClearUpcomingMessage(gone.length),
        confirmLabel: l10n.queueClearUpcoming,
      );
      if (!ok || !mounted) return;
      await player.clearUpcoming();
      return;
    }
    unawaited(player.clearUpcoming());
    _offerUndo(
      l10n.queueCleared(gone.length),
      gone,
      at: cur + 1,
      after: shown[cur].id,
    );
  }

  /// Says what went, at the foot of the list it went from: never over the
  /// transport under it.
  void _offerUndo(
    String message,
    List<PlayableTrack> gone, {
    required int at,
    required String after,
  }) {
    final player = ref.read(playerControllerProvider.notifier);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final list = context.findRenderObject() as RenderBox?;
    if (messenger == null || list == null || !player.canRestoreQueue()) return;
    final window = MediaQueryData.fromView(View.of(context));
    final place = list.localToGlobal(Offset.zero) & list.size;
    final inset = PageInset.of(context);
    showAppMessage(
      messenger,
      message,
      margin: EdgeInsets.fromLTRB(
        place.left + inset,
        0,
        math.max(0, window.size.width - place.right) + inset,
        // The Scaffold keeps it clear of the system's own bar.
        math.max(
              0,
              window.size.height - place.bottom - window.viewPadding.bottom,
            ) +
            FlumaelTokens.inlineGap,
      ),
      onUndo: () =>
          unawaited(player.restoreToQueue(gone, at: at, after: after)),
    );
  }

  Future<void> _saveAsPlaylist(List<PlayableTrack> queue) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ids = [for (final t in queue) t.itemId];
    // Read now: another server may be chosen while the name is typed.
    final own = queue.first.isFromOwnServer(ref.read(ownServerIdProvider));
    final service = own
        ? ref.read(ownMusicServiceProvider)
        : ref.read(queuedServersProvider).serviceFor(queue.first);
    if (service == null) return;
    final lists = ref.read(libraryMutationSignalProvider.notifier);
    final name = await showTextInputSheet(
      context,
      title: l10n.queueSaveAsPlaylist,
      label: l10n.libraryPlaylistNameHint,
      confirmLabel: l10n.commonSave,
      // An empty name marks the field (with no words: the label says it).
      validate: (name) => name.isEmpty ? '' : null,
      submit: (name) async {
        try {
          await service.createPlaylist(name, itemIds: ids);
          return null;
        } catch (e, s) {
          ErrorReporter.report(
            e,
            s,
            source: 'player',
            context: 'save as playlist',
          );
          return l10n.libraryCreatePlaylistFailed;
        }
      },
    );
    if (name == null) return;
    lists.notify();
    showAppMessage(messenger, l10n.queueSavedAsPlaylist(name));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final base =
        ref.watch(playerQueueProvider.select((s) => s.value)) ??
        const <PlayableTrack>[];
    final queue = _shown(base);
    final index = ref.watch(
      playerControllerProvider.select((s) => s.value?.queueIndex ?? 0),
    );
    if (queue.isEmpty) {
      return const _Empty();
    }
    final cur = index.clamp(0, queue.length - 1);
    final _Arrangement(:keys, :display, :similarFrom, :time, :oneServer) =
        _arrange(queue, cur);
    // A playlist is made where its songs are, while that server can be asked.
    final own = queue.first.isFromOwnServer(ref.watch(ownServerIdProvider));
    final canSave =
        oneServer &&
        (own ||
            ref.read(queuedServersProvider).serviceFor(queue.first) != null);
    // The similar music is a list of its own under the queue's.
    RowPlace placeOf(int d) => d < similarFrom
        ? RowPlace.of(d, similarFrom)
        : RowPlace.of(d - similarFrom, display.length - similarFrom);
    final goesOn =
        !ref.watch(roomControlsProvider.select((c) => c.guest)) &&
        queue[cur].isFromOwnServer(ref.watch(ownServerIdProvider)) &&
        ref.watch(ownMusicServiceProvider).capabilities.radio;
    final upcoming = keys.length;
    final from = watchQueueSource(ref);
    final notifier = ref.read(playerControllerProvider.notifier);
    // In someone else's room the queue is the host's: playing from it needs
    // the controls, editing it the queue permission, and it cannot be
    // saved as a playlist (its tracks are not on this device's server).
    final controls = ref.watch(roomControlsProvider);
    final adders = ref.watch(roomQueueAddersProvider);
    final canEdit = controls.canEditQueue;
    void Function()? jump(int q) =>
        controls.canControl ? () => notifier.skipToQueueItem(q) : null;

    final inset = EdgeInsets.symmetric(horizontal: PageInset.of(context));

    return QueueDrop(
      child: CustomScrollView(
        center: _nextKey,
        slivers: [
          // Slivers before `center` stack upwards from it, so this
          // heading comes first to sit on top of the played tracks.
          if (cur > 0)
            SliverPadding(
              padding: inset.copyWith(bottom: FlumaelTokens.inlineGap),
              sliver: SliverToBoxAdapter(
                child: SectionHeader(l10n.playerPlayed, role: TitleRole.group),
              ),
            ),
          // Grows upwards too: item 0 is the track just played.
          SliverPadding(
            padding: inset.copyWith(bottom: FlumaelTokens.sectionGapDense),
            sliver: SliverList.builder(
              itemCount: cur,
              itemBuilder: (context, i) {
                final q = cur - 1 - i;
                return Padding(
                  padding: queueRowGap,
                  child: QueueRow(
                    track: queue[q],
                    dimmed: true,
                    place: RowPlace.of(q, cur),
                    onTap: jump(q),
                    end: (length) =>
                        AddedLength(adders[queue[q].id], length: length),
                  ),
                );
              },
            ),
          ),
          SliverPadding(
            key: _nextKey,
            padding: inset,
            sliver: SliverList.list(
              children: [
                // The link is a line of words: a finger has the whole heading.
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  supportedDevices: const {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.stylus,
                  },
                  onTap: from == null
                      ? null
                      : () => openQueueSource(context, from),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _UpNext(
                        note: upcoming == 0
                            ? l10n.playerNothingNext
                            : '${l10n.trackCount(upcoming)}, '
                                  '${formatDuration(time)}',
                        onSave: canSave ? () => _saveAsPlaylist(queue) : null,
                        onClear: upcoming > 0 && canEdit
                            ? () => _clearUpcoming(queue, cur)
                            : null,
                      ),
                      if (from != null)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: QueueFrom(from),
                        ),
                      const SizedBox(height: FlumaelTokens.controlGap),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: inset.copyWith(
              bottom: goesOn && display.isNotEmpty
                  ? FlumaelTokens.itemGap
                  : goesOn
                  ? 0
                  : FlumaelTokens.sectionGapDense,
            ),
            sliver: SliverReorderableList(
              itemCount: display.length,
              // The dragged row is in the overlay: the colour is this place's.
              proxyDecorator: (child, _, _) => TokenScope(
                tokens: FlumaelTokens.read(context),
                child: HeldRow(child: child),
              ),
              onReorderStart: (_) => _rows.dragStarted(),
              onReorderEnd: (_) => _rows.dragEnded(),
              onReorderItem: (from, to) {
                final drop = _rows.dropped(from, to);
                if (!canEdit || drop == null) return;
                final (moved, liveTo) = drop;
                // The list shows queue[cur + 1 …]; the service speaks in
                // whole-queue indices. onReorderItem's `to` is already
                // adjusted for the removed item, but moveQueueItem takes
                // mpv's `playlist-move` target, which is not.
                final target = liveTo > moved ? liveTo + 1 : liveTo;
                _move(base, queue, cur + 1 + moved, cur + 1 + target);
              },
              itemBuilder: (context, d) {
                final entry = display[d];
                if (entry is LeavingItem<PlayableTrack>) {
                  return _rows.row(
                    entry,
                    UpcomingRow(
                      key: entry.key,
                      track: entry.item,
                      index: d,
                      place: placeOf(d),
                      focusNode: _focusFor(entry.key),
                      editable: canEdit,
                      leaving: true,
                      adder: adders[entry.item.id],
                      onTap: () {},
                      onRemove: () {},
                    ),
                  );
                }
                final i = entry as int;
                final q = cur + 1 + i;
                final track = queue[q];
                final key = keys[i];
                void remove() => _remove(base, queue, q);
                return QueueSlot(
                  key: key,
                  place: i,
                  child: UpcomingRow(
                    key: key,
                    track: track,
                    index: d,
                    place: placeOf(d),
                    heading: d == similarFrom ? l10n.similarMusicTitle : null,
                    focusNode: _focusFor(key),
                    editable: canEdit,
                    adder: adders[track.id],
                    onTap: jump(q),
                    onRemove: remove,
                    onSwiped: () {
                      _rows.nextAtOnce();
                      remove();
                    },
                    onSwipeCut: () =>
                        unawaited(notifier.removeUpcoming(track.id, at: q)),
                    arrival: _arriving[key],
                    // The same moves without a drag: a screen reader's
                    // actions, and Alt+↑/↓ on the focused row.
                    onMoveUp: i > 0 ? () => _move(base, queue, q, q - 1) : null,
                    onMoveDown: i < upcoming - 1
                        ? () => _move(base, queue, q, q + 2)
                        : null,
                  ),
                );
              },
            ),
          ),
          SliverPadding(
            padding: inset,
            sliver: SliverToBoxAdapter(child: QueueSlot(place: upcoming)),
          ),
          if (goesOn)
            SliverPadding(
              padding: inset.copyWith(bottom: FlumaelTokens.sectionGapDense),
              sliver: const SliverToBoxAdapter(child: _GoOn()),
            ),
        ],
      ),
    );
  }
}

/// What comes when the queue ends.
class _GoOn extends ConsumerWidget {
  const _GoOn();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final repeat = ref.watch(
      playerControllerProvider.select(
        (s) => s.value?.repeatMode ?? TrackRepeatMode.off,
      ),
    );
    return RowGroup(
      children: [
        SwitchRow(
          leading: const IconMark(AppIcons.all_inclusive),
          title: l10n.similarMusic,
          description: switch (repeat) {
            TrackRepeatMode.off => l10n.similarMusicWhen,
            TrackRepeatMode.all => l10n.similarMusicRepeat,
            TrackRepeatMode.one => l10n.similarMusicRepeatOne,
          },
          value: ref.watch(similarMusicProvider),
          onChanged: repeat != TrackRepeatMode.off
              ? null
              : (on) => ref.read(similarMusicProvider.notifier).set(on: on),
        ),
      ],
    );
  }
}

/// The queue as it is drawn, worked out by `_PlayerQueueState._arrange`.
class _Arrangement {
  final List<PlayableTrack> queue;
  final int cur;

  /// The upcoming tracks' rows, in order.
  final List<ValueKey<String>> keys;

  /// What the list shows: indices in [keys], and the leaving rows.
  final List<Object> display;

  /// Where in [display] the similar music at the end begins; its length: there
  /// is none.
  final int similarFrom;

  /// How long what comes next is.
  final Duration time;

  /// Every track is of one server of the user's.
  final bool oneServer;

  const _Arrangement({
    required this.queue,
    required this.cur,
    required this.keys,
    required this.display,
    required this.similarFrom,
    required this.time,
    required this.oneServer,
  });
}

/// The heading of what comes next, with how much it is beside it, and at the
/// line's end what is done to the queue as a whole.
class _UpNext extends StatelessWidget {
  final String note;

  /// Null: not offered.
  final VoidCallback? onSave;
  final VoidCallback? onClear;

  const _UpNext({required this.note, this.onSave, this.onClear});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final buttons = [
      if (onSave != null)
        FlumaelIconButton(
          icon: AppIcons.playlist_add,
          tooltip: l10n.queueSaveAsPlaylist,
          onTap: onSave,
        ),
      if (onClear != null)
        FlumaelIconButton(
          icon: AppIcons.clear_all,
          tooltip: l10n.queueClearUpcoming,
          onTap: onClear,
        ),
    ];
    return ConstrainedBox(
      // As tall without its buttons as with them.
      constraints: const BoxConstraints(minHeight: FlumaelTokens.controlM),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final title = Semantics(
                  header: true,
                  child: TitleText(l10n.playerUpNext, role: TitleRole.group),
                );
                final words = Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.meta(
                    color: FlumaelTokens.of(context).inkMuted,
                  ),
                );
                // Large text has no room for both on a line.
                return QueueRow.tallOf(context, c.maxWidth)
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [title, words],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          title,
                          const SizedBox(width: FlumaelTokens.controlGap),
                          Flexible(child: words),
                        ],
                      );
              },
            ),
          ),
          for (final (i, button) in buttons.indexed)
            i == buttons.length - 1 ? OnEdge.glyph(child: button) : button,
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      AppLocalizations.of(context).playerQueueEmpty,
      style: FlumaelTokens.bodyL(color: FlumaelTokens.of(context).inkMuted),
    ),
  );
}
