import 'dart:math' as math;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/cover_flight.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_dock.dart';
import 'package:flumael/player/widgets/player/player_pages.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/playing_choices.dart';
import 'package:flumael/player/widgets/player/queue_drop.dart';
import 'package:flumael/player/widgets/player/queue_from.dart';
import 'package:flumael/player/widgets/player/queue_row.dart';
import 'package:flumael/player/widgets/player/room_line.dart';
import 'package:flumael/player/widgets/player/track_fade.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/flumael/dock_place.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/reachable.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart' show RendererBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The player as a wide window shows it at rest: what fills a pane at the
/// right, which the shell cuts and paints.
class PlayerColumn extends ConsumerWidget {
  /// Opens the player over the window.
  final ValueChanged<PlayerView> onOpen;

  /// The page it shows itself, in the place of the large cover and of what
  /// plays next.
  final PlayerView view;
  final ValueChanged<PlayerView>? onView;

  const PlayerColumn({
    super.key,
    required this.onOpen,
    this.view = PlayerView.cover,
    this.onView,
  });

  static const double padding = 16;

  /// Round the tools' pill, which is concentric with the pane's corners.
  static const double _barGap = 8;

  /// The cover's corners, concentric with the pane's.
  static const double _corner = FlumaelShape.pane - padding;
  static const double _title = FlumaelTokens.controlM;

  /// The cover over a page, and how tall the names beside it are: as tall, or
  /// more with larger text.
  static const double _smallCover = 56;
  static double _headOf(BuildContext context) =>
      math.max(_smallCover, PlayingTitle.leastHeight(context));

  /// How far a glyph stands inside its button: the row that ends on one goes
  /// that much outside, so the glyph stands on the column's edge.
  static final double _glyphInset =
      (_title - FlumaelIconButton.glyphFor(_title)) / 2;

  /// What is under the cover, but for the names and what plays next, and the
  /// least of these.
  static const double _controls = 224;
  static const double _names = 72;
  static const double _next = 96;

  /// The pane's width in a window [window] wide, until the user drags it, and
  /// how far that goes.
  static const double least = 300;
  static const double most = 520;
  static double widthFor(double window) => (window * 0.275).clamp(320.0, 380.0);

  /// The pages among the tools, as they stand there.
  static const List<PlayerView> _pages = [
    PlayerView.lyrics,
    PlayerView.queue,
    PlayerView.info,
    PlayerView.room,
  ];

