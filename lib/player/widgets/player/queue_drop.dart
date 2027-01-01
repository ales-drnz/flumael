import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/shared/providers/favourite_songs_provider.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/app_menu/entity_tracks.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/library/pin_drag.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where what is held over the player would go: after how many of the songs to
/// come. Null: nothing is held there.
final queueDropProvider = NotifierProvider<QueueDropPlace, int?>(
  QueueDropPlace.new,
);

class QueueDropPlace extends Notifier<int?> {
  @override
  int? build() => null;

  void hold(int? place) {
    if (ref.mounted) state = place;
  }
}

/// A part of the player that takes songs, an album or a playlist into the
/// queue: between two of the [QueueSlot]s in it, or right after what plays
/// where it has none.
class QueueDrop extends ConsumerStatefulWidget {
  final Widget child;

  const QueueDrop({super.key, required this.child});

  @override
  ConsumerState<QueueDrop> createState() => _QueueDropState();
}

class _QueueDropState extends ConsumerState<QueueDrop> {
  late final QueueDropPlace _held = ref.read(queueDropProvider.notifier);
  final Set<_QueueSlotState> _slots = {};
  EdgeDraggingAutoScroller? _scroller;
  Offset? _pointer;

  /// A room takes its host's songs, from whoever may add them.
  bool _takes(Object data) {
    final host = switch (data) {
      DraggedTracks(:final host) || DraggedItem(:final host) => host,
      _ => null,
    };
    if (host == null) return false;
    final room = ref.read(roomControlsProvider);
    return !room.guest || host && room.canAdd;
  }

  void _move(Offset pointer) {
    _pointer = pointer;
    _held.hold(_placeAt(pointer));
    _scroll();
  }

  /// The slots are found by their place: what is over them opens a gap, and
  /// moves them.
  int _placeAt(Offset pointer) {
    final slots = _slots.toList()
      ..sort((a, b) => a.widget.place.compareTo(b.widget.place));
    var place = 0;
    for (final slot in slots) {
      final row = slot.row;
      if (row == null) continue;
      if (pointer.dy < row.center.dy) {
        place = slot.widget.place;
        break;
      }
      place = slot.widget.place + (row.height > 0 ? 1 : 0);
    }
    // A room has words for the next one and for the last, not for a place.
    return place > 0 && ref.read(roomControlsProvider).guest
        ? _toCome.length
        : place;
  }

  List<PlayableTrack> get _toCome => _queue.skip(_now + 1).toList();
  PlayableTrack? get _playing => _queue.elementAtOrNull(_now);

  List<PlayableTrack> get _queue =>
      ref.read(playerQueueProvider).value ?? const [];
  int get _now => ref.read(playerControllerProvider).value?.queueIndex ?? 0;

