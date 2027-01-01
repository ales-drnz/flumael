import 'dart:math' as math;

import 'package:flumael/infrastructure/domain/lyrics.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/back_follow.dart';
import 'package:flumael/navigation/player_drag.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/air_play_provider.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/lyric_shift_provider.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/air_play_button.dart';
import 'package:flumael/player/widgets/player/cover_flight.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_pages.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/player_volume.dart';
import 'package:flumael/player/widgets/player/playing_choices.dart';
import 'package:flumael/player/widgets/player/track_deck.dart';
import 'package:flumael/player/widgets/player/track_fade.dart';
import 'package:flumael/player/widgets/player/track_travel.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/reachable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The open player of a narrow window. On a phone the cover fills the head of
/// the screen and melts into the field; under it the names, the bar and the
/// transport, and nothing else. Lyrics, queue, info and the room are in a
/// sheet at the bottom: its edge shows the line being sung, and pulled up (or
/// tapped) it takes the screen, the cover going into its small header.
///
/// On a wider window that is still no pane, the cover is a card in the middle.
class PhonePlayer extends StatefulWidget {
  final PlayerView view;
  final ValueChanged<PlayerView> onView;
  final VoidCallback onClose;

  /// Whether the volume is here: a phone's own keys are its.
  final bool volume;

  /// Where its sheet answers the way back.
  final PlayerBack? back;

  const PhonePlayer({
    super.key,
    required this.view,
    required this.onView,
    required this.onClose,
    required this.volume,
    this.back,
  });

  @override
  State<PhonePlayer> createState() => _PhonePlayerState();
}

/// Around everything but the cover.
const double _inset = 24;

/// Where a glyph stands inside its 48 pt button: such a button goes that much
/// past the inset.
const double _glyph = 12;

