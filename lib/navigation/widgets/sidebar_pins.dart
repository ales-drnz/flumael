import 'dart:async';

import 'package:flumael/infrastructure/favourites/favourite_songs.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/providers/library_playlists.dart';
import 'package:flumael/shared/providers/shown_pins.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/library/pin_drag.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/shared/widgets/sheets/add_to_playlist_sheet.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One of the pinned as the sidebar draws it: whether its page is on screen,
/// and whether songs are held [over] it.
typedef PinBuilder =
    Widget Function(
      MediaEntity item, {
      required bool selected,
      required bool over,
      required VoidCallback onTap,
      required Widget Function(Widget cover) landing,
    });

/// What scrolls in the sidebar, open or folded: the sections at the [top], and
/// under them the albums and playlists the user pinned, in their own order.
///
/// What is dragged here is pinned where it is let go. While songs are dragged
/// the playlists that take them come after the pinned ones, which stay where
/// they are, so that nothing moves from where the pointer is going.
class SidebarPins extends ConsumerStatefulWidget {
  final Widget top;

  /// The album or playlist whose page is on screen.
  final String? selected;

  /// With its cover, where it can be seen.
  final void Function(MediaEntity item, CoverStart? cover) onOpen;

  /// Covers alone: the heading and the words for an empty list are left out.
  final bool folded;
  final PinBuilder builder;

  const SidebarPins({
    super.key,
    required this.top,
    required this.selected,
    required this.onOpen,
    this.folded = false,
    required this.builder,
  });

  @override
  ConsumerState<SidebarPins> createState() => _SidebarPinsState();
}

class _SidebarPinsState extends ConsumerState<SidebarPins> {
  /// A playlist's cover grows for a moment as the songs land, and the playlists
  /// stay as long as it takes to see it.
  static const double _grown = 1.2;
  static const Duration _hold = Duration(milliseconds: 120);
  static const Duration _seen = Duration(milliseconds: 600);

  final _heading = GlobalKey();

  /// Where what is dragged would go: before that one, or last.
  ({String? before})? _place;

  String? _landed;
  bool _pulse = false;
  Timer? _timer;
  EdgeDraggingAutoScroller? _scroller;
  Offset? _pointer;
  Object? _dragged;

  /// The playlist under the songs being dragged.
  String? _over;

  /// What is listed now, and whether it takes songs.
  List<({MediaEntity item, bool takes})> _rows = const [];
  final _keys = <String, GlobalKey>{};

  @override
  void dispose() {
    _timer?.cancel();
    // A step of the scroll may still end.
    _pointer = null;
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  /// What is dragged is at [pointer]. The rows are found by their place and not
  /// by the pointer's own targets: while the list scrolls none of it is one.
  void _move(Object? dragged, Offset pointer) {
    _dragged = dragged;
    _pointer = pointer;
    _find();
    final scrollable = Scrollable.of(_heading.currentContext!);
    if (_scroller?.scrollable != scrollable) {
      _scroller?.stopAutoScroll();
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        onScrollViewScrolled: _scrollOn,
        velocityScalar: 50,
      );
    }
    _scrollOn();
  }

  /// Near an end of what scrolls, the rest of it comes, for as long as the
  /// pointer is there.
  void _scrollOn() {
    final at = _pointer;
    if (at == null) return;
    _find();
    _scroller?.startAutoScrollIfNecessary(
      Rect.fromCenter(center: at, width: 1, height: 56),
    );
  }

  /// Which row the pointer is on, and where between two an item would go.
  void _find() {
    final at = _pointer!;
    String? over;
    ({String? before})? place;
    if (_dragged is DraggedTracks) {
      for (final row in _rows) {
        if (row.takes && (_rectOf(row.item.id)?.holds(at) ?? false)) {
          over = row.item.id;
        }
      }
    } else if (_under(at)) {
      place = (before: null);
      for (final row in _rows) {
        final rect = _rectOf(row.item.id);
        if (rect != null && at.dy < rect.center.dy) {
          place = (before: row.item.id);
          break;
        }
      }
    }
    if (_place != place || _over != over) {
      setState(() {
        _place = place;
        _over = over;
      });
    }
  }

  /// Nothing of a room host's is the user's to keep.
  static bool _takes(Object data) => switch (data) {
    DraggedTracks(:final host) || DraggedItem(:final host) => !host,
    _ => false,
  };