  /// Near an end of what scrolls, the rest of it comes, for as long as the
  /// pointer is there.
  void _scroll() {
    final at = _pointer;
    final slot = _slots.firstOrNull;
    if (at == null || slot == null) return;
    final scrollable = Scrollable.maybeOf(slot.context);
    if (scrollable == null) return;
    if (_scroller?.scrollable != scrollable) {
      _scroller?.stopAutoScroll();
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        onScrollViewScrolled: () {
          if (_pointer case final at?) _move(at);
        },
        velocityScalar: 50,
      );
    }
    _scroller!.startAutoScrollIfNecessary(
      Rect.fromCenter(center: at, width: 1, height: QueueSlot.gap),
    );
  }

  void _leave() {
    _pointer = null;
    _scroller?.stopAutoScroll();
    _held.hold(null);
  }

  Future<void> _drop(Object data) async {
    final place = _placeAt(_pointer!);
    final toCome = _toCome;
    _leave();
    final last = place > 0 && place >= toCome.length;
    final after = place > 0 && !last ? toCome[place - 1].id : null;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final container = ProviderScope.containerOf(context, listen: false);
    final player = ref.read(playerControllerProvider.notifier);
    final service = ref.read(musicServiceProvider);
    // Where undoing it looks for them.
    final before = last ? toCome.last.id : after ?? _playing?.id;
    final guest = ref.read(roomControlsProvider).guest;
    if (data is DraggedTracks) {
      ref.read(trackSelectionProvider.notifier).clear();
    }
    try {
      final (tracks, host) = switch (data) {
        DraggedTracks(:final tracks, :final host) => (tracks, host),
        DraggedItem(:final item, :final host) => (
          item.isFavouriteSongs
              ? await favouriteSongsNow(container)
              : await entityTracks(service, item),
          host,
        ),
        _ => (const <MediaEntity>[], false),
      };
      if (tracks.isEmpty) return;
      last
          ? await player.addAllToQueue(tracks, own: !host)
          : await player.playAllNext(tracks, own: !host, after: after);
      // A room answers by itself.
      if (guest) return;
      showAppMessage(
        messenger,
        place == 0
            ? l10n.menuQueuedNext(tracks.length)
            : l10n.menuQueuedLast(tracks.length),
        onUndo: () => unawaited(
          player.removeAdded([for (final t in tracks) t.id], after: before),
        ),
      );
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'player', context: 'drop');
      if (navigator.mounted) {
        unawaited(
          ErrorDialog.failure(navigator.context, l10n.menuQueueFailed, e),
        );
      }
    }
  }

  @override
  void dispose() {
    if (_pointer != null) scheduleMicrotask(() => _held.hold(null));
    _pointer = null;
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Slots(
    state: this,
    child: DragTarget<Object>(
      hitTestBehavior: HitTestBehavior.opaque,
      onWillAcceptWithDetails: (d) => _takes(d.data),
      onMove: (d) {
        if (_takes(d.data)) _move(d.offset);
      },
      onLeave: (_) => _leave(),
      onAcceptWithDetails: (d) {
        _pointer = d.offset;
        unawaited(_drop(d.data));
      },
      builder: (context, _, _) => widget.child,
    ),
  );
}

class _Slots extends InheritedWidget {
  final _QueueDropState state;

  const _Slots({required this.state, required super.child});

  @override
  bool updateShouldNotify(_Slots old) => false;
}

/// A row of what comes next, the [place]th, over which the gap opens for what
/// is let go there. The one after the last holds nothing.
class QueueSlot extends ConsumerStatefulWidget {
  final int place;
  final Widget child;

  const QueueSlot({
    super.key,
    required this.place,
    this.child = const SizedBox(width: double.infinity),
  });

  static const double _hole = 48;

  /// What the open gap takes, with the room round it.
  static const double gap = _hole + 2 * 4;

  @override
  ConsumerState<QueueSlot> createState() => _QueueSlotState();
}

class _QueueSlotState extends ConsumerState<QueueSlot> {
  final _row = GlobalKey();
  _QueueDropState? _drop;

  /// Where the row is on screen, without its gap.
  Rect? get row {
    final box = _row.currentContext?.findRenderObject() as RenderBox?;
    return box == null || !box.hasSize
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drop?._slots.remove(this);
    _drop = context.dependOnInheritedWidgetOfExactType<_Slots>()?.state
      ?.._slots.add(this);
  }

  @override
  void dispose() {
    _drop?._slots.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = ref.watch(queueDropProvider.select((p) => p == widget.place));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpringTo.number(
          value: open ? 1 : 0,
          builder: (context, v, child) => v < 0.01
              ? const SizedBox.shrink()
              : SizedBox(
                  height: math.max(0, QueueSlot.gap * v),
                  child: Opacity(opacity: v.clamp(0, 1), child: child),
                ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(FlumaelShape.m),
                border: Border.all(
                  color: FlumaelTokens.of(context).ink,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
        KeyedSubtree(key: _row, child: widget.child),
      ],
    );
  }
}