  /// To [page], or back to the cover from it.
  void _turn(PlayerView page) =>
      (onView ?? onOpen)(page == view ? PlayerView.cover : page);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final inRoom = ref.watch(roomControlsProvider.select((c) => c.inRoom));
    final under = ref.watch(underNamesProvider);
    // Where what comes next is out of sight, its button says it is taken.
    final dropping =
        view != PlayerView.cover &&
        ref.watch(queueDropProvider.select((p) => p != null));
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // Its menu leads to the album of the cover it shows.
    return CoverBeside(
      child: QueueDrop(
        child: Padding(
          padding: const EdgeInsets.only(top: padding, bottom: _barGap),
          child: LayoutBuilder(
            builder: (context, c) {
              final width = c.maxWidth - padding * 2;
              // The cover gives way first: everything under it stays reachable
              // in the shortest window.
              final cover = math.max(
                0.0,
                math.min(
                  width,
                  c.maxHeight -
                      _controls -
                      (_names + _next) * math.max(1, scale) -
                      (under ? RoomLine.heightOf(context) : 0),
                ),
              );
              final paged = view != PlayerView.cover;
              PlayerDockPage page(
                PlayerView page,
                IconData icon,
                String name,
              ) => (
                icon: icon,
                place: DockPlace(
                  name: name,
                  toggles: true,
                  selected:
                      page == view || dropping && page == PlayerView.queue,
                  onTap: () => _turn(page),
                  glyph: (ink) => Icon(icon, size: 24, color: ink),
                ),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Turning(
                      view: view,
                      cover: cover,
                      width: width,
                      onCover: () =>
                          paged ? _turn(view) : onOpen(PlayerView.cover),
                      onOpen: () => onOpen(view),
                    ),
                  ),
                  const SizedBox(height: FlumaelTokens.inlineGap),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _barGap),
                    child: PlayerDock(
                      selected: paged ? _pages.indexOf(view) : null,
                      onDrag: (i) => _turn(_pages[i]),
                      pages: [
                        page(
                          PlayerView.lyrics,
                          AppIcons.lyrics,
                          l10n.playerLyrics,
                        ),
                        page(
                          PlayerView.queue,
                          AppIcons.queue_music,
                          l10n.playerQueue,
                        ),
                        page(PlayerView.info, AppIcons.info, l10n.playerInfo),
                        page(
                          PlayerView.room,
                          AppIcons.group,
                          inRoom ? l10n.roomOpen : l10n.roomListenTogether,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// What plays next: as many whole rows as the column has room for.
class _UpNext extends ConsumerWidget {
  const _UpNext();

  static const int _max = 5;

  /// How far it lights up round its rows, under what is held over it.
  static const double _light = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue =
        ref.watch(playerQueueProvider.select((s) => s.value)) ?? const [];
    final index = ref.watch(
      playerControllerProvider.select((s) => s.value?.queueIndex ?? 0),
    );
    final dropping = ref.watch(queueDropProvider.select((p) => p != null));
    if (index + 1 >= queue.length && !dropping) return const SizedBox.expand();
    final from = watchQueueSource(ref);
    final canJump = ref.watch(roomControlsProvider.select((c) => c.canControl));
    final notifier = ref.read(playerControllerProvider.notifier);
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final scaler = MediaQuery.textScalerOf(context);
        final heading = scaler.scale(16) * 1.5 + 1 + 4;
        final row = QueueRow.heightOf(context, c.maxWidth);
        // The last rows give the gap its room.
        final room = c.maxHeight - heading - (dropping ? QueueSlot.gap : 0);
        final fit = (room / row).floor().clamp(0, _max);
        final next = queue.skip(index + 1).take(fit).toList();
        if (next.isEmpty && !dropping) return const SizedBox.expand();
        return Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            Positioned(
              left: -_light,
              right: -_light,
              top: -_light,
              bottom: 0,
              child: AnimatedOpacity(
                opacity: dropping ? 1 : 0,
                duration: FlumaelMotion.micro,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: FlumaelTokens.of(context).secondaryContainer,
                    borderRadius: BorderRadius.circular(FlumaelShape.xl),
                  ),
                ),
              ),
            ),
            // A gap that closes is still as tall as the row that comes back.
            ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                maxHeight: double.infinity,
                child: TrackFade.words(
                  track: queue.elementAtOrNull(index)?.id,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeader(
                        dropping ? l10n.menuPlayLast : l10n.playerUpNext,
                        role: TitleRole.group,
                        trailing: from == null || dropping
                            ? null
                            : QueueFrom(from),
                      ),
                      const SizedBox(height: 4),
                      for (final (i, track) in next.indexed)
                        QueueSlot(
                          place: i,
                          child: SizedBox(
                            height: row,
                            child: QueueRow(
                              track: track,
                              duration: false,
                              onTap: canJump
                                  ? () =>
                                        notifier.skipToQueueItem(index + 1 + i)
                                  : null,
                            ),
                          ),
                        ),
                      QueueSlot(place: next.length),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The column between its cover and one of its pages. The cover, the bar and
/// the transport are one of each and go from one place to the other; the
/// names, what plays next and the page are only there or not.
///
/// What comes and goes stands still: "Up next" is pushed out under the
/// transport, and the page is uncovered by it on its way down, so nothing is
/// ever read through the controls.
class _Turning extends StatefulWidget {
  final PlayerView view;

  /// The large cover's side, and the width of what stands under it.
  final double cover;
  final double width;
  final VoidCallback onCover;

  /// To the open player, on the same page.
  final VoidCallback onOpen;

  const _Turning({
    required this.view,
    required this.cover,
    required this.width,
    required this.onCover,
    required this.onOpen,
  });

  @override
  State<_Turning> createState() => _TurningState();
}

class _TurningState extends State<_Turning>
    with SingleTickerProviderStateMixin {
  /// 0 = the cover, 1 = a page.
  late final AnimationController _turn = AnimationController(
    vsync: this,
    value: _target,
  )..addStatusListener((_) => setState(() {}));

  /// The page last shown: the one that goes when the cover comes back.
  late PlayerView _page = widget.view;
  final _bounds = _TurnBounds();

  bool get _paged => widget.view != PlayerView.cover;
  double get _target => _paged ? 1 : 0;

  late final Animation<double> _faceOut = _turn.drive(
    Tween<double>(
      begin: 1,
      end: 0,
    ).chain(CurveTween(curve: const Interval(0, 0.35))),
  );

  /// Not before the cover has made room for them.
  late final Animation<double> _headerIn = _turn.drive(
    CurveTween(curve: const Interval(0.8, 1)),
  );
  late final Animation<double> _pageIn = _turn.drive(
    CurveTween(curve: const Interval(0.4, 0.95)),
  );

  @override
  void didUpdateWidget(_Turning old) {
    super.didUpdateWidget(old);
    if (_paged) _page = widget.view;
    if (_paged == (old.view != PlayerView.cover)) return;
    if (FlumaelMotion.reduced(context)) {
      // Everything is in its new place at once, and only the words fade.
      _turn.animateTo(_target, duration: FlumaelMotion.micro);
      return;
    }
    final spring = ArrivingSpring(
      FlumaelSprings.surface,
      from: _turn.value,
      to: _target,
      velocity: _turn.velocity,
    );
    _paged ? _turn.animateWith(spring) : _turn.animateBackWith(spring);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  /// The column's least width for the heart beside a page's names.
  static const double _heartFrom = 380;

  Widget _names({required bool centred}) => Row(
    crossAxisAlignment: centred
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.end,
    children: [
      Expanded(child: PlayingTitle(centred: centred)),
      const SizedBox(width: FlumaelTokens.inlineGap),
      // The menu has it too, where the names need the room.
      if (!centred || widget.width >= _heartFrom)
        const PlayingHeart(size: PlayerColumn._title),
      PlayingMenu(
        size: PlayerColumn._title,
        heart: !centred || widget.width >= _heartFrom,
      ),
      if (centred)
        FlumaelIconButton(
          icon: AppIcons.open_in_full,
          tooltip: AppLocalizations.of(context).playerOpen,
          onTap: widget.onOpen,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Out of sight, neither of the two is there.
    final face = !_turn.isCompleted || !_paged;
    final page = !_turn.isDismissed || _paged;
    return ClipRect(
      child: CustomMultiChildLayout(
        delegate: _TurnLayout(
          turn: _turn,
          reduced: FlumaelMotion.reduced(context) ? _target : null,
          cover: widget.cover,
          width: widget.width,
          head: PlayerColumn._headOf(context),
          bounds: _bounds,
        ),
        children: [
          if (page)
            LayoutId(
              id: _TurnPart.page,
              child: Reachable(
                reachable: _paged,
                child: ClipRect(
                  clipper: _PageClip(_turn, _bounds),
                  child: FadeTransition(
                    opacity: _pageIn,
                    child: PlayerPanel(
                      view: _page,
                      inset: PlayerColumn.padding,
                      onInfoClose: widget.onCover,
                    ),
                  ),
                ),
              ),
            ),
          if (page)
            LayoutId(
              id: _TurnPart.header,
              child: Reachable(
                reachable: _paged,
                child: FadeTransition(
                  opacity: _headerIn,
                  child: CoverGivesWay(child: _names(centred: true)),
                ),
              ),
            ),
          if (face) ...[
            LayoutId(
              id: _TurnPart.names,
              child: Reachable(
                reachable: !_paged,
                child: FadeTransition(
                  opacity: _faceOut,
                  child: CoverGivesWay(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [_names(centred: false), const UnderNames()],
                    ),
                  ),
                ),
              ),
            ),
            LayoutId(
              id: _TurnPart.next,
              child: Reachable(
                reachable: !_paged,
                child: FadeTransition(
                  opacity: _faceOut,
                  child: const QueueDrop(child: _UpNext()),
                ),
              ),
            ),
          ],
          LayoutId(
            id: _TurnPart.progress,
            child: const CoverGivesWay(child: PlayerProgress()),
          ),
          LayoutId(
            id: _TurnPart.transport,
            child: PlayerTransport.docked(width: widget.width),
          ),
          LayoutId(
            id: _TurnPart.cover,
            child: _OpenMark(
              shown: face,
              fade: _faceOut,
              reachable: !_paged,
              onOpen: widget.onOpen,
              child: Pressable(
                onTap: widget.onCover,
                semanticLabel: _paged ? l10n.playerShowCover : l10n.playerOpen,
                shape: const ControlShape.rounded(PlayerColumn._corner),
                pressedScale: FlumaelTokens.pressLarge,
                // On its way it is one picture, only painted smaller in its cut:
                // at each size it would be decoded again.
                child: CoverSpot(
                  radius: PlayerColumn._corner,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(PlayerColumn._corner),
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: PlayingCover(
                        size: face ? widget.cover : PlayerColumn._smallCover,
                        radius: 0,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The way to the open player, in the corner of the large cover: under the
/// pointer or the keyboard, and always where there is no mouse.
class _OpenMark extends StatefulWidget {
  final bool shown;
  final Animation<double> fade;
  final bool reachable;
  final VoidCallback onOpen;
  final Widget child;

  const _OpenMark({
    required this.shown,
    required this.fade,
    required this.reachable,
    required this.onOpen,
    required this.child,
  });

  @override
  State<_OpenMark> createState() => _OpenMarkState();
}

class _OpenMarkState extends State<_OpenMark> {
  /// From the cover's corner: concentric with its round.
  static const double _inset = 8;

  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final mouse = RendererBinding.instance.mouseTracker;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (widget.shown)
            Positioned(
              top: _inset,
              right: _inset,
              child: Reachable(
                reachable: widget.reachable,
                child: FadeTransition(
                  opacity: widget.fade,
                  child: CoverGivesWay(
                    child: Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      onFocusChange: (has) => setState(() => _focused = has),
                      child: ListenableBuilder(
                        listenable: mouse,
                        builder: (context, button) => AnimatedOpacity(
                          opacity:
                              _hovered || _focused || !mouse.mouseIsConnected
                              ? 1
                              : 0,
                          duration: FlumaelMotion.micro,
                          child: button,
                        ),
                        child: FlumaelIconButton(
                          icon: AppIcons.open_in_full,
                          style: FlumaelButtonStyle.soft,
                          tooltip: AppLocalizations.of(context).playerOpen,
                          onTap: widget.onOpen,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _TurnPart { page, header, names, next, progress, transport, cover }

/// Where the page ends while the controls go over it.
class _TurnBounds {
  double pageEnd = double.infinity;

  /// The names' height when last laid out.
  double names = 72;
}

class _PageClip extends CustomClipper<Rect> {
  final _TurnBounds bounds;

  _PageClip(Listenable turn, this.bounds) : super(reclip: turn);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, bounds.pageEnd.clamp(0.0, size.height));

  @override
  bool shouldReclip(_PageClip old) => old.bounds != bounds;
}

/// Only places change on the way: nothing but the cover is laid out again.
class _TurnLayout extends MultiChildLayoutDelegate {
  final Animation<double> turn;

  /// Where everything is under reduce motion.
  final double? reduced;
  final double cover;
  final double width;
  final double head;
  final _TurnBounds bounds;

  _TurnLayout({
    required this.turn,
    required this.reduced,
    required this.cover,
    required this.width,
    required this.head,
    required this.bounds,
  }) : super(relayout: turn);

  static const double _line = FlumaelTokens.inlineGap;

  @override
  void performLayout(Size size) {
    final v = reduced ?? turn.value;
    double at(double open, double paged) => open + (paged - open) * v;
    const left = PlayerColumn.padding;
    const small = PlayerColumn._smallCover;
    final row = BoxConstraints.tightFor(width: width);
    final glyph = PlayerColumn._glyphInset;

    // The names keep their height with any title, so the bar's place under
    // them does not depend on whether they are there.
    if (hasChild(_TurnPart.names)) {
      bounds.names = layoutChild(
        _TurnPart.names,
        BoxConstraints.tightFor(width: width + glyph),
      ).height;
      positionChild(_TurnPart.names, Offset(left, cover + _line));
    }
    final bar = layoutChild(_TurnPart.progress, row).height;
    final transport = layoutChild(_TurnPart.transport, row).height;

    final openBar = cover + _line + bounds.names + _line;
    final pagedTransport = size.height - transport;
    final pagedBar = pagedTransport - _line - bar;
    final barTop = at(openBar, pagedBar);
    final transportTop = at(
      openBar + bar + FlumaelTokens.itemGap,
      pagedTransport,
    );
    positionChild(_TurnPart.progress, Offset(left, barTop));
    positionChild(_TurnPart.transport, Offset(left, transportTop));

    if (hasChild(_TurnPart.next)) {
      final top = openBar + bar + transport + 2 * FlumaelTokens.itemGap;
      layoutChild(
        _TurnPart.next,
        BoxConstraints.tight(Size(width, math.max(0, size.height - top))),
      );
      positionChild(
        _TurnPart.next,
        Offset(left, transportTop + transport + FlumaelTokens.itemGap),
      );
    }
    if (hasChild(_TurnPart.header)) {
      const start = left + small + FlumaelTokens.controlGap;
      layoutChild(
        _TurnPart.header,
        BoxConstraints(
          minWidth: left + width + glyph - start,
          maxWidth: left + width + glyph - start,
          minHeight: head,
          maxHeight: head,
        ),
      );
      positionChild(_TurnPart.header, const Offset(start, 0));
    }
    if (hasChild(_TurnPart.page)) {
      final top = head + FlumaelTokens.controlGap;
      layoutChild(
        _TurnPart.page,
        BoxConstraints.tight(
          Size(size.width, math.max(0, pagedBar - _line - top)),
        ),
      );
      positionChild(_TurnPart.page, Offset(0, top));
      bounds.pageEnd = barTop - _line - top;
    }
    final rect = Rect.lerp(
      Rect.fromLTWH(left + (width - cover) / 2, 0, cover, cover),
      Rect.fromLTWH(left, (head - small) / 2, small, small),
      // Ahead of the rest: it is out of the names' place as they come.
      1 - (1 - v) * (1 - v),
    )!;
    layoutChild(_TurnPart.cover, BoxConstraints.tight(rect.size));
    positionChild(_TurnPart.cover, rect.topLeft);
  }

  @override
  bool shouldRelayout(_TurnLayout old) =>
      old.cover != cover ||
      old.width != width ||
      old.head != head ||
      old.reduced != reduced;
}