class _PhonePlayerState extends State<PhonePlayer>
    with TickerProviderStateMixin {
  /// Up to this width the cover goes to the edges.
  static const double _phone = 600;

  /// The one column the names and the controls stand in: a phone's whole
  /// width; on a wider window about as wide as the cover can be over them.
  static const double _maxColumn = 640;
  static const double _minColumn = 340;
  static const double _under = 440;

  /// From this wide the column is a tablet's, with the names of one.
  static const double _large = 560;

  /// A window shorter than this has the smaller transport.
  static const double _tall = 720;

  /// 0 = the cover, 1 = the sheet over it.
  late final AnimationController _rise = AnimationController(
    vsync: this,
    value: _target,
  )..addStatusListener(_onStatus);
  late final PlayerDrag _drag = PlayerDrag(expansion: _rise, settle: _settle);
  late final BackFollow _follow;

  /// The last page asked for: the one that goes down with the sheet.
  late PlayerView _page = widget.view;

  /// Where the sheet is going, so the view the shell gives back after a pull
  /// does not start the way anew.
  late double _goal;

  /// Whether any of the page shows, and any of what is under the cover: the
  /// one out of sight is not there.
  late bool _shown = !_atCover;
  late bool _faced = _atCover;

  bool get _atCover => widget.view == PlayerView.cover;
  double get _target => _atCover ? 0 : 1;

  @override
  void initState() {
    super.initState();
    // Now: read first after a change, it would already be the new one.
    _goal = _target;
    _follow = BackFollow(vsync: this, value: _rise, settle: _settle);
    widget.back?.sheet = _follow;
  }

  @override
  void didUpdateWidget(PhonePlayer old) {
    super.didUpdateWidget(old);
    if (!_atCover) _page = widget.view;
    if (_target != _goal) _go(_target);
  }

  @override
  void dispose() {
    if (_fromPill?.sheet == _travel) _fromPill?.sheet = null;
    if (widget.back?.sheet == _follow) widget.back?.sheet = null;
    _follow.dispose();
    _rise.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    final shown = !status.isDismissed;
    final faced = !status.isCompleted;
    if (shown == _shown && faced == _faced) return;
    setState(() {
      _shown = shown;
      _faced = faced;
    });
  }

  /// With the finger's [velocity], or the speed it already has.
  void _go(double target, [double? velocity]) {
    _follow.drop();
    _goal = target;
    if (FlumaelMotion.reduced(context)) {
      _rise.value = target;
      return;
    }
    final spring = ArrivingSpring(
      FlumaelSprings.surface,
      from: _rise.value,
      to: target,
      velocity: velocity ?? _rise.velocity,
      still: 0.002,
    );
    target == 0 ? _rise.animateBackWith(spring) : _rise.animateWith(spring);
  }

  /// The finger let the sheet go.
  void _settle(double target, double velocity) {
    _go(target, velocity);
    if (target == 0 && !_atCover) widget.onView(PlayerView.cover);
    if (target == 1 && _atCover) widget.onView(_page);
  }

  void _pull(WidgetRef ref, double dy) {
    // From the cover it brings up what its edge was showing.
    if (_rise.isDismissed) _page = ref.read(_edgeProvider).page;
    _drag.dragBy(dy);
  }

  /// [child] moves the sheet under the finger.
  Widget _pulled(Widget child) => Consumer(
    builder: (context, ref, child) => GestureDetector(
      onVerticalDragUpdate: (d) => _pull(ref, d.primaryDelta ?? 0),
      onVerticalDragEnd: (d) => _drag.dragEnd(d.primaryVelocity ?? 0),
      onVerticalDragCancel: _drag.dragCancel,
      child: child,
    ),
    child: child,
  );

  Animation<double> _out(double to) => _rise.drive(
    Tween<double>(begin: 1, end: 0).chain(CurveTween(curve: Interval(0, to))),
  );
  Animation<double> _in(double from, double to) =>
      _rise.drive(CurveTween(curve: Interval(from, to)));

  /// What stands under the cover, the way out over it, the sheet's edge; and
  /// what comes: the header, the page.
  late final Animation<double> _leaving = _out(0.25);
  late final Animation<double> _barOut = _out(0.35);
  late final Animation<double> _edgeOut = _out(0.12);
  late final Animation<double> _arriving = _in(0.5, 1);
  late final Animation<double> _paging = _in(0.1, 0.3);

  /// The name and Play, which go from under the cover to the header.
  late final SheetTravel _travel = SheetTravel(_rise);

  /// The same from the pill, which waits while the sheet moves.
  PlayerTravel? _fromPill;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fromPill = PlayerTravel.maybeOf(context)?..sheet = _travel;
  }

  /// Where the covers are, for the name under them, and for the one that flies
  /// here from the pill.
  late final DeckSlide _slide =
      CoverFlight.maybeOf(context)?.slide ?? DeckSlide();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      _travel.toEnd = !_atCover;
      final window = c.biggest;
      final safe = MediaQuery.paddingOf(context);
      final edge = window.width <= _phone;
      final layout = _PhoneLayout(
        rise: _rise,
        edge: edge,
        safeTop: safe.top,
        column: math.min(
          window.width - 2 * _inset,
          (window.height - _under).clamp(_minColumn, _maxColumn),
        ),
        peek: _Edge.height + math.max(safe.bottom, 16),
        travel: _travel,
      );
      _drag.travel = math.max(
        1,
        window.height - layout.peek - layout.raisedTop,
      );
      return CustomMultiChildLayout(
        delegate: layout,
        children: [
          LayoutId(
            id: _Part.cover,
            child: _Cover(
              rise: _rise,
              edge: edge,
              swipes: _atCover,
              slide: _slide,
            ),
          ),
          LayoutId(
            id: _Part.face,
            child: Reachable(
              reachable: _atCover,
              child: FadeTransition(
                opacity: _leaving,
                child: _faced
                    ? _Face(
                        tall: window.height >= _tall,
                        large: layout.column >= _large,
                        travel: _travel,
                        slide: _slide,
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
          LayoutId(
            id: _Part.bar,
            child: Reachable(
              reachable: _atCover,
              child: FadeTransition(
                opacity: _barOut,
                child: _Bar(onClose: widget.onClose, volume: widget.volume),
              ),
            ),
          ),
          LayoutId(
            id: _Part.sheet,
            child: _pulled(_sheet(safe.bottom, layout.peek)),
          ),
          LayoutId(
            id: _Part.header,
            child: Reachable(
              reachable: !_atCover,
              child: _pulled(
                FadeTransition(
                  opacity: _arriving,
                  child: _shown
                      ? _Header(
                          onTap: () => widget.onView(PlayerView.cover),
                          travel: _travel,
                        )
                      : const SizedBox(height: _Header.cover),
                ),
              ),
            ),
          ),
          if (_shown && _faced)
            LayoutId(
              id: _Part.travel,
              child: _pulled(TravellingTrack(_travel)),
            ),
        ],
      );
    },
  );

  Widget _sheet(double safeBottom, double peek) => Builder(
    builder: (context) {
      final t = FlumaelTokens.of(context).onSheet;
      return TokenScope(
        tokens: t,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: t.ground,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(FlumaelShape.xl),
            ),
          ),
          child: NotificationListener<ScrollNotification>(
            // A list pulled down at its top takes the sheet, not the player.
            onNotification: (n) {
              _drag.onScroll(n);
              return true;
            },
            child: Stack(
              children: [
                if (_shown)
                  Positioned.fill(
                    child: Reachable(
                      reachable: !_atCover,
                      child: FadeTransition(
                        opacity: _paging,
                        child: PlayerScrollScope(
                          drag: _drag,
                          child: _Opened(
                            view: _page,
                            onView: widget.onView,
                            bottom: safeBottom,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Reachable(
                    reachable: _atCover,
                    child: FadeTransition(
                      opacity: _edgeOut,
                      child: _Edge(onPage: widget.onView, room: peek),
                    ),
                  ),
                ),
                const Positioned(
                  top: _Edge.handleTop,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(child: _Handle()),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

enum _Part { cover, face, bar, sheet, header, travel }

/// Where the parts stand, from the cover to the raised sheet: only places
/// change with it, so nothing is built again on the way.
class _PhoneLayout extends MultiChildLayoutDelegate {
  final Animation<double> rise;
  final bool edge;
  final double safeTop;
  final double column;

  /// How much of the sheet shows under the cover.
  final double peek;
  final SheetTravel travel;

  _PhoneLayout({
    required this.rise,
    required this.edge,
    required this.safeTop,
    required this.column,
    required this.peek,
    required this.travel,
  }) : super(relayout: rise);

  /// The names stand over the end of the cover, where it has melted.
  static const double _overlap = 24;

  /// The cover may be this much taller than wide, its sides cut, before the
  /// field shows between it and the names.
  static const double _tallest = 1.35;

  static const double _gap = 20;
  static const double _barHeight = 72;
  static const double _sheetWidth = 640;

  double get _headerTop => safeTop + 8;
  double get raisedTop => _headerTop + _Header.cover + 16;

  @override
  void performLayout(Size size) {
    final e = rise.value;
    final width = column + 2 * _inset;
    final left = (size.width - width) / 2;
    final face = layoutChild(_Part.face, BoxConstraints.tightFor(width: width));
    final faceTop = size.height - peek - _gap - face.height;
    // With the name and Play on their way up, what stands with them goes
    // along while it fades.
    travel.along = (_headerTop - faceTop) * e;
    positionChild(_Part.face, Offset(left, faceTop + travel.along));
    if (hasChild(_Part.travel)) {
      layoutChild(_Part.travel, BoxConstraints.tight(size));
      positionChild(_Part.travel, Offset.zero);
    }

    final Rect open;
    if (edge) {
      final height = (faceTop + _overlap).clamp(0.0, size.width * _tallest);
      open = Rect.fromLTWH(0, 0, size.width, height);
    } else {
      final top = safeTop + _barHeight;
      final room = math.max(0.0, faceTop - _gap - top);
      final side = math.min(column, room);
      open = Rect.fromLTWH(
        (size.width - side) / 2,
        top + (room - side) / 2,
        side,
        side,
      );
    }
    // The raised sheet and what stands over it are on one line.
    final sheet = math.min(size.width, _sheetWidth);
    final sheetLeft = (size.width - sheet) / 2;
    final small = Rect.fromLTWH(
      sheetLeft + _inset,
      _headerTop,
      _Header.cover,
      _Header.cover,
    );
    // Ahead of the name, which follows it up: they never cross.
    final cover = Rect.lerp(open, small, 1 - (1 - e) * (1 - e))!;
    layoutChild(_Part.cover, BoxConstraints.tight(cover.size));
    positionChild(_Part.cover, cover.topLeft);

    layoutChild(_Part.bar, BoxConstraints.tightFor(width: size.width));
    positionChild(_Part.bar, Offset(0, safeTop));
    layoutChild(_Part.header, BoxConstraints.tightFor(width: sheet));
    positionChild(_Part.header, Offset(sheetLeft, _headerTop));

    final rest = size.height - peek;
    layoutChild(
      _Part.sheet,
      BoxConstraints.tight(
        Size(sheet, math.max(peek, size.height - raisedTop)),
      ),
    );
    positionChild(
      _Part.sheet,
      Offset(sheetLeft, rest + (raisedTop - rest) * e),
    );
  }

  @override
  bool shouldRelayout(_PhoneLayout old) =>
      old.edge != edge ||
      old.safeTop != safeTop ||
      old.column != column ||
      old.peek != peek;
}

/// The playing cover in whatever room it is given. At the edges of the
/// screen it melts into the field at its end.
class _Cover extends StatefulWidget {
  /// The sheet's, which draws it in: between the two ends it is one picture,
  /// only painted smaller. At each size it would be decoded again.
  final Animation<double> rise;
  final bool edge;

  /// Whether a finger moves it to the next track or the one before.
  final bool swipes;
  final DeckSlide slide;

  const _Cover({
    required this.rise,
    required this.edge,
    required this.swipes,
    required this.slide,
  });

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  /// Its side under no sheet, once seen.
  double? _open;

  Widget _deck(double side) => TrackDeck(
    swipes: widget.swipes,
    gives: widget.slide,
    builder: (context, track, _) => ClipRect(
      // The whole square, whatever part of it shows.
      child: FittedBox(
        fit: BoxFit.cover,
        child: TrackCover.playing(track: track, size: side, radius: 0),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final _Cover(:rise, :edge) = widget;
    // The same one in every frame, or both its covers would build again.
    Widget? deck;
    double? made;
    final ground = FlumaelTokens.of(context).ground;
    Color veil(double alpha) => ground.withValues(alpha: alpha);
    return LayoutBuilder(
      builder: (context, c) {
        final now = math.max(c.maxWidth, c.maxHeight);
        if (rise.isDismissed) _open = now;
        final side = rise.isDismissed || rise.isCompleted
            ? now
            : _open ?? MediaQuery.sizeOf(context).shortestSide;
        if (side != made) deck = _deck(made = side);
        final e = rise.value;
        final open = edge ? 0.0 : FlumaelShape.cover;
        final small = artworkBorderRadius(_Header.cover);
        final radius = open + (small - open) * e;
        final melt = edge ? (1 - e * 2).clamp(0.0, 1.0) : 0.0;
        final picture = ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(clipper: _ShortOf(edge ? 2 * (1 - e) : 0), child: deck),
              if (edge)
                // The finger's place is the cover under it.
                IgnorePointer(
                  child: Opacity(
                    opacity: melt,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            veil(0),
                            veil(0.16),
                            veil(0.5),
                            veil(0.84),
                            veil(1),
                          ],
                          stops: CoverMelt.stops,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        return CoverSpot(radius: radius, melt: melt, child: picture);
      },
    );
  }
}

/// All but the last [end] pixels. The cover stops under the veil: were they
/// to end together, on part of a pixel, a line of it would show there.
class _ShortOf extends CustomClipper<Rect> {
  final double end;

  const _ShortOf(this.end);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, math.max(0, size.height - end));

  @override
  bool shouldReclip(_ShortOf old) => old.end != end;
}

/// The way out and the track's menu, over the cover.
class _Bar extends StatelessWidget {
  final VoidCallback onClose;
  final bool volume;

  const _Bar({required this.onClose, required this.volume});

  @override
  Widget build(BuildContext context) => Padding(
    // As far from the top as from the sides.
    padding: const EdgeInsets.all(_inset - _glyph),
    child: Row(
      spacing: FlumaelTokens.inlineGap,
      children: [
        FlumaelIconButton(
          icon: AppIcons.keyboard_arrow_down,
          size: FlumaelTokens.controlL,
          iconSize: 28,
          style: FlumaelButtonStyle.soft,
          tooltip: AppLocalizations.of(context).playerClose,
          onTap: onClose,
        ),
        Expanded(
          child: AirPlayOutput.isSupported
              ? const Align(
                  alignment: Alignment.centerRight,
                  child: AirPlayButton(overCover: true),
                )
              : const SizedBox.shrink(),
        ),
        if (volume)
          const PlayerVolumeButton(
            size: FlumaelTokens.controlL,
            overCover: true,
          ),
        const PlayingMenu(style: FlumaelButtonStyle.soft),
      ],
    ),
  );
}

/// What stands under the cover: the names and the heart, the bar, the
/// transport.
class _Face extends StatelessWidget {
  final bool tall;
  final bool large;
  final SheetTravel travel;
  final DeckSlide slide;

  const _Face({
    required this.tall,
    required this.large,
    required this.travel,
    required this.slide,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _inset),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TravelStop.open(
                travel,
                TravelEnd.fromNames,
                child: PlayingTitle(
                  size: large ? 36 : 30,
                  artistSize: large ? 19 : 16,
                  slide: slide,
                ),
              ),
            ),
            const SizedBox(width: FlumaelTokens.inlineGap),
            // The glyph, not its box, stands on the edge.
            OnEdge.glyph(
              size: FlumaelTokens.controlL,
              child: const PlayingHeart(),
            ),
          ],
        ),
        const UnderNames(),
        const SizedBox(height: FlumaelTokens.controlGap),
        const PlayerProgress(),
        const SizedBox(height: FlumaelTokens.itemGap),
        LayoutBuilder(
          builder: (context, c) => PlayerTransport.phone(
            width: c.maxWidth,
            tall: tall,
            travel: travel,
          ),
        ),
      ],
    ),
  );
}

/// The track over the raised sheet: the names beside the cover, which
/// arrives on its own, and what a page still needs of the transport. A tap
/// on the track brings the cover back.
class _Header extends ConsumerWidget {
  final VoidCallback onTap;
  final SheetTravel travel;

  const _Header({required this.onTap, required this.travel});

  static const double cover = 56;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final track = ref.watch(currentTrackProvider.select((s) => s.value));
    return SizedBox(
      height: cover,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _inset),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Row(
            children: [
              Expanded(
                child: TravelStop.open(
                  travel,
                  TravelEnd.toNames,
                  child: Pressable(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.only(left: cover + 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track?.title ??
                                AppLocalizations.of(context).playerNoTrack,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FlumaelTokens.titleL(color: t.ink),
                          ),
                          if ((track?.artist ?? '').isNotEmpty)
                            Text(
                              track!.artist!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FlumaelTokens.meta(color: t.inkMuted),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: FlumaelTokens.inlineGap),
              TravelStop.open(
                travel,
                TravelEnd.toPlay,
                child: const PlayButton.round(),
              ),
              if (ref.watch(roomControlsProvider.select((c) => c.canControl)))
                OnEdge.glyph(
                  size: FlumaelTokens.controlL,
                  child: const SkipButton(next: true),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();

  static const double _height = 4;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 32,
      height: _height,
      decoration: ShapeDecoration(
        color: FlumaelTokens.of(context).inkQuiet,
        shape: const StadiumBorder(),
      ),
    ),
  );
}

/// The raised sheet: the pages' names, the page, and with the queue the two
/// controls that decide its order.
class _Opened extends StatelessWidget {
  final PlayerView view;
  final ValueChanged<PlayerView> onView;
  final double bottom;

  const _Opened({
    required this.view,
    required this.onView,
    required this.bottom,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: 28, bottom: bottom),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _inset),
          child: PlayerPages(view: view, onView: onView, expand: true),
        ),
        const SizedBox(height: FlumaelTokens.controlGap),
        Expanded(
          child: PlayerPanel(
            view: view,
            inset: _inset,
            queueHead: const _QueueOrder(),
          ),
        ),
      ],
    ),
  );
}

/// Shuffle and repeat over the queue. Nothing for a room's guest who may only
/// listen.
class _QueueOrder extends ConsumerWidget {
  const _QueueOrder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(roomControlsProvider.select((c) => c.canControl))) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        _inset,
        0,
        _inset,
        FlumaelTokens.controlGap,
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final worded = _fits(
            context,
            (c.maxWidth - FlumaelTokens.inlineGap) / 2,
          );
          return Row(
            spacing: FlumaelTokens.inlineGap,
            children: [
              Expanded(child: ShuffleButton(worded: worded)),
              Expanded(child: RepeatButton(worded: worded)),
            ],
          );
        },
      ),
    );
  }

  /// Whether either is wide and tall enough for all it may say: never one with
  /// words beside one without, nor words that go as the mode changes.
  static bool _fits(BuildContext context, double width) {
    final l10n = AppLocalizations.of(context);
    final style = ControlSize.m.label(Colors.transparent);
    final line = MediaQuery.textScalerOf(
      context,
    ).scale(style.fontSize! * (style.height ?? 1.4));
    return line <= FlumaelTokens.controlM - 8 &&
        [
          l10n.commonShuffle,
          for (final mode in TrackRepeatMode.values)
            RepeatButton.wordOf(l10n, mode),
        ].every(
          (word) => FlumaelButton.widthOf(context, word, icon: true) <= width,
        );
  }
}

/// The playing track's lyrics, parsed once.
final _lyricsProvider = Provider.autoDispose<LyricsDocument>(
  (ref) => parseLyrics(
    ref.watch(currentTrackProvider.select((s) => s.value?.lyrics)),
  ),
);

/// What the sheet's edge says, and the page it opens: the line being sung;
/// else what plays next.
final _edgeProvider =
    Provider.autoDispose<({PlayerView page, String? line, String? next})>((
      ref,
    ) {
      final lyrics = ref.watch(_lyricsProvider);
      if (lyrics.isSynced) {
        final shift = ref.watch(lyricShiftProvider) ?? Duration.zero;
        final line = ref.watch(
          playerPositionProvider.select((p) {
            final at = (p.value ?? Duration.zero) - shift;
            String? sung;
            for (final l in lyrics.lines) {
              if (l.startTime > at) break;
              if (l.text.trim().isNotEmpty) sung = l.text;
            }
            return sung;
          }),
        );
        if (line != null) {
          return (page: PlayerView.lyrics, line: line, next: null);
        }
      }
      final index = ref.watch(
        playerControllerProvider.select((s) => s.value?.queueIndex ?? 0),
      );
      final next = ref.watch(
        playerQueueProvider.select(
          (q) => q.value?.elementAtOrNull(index + 1)?.title,
        ),
      );
      return (
        page: next == null && !lyrics.isEmpty
            ? PlayerView.lyrics
            : PlayerView.queue,
        line: null,
        next: next,
      );
    });

/// The edge of the sheet under the cover.
class _Edge extends ConsumerWidget {
  final ValueChanged<PlayerView> onPage;

  /// All that shows of the sheet, down to the window's edge: the whole of it
  /// answers.
  final double room;

  const _Edge({required this.onPage, required this.room});

  static const double handleTop = 12;
  static const double height = 64;

  /// How far below its place the next line starts, and above it the last one
  /// ends.
  static const double _rises = 12;

  /// How large the text of a line that takes two may be, for both to fit.
  static const double _twoLines = 1.1;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = FlumaelTokens.of(context);
    final edge = ref.watch(_edgeProvider);
    final next = edge.next;
    final text =
        edge.line ??
        (next == null ? l10n.playerPages : l10n.playerNextTrack(next));
    // The song goes on: its lines rise, as they do on their page.
    final rises = edge.line != null && !FlumaelMotion.reduced(context);
    final key = ValueKey(text);
    return Pressable(
      onTap: () => onPage(edge.page),
      semanticLabel: l10n.playerPages,
      shape: const ControlShape.corners(
        BorderRadius.vertical(top: Radius.circular(FlumaelShape.xl)),
      ),
      overlayColor: t.ink,
      child: SizedBox(
        height: room,
        child: Padding(
          padding: EdgeInsets.fromLTRB(_inset, 20, _inset, room - height),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: AnimatedSwitcher(
              duration: FlumaelMotion.swap(context, FlumaelMotion.section),
              switchInCurve: TrackFade.wordsIn,
              switchOutCurve: TrackFade.wordsOut,
              transitionBuilder: (child, animation) => AnimatedBuilder(
                animation: animation,
                builder: (context, child) => Transform.translate(
                  offset: Offset(
                    0,
                    rises
                        ? (child!.key == key ? 1 : -1) *
                              _rises *
                              (1 - animation.value)
                        : 0,
                  ),
                  child: Opacity(opacity: animation.value, child: child),
                ),
                child: child,
              ),
              child: Center(
                key: key,
                child: LayoutBuilder(
                  builder: (context, c) {
                    final style = FlumaelTokens.titleM(color: t.ink);
                    final long =
                        edge.line != null &&
                        TitleText.widthOf(context, text, style) > c.maxWidth;
                    return Text(
                      text,
                      maxLines: long ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      textScaler: long
                          ? MediaQuery.textScalerOf(
                              context,
                            ).clamp(maxScaleFactor: _twoLines)
                          : null,
                      style: long ? FlumaelTokens.titleS(color: t.ink) : style,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