  Rect? _rectOf(String id) {
    final box = _keys[id]?.currentContext?.findRenderObject() as RenderBox?;
    return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  }

  void _leave() {
    _pointer = null;
    _dragged = null;
    _scroller?.stopAutoScroll();
    if (mounted && (_place != null || _over != null)) {
      setState(() => _place = _over = null);
    }
  }

  void _drop(DragTargetDetails<Object> details) {
    _pointer = details.offset;
    _dragged = details.data;
    _find();
    final (place, over) = (_place, _over);
    _leave();
    switch (details.data) {
      case final DraggedTracks songs when over != null:
        _take(_rows.firstWhere((r) => r.item.id == over).item, songs);
      case final DraggedItem dragged when place != null:
        unawaited(
          ref
              .read(pinsProvider.notifier)
              .pin(dragged.item, before: place.before),
        );
    }
  }

  void _take(MediaEntity playlist, DraggedTracks dropped) {
    unawaited(
      playlist.isFavouriteSongs
          ? _love(dropped.tracks)
          : addToPlaylists(context, ref, dropped.tracks.first, [
              playlist,
            ], tracks: dropped.tracks),
    );
    setState(() {
      _landed = playlist.id;
      _pulse = true;
    });
    ref.read(trackSelectionProvider.notifier).clear();
    _timer?.cancel();
    _timer = Timer(_hold, () {
      if (!mounted) return;
      setState(() => _pulse = false);
      _timer = Timer(_seen, () {
        if (mounted) setState(() => _landed = null);
      });
    });
  }

  Future<void> _love(List<MediaEntity> tracks) async {
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context, rootNavigator: true);
    try {
      for (final track in tracks) {
        final on = container
            .read(favoritesRepositoryProvider)
            .effectiveFavorite(track.id, serverIsFavorite: track.isFavorite);
        if (!on) await toggleFavoriteIn(container, track);
      }
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'favourites');
      if (navigator.mounted) {
        unawaited(
          ErrorDialog.failure(navigator.context, l10n.menuFavoriteFailed, e),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pins = watchPins(context, ref);
    final songs =
        ref.watch(trackSelectionProvider.select((s) => s.dragged)) ||
        _landed != null;
    // Read before they are wanted: a drag does not wait for a server.
    ref.listen(libraryPlaylistsProvider, (_, _) {});
    ref.listen(trackSelectionProvider.select((s) => s.dragged), (_, on) {
      if (on && ref.read(libraryPlaylistsProvider).hasError) {
        ref.invalidate(libraryPlaylistsProvider);
      }
    });
    final caps = ref.watch(musicServiceProvider.select((s) => s.capabilities));
    bool takes(MediaEntity p) =>
        p.type == MediaItemType.playlist &&
        (p.isFavouriteSongs || caps.playlistEdit && !p.smart);
    final pinned = {for (final p in pins ?? const <MediaEntity>[]) p.id};
    final l10n = AppLocalizations.of(context);
    final rows = [
      ...?pins,
      if (songs && pins != null)
        for (final p in [
          if (caps.favourites) favouriteSongsPlaylist(l10n.favouriteSongs),
          ...watchPlaylists(ref),
        ])
          if (!pinned.contains(p.id) && takes(p)) p,
    ];
    _rows = [for (final p in rows) (item: p, takes: takes(p))];
    _keys.removeWhere((id, _) => !_rows.any((r) => r.item.id == id));
    return DragTarget<Object>(
      onWillAcceptWithDetails: (d) => pins != null && _takes(d.data),
      onMove: (d) {
        if (pins != null && _takes(d.data)) _move(d.data, d.offset);
      },
      onLeave: (_) => _leave(),
      onAcceptWithDetails: _drop,
      builder: (context, _, _) => ClipRRect(
        // What scrolls ends as round as the shape it is cut from.
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(DockPill.corner),
        ),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: widget.top),
            if (pins != null)
              SliverToBoxAdapter(
                child: KeyedSubtree(
                  key: _heading,
                  child: widget.folded
                      ? const SizedBox.shrink()
                      : _Heading(
                          songs ? l10n.commonPlaylists : l10n.pinned,
                          empty: rows.isEmpty ? l10n.pinnedEmpty : null,
                          over: _place != null,
                        ),
                ),
              ),
            SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (context, i) => _row(
                rows,
                i,
                last: i == rows.length - 1,
                takes: songs ? takes(rows[i]) : null,
                pinned: pinned.contains(rows[i].id),
              ),
            ),
            if (rows.isEmpty && widget.folded && _place != null)
              const SliverToBoxAdapter(child: _DropLine()),
          ],
        ),
      ),
    );
  }

  /// Whether [pointer] is where the pinned are, and not over the sections.
  bool _under(Offset pointer) {
    final heading = _heading.currentContext?.findRenderObject() as RenderBox?;
    return heading != null &&
        pointer.dy >= heading.localToGlobal(Offset.zero).dy;
  }

  /// [takes]: whether it takes the songs being dragged; null without any.
  Widget _row(
    List<MediaEntity> rows,
    int i, {
    required bool last,
    required bool? takes,
    required bool pinned,
  }) {
    final p = rows[i];
    final pins = ref.read(pinsProvider.notifier);
    final up = !pinned || i == 0
        ? null
        : () => unawaited(pins.pin(p, before: rows[i - 1].id));
    final down = !pinned || last
        ? null
        : () => unawaited(
            pins.pin(p, before: i + 2 < rows.length ? rows[i + 2].id : null),
          );
    final l10n = AppLocalizations.of(context);
    return Stack(
      key: _keys.putIfAbsent(p.id, GlobalKey.new),
      clipBehavior: Clip.none,
      children: [
        AnimatedOpacity(
          opacity: takes ?? true ? 1 : 0.55,
          duration: FlumaelMotion.micro,
          // One node: the name, the press, the menu and the moves.
          child: MergeSemantics(
            child: Semantics(
              customSemanticsActions: {
                CustomSemanticsAction(label: l10n.queueMoveUp): ?up,
                CustomSemanticsAction(label: l10n.queueMoveDown): ?down,
              },
              child: AppMenuRegion(
                contextMenuBuilder: (context) => EntityMenu.buildItems(
                  context: context,
                  ref: ref,
                  entity: p,
                  onMoveUp: up,
                  onMoveDown: down,
                ),
                child: PinDrag(
                  item: p,
                  affinity: null,
                  child: widget.builder(
                    p,
                    selected: p.id == widget.selected,
                    over: _over == p.id,
                    onTap: () =>
                        widget.onOpen(p, switch (_keys[p.id]?.currentContext) {
                          final row? => coverOf(row, p),
                          null => null,
                        }),
                    landing: (cover) => SpringTo.number(
                      value: _pulse && _landed == p.id ? _grown : 1,
                      spring: FlumaelSprings.calm,
                      builder: (context, v, child) =>
                          Transform.scale(scale: v, child: child),
                      child: cover,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // In the middle of the room between two.
        if (_place == (before: p.id))
          const Positioned(left: 0, right: 0, top: -1, child: _DropLine()),
        if (last && _place == (before: null))
          const Positioned(left: 0, right: 0, bottom: -1, child: _DropLine()),
      ],
    );
  }
}

/// Where what is dragged would go.
class _DropLine extends StatelessWidget {
  const _DropLine();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      height: 2,
      decoration: ShapeDecoration(
        color: FlumaelTokens.of(context).primary,
        shape: const StadiumBorder(),
      ),
    ),
  );
}

/// What the list is, and while it is [empty] how it is filled.
class _Heading extends StatelessWidget {
  final String name;
  final String? empty;

  /// Something is held over the empty list.
  final bool over;

  const _Heading(this.name, {required this.empty, required this.over});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 36),
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Semantics(
              header: true,
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FlumaelTokens.titleS(color: t.onSurfaceVariant),
              ),
            ),
          ),
          if (empty case final words?)
            AnimatedContainer(
              duration: FlumaelMotion.micro,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: over
                    ? t.secondaryContainer
                    : t.secondaryContainer.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(FlumaelShape.l),
              ),
              child: Text(
                words,
                style: FlumaelTokens.meta(
                  color: over ? t.onSecondaryContainer : t.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

extension on Rect {
  /// Up and down alone: a row is as wide as its list.
  bool holds(Offset at) => at.dy >= top && at.dy < bottom;
}
