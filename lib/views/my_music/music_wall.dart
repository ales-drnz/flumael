import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/my_music/companions.dart';
import 'package:flumael/views/my_music/my_music_store.dart';
import 'package:flumael/views/my_music/wall_brick.dart';
import 'package:flumael/views/my_music/wall_plan.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Everything in the library as one wall, a sliver.
///
/// A change lays the wall out once, in its new order; what is seen moving is
/// painted, from where each brick was to where it is ([WallPlan]). One
/// controller runs it for the whole wall, and only the bricks near the window
/// exist.
class MusicWall extends ConsumerStatefulWidget {
  final List<MediaEntity> pieces;

  /// The piece that is open, and what goes with it.
  final String? open;
  final List<MediaEntity> companions;
  final ValueChanged<String?> onOpen;
  final AddPiece onCompanion;
  final ValueChanged<List<String>> onOrder;
  final VoidCallback onAdd;

  const MusicWall({
    super.key,
    required this.pieces,
    required this.open,
    required this.companions,
    required this.onOpen,
    required this.onCompanion,
    required this.onOrder,
    required this.onAdd,
  });

  @override
  ConsumerState<MusicWall> createState() => MusicWallState();
}

class _Leaving {
  final MediaEntity piece;
  final List<MediaEntity> items;

  /// The new one opens on the same line, over it.
  final bool under;

  const _Leaving(this.piece, this.items, {required this.under});
}

class MusicWallState extends ConsumerState<MusicWall>
    with SingleTickerProviderStateMixin
    implements BrickCarrier {
  final GlobalKey _wall = GlobalKey();
  late final AnimationController _run =
      AnimationController.unbounded(vsync: this, value: 1)
        ..addListener(_following)
        ..addStatusListener(_ended);

  double _width = 0;
  WallPlan _plan = const WallPlan(count: 0, columns: 1, width: 0);
  late List<String> _order = [for (final p in widget.pieces) p.id];

  /// Where the bricks were when the last change came. One that goes to the
  /// next line leaves this one at its end ([_out]) and comes in at the start
  /// of the other: nothing crosses the wall.
  final Map<String, Rect> _from = {};
  final Map<String, (Rect, double)> _out = {};
  final Set<String> _fades = {};
  final Set<String> _lands = {};
  final Map<String, Rect> _expected = {};
  Rect _plusFrom = Rect.zero;
  double _heightFrom = 0;
  _Leaving? _leaving;
  (MediaEntity, Rect)? _song;

  /// How far the panel was out when the last change came.
  double _shownFrom = 1;
  double get _shown => lerpDouble(_shownFrom, 1, _t)!.clamp(0, 1);

  String? _held;
  Offset _grab = Offset.zero;
  final ValueNotifier<Offset> _hand = ValueNotifier(Offset.zero);
  EdgeDraggingAutoScroller? _edge;
  Offset _lastGlobal = Offset.zero;

  Widget? _built;
  int _band = 0;

  /// How much of a place a brick covers as it leaves a line or comes to one.
  static const double _step = 0.45;

  /// Tells the wall that [id] is about to come from [global] on screen, and
  /// that what is under the finger must not move.
  void expect(String id, Rect global) {
    final box = _wall.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    _expected[id] = box.globalToLocal(global.topLeft) & global.size;
  }

  /// A song goes into the brick of the songs, from [global] on screen.
  void landSong(MediaEntity song, Rect global) {
    final box = _wall.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || FlumaelMotion.reduced(context)) return;
    final from = box.globalToLocal(global.topLeft) & global.size;
    setState(() {
      _shownFrom = _shown;
      _change([..._order], widget.open);
      _song = (song, from);
    });
  }

  double get _t => _run.value;

  Rect _rectOf(String id) {
    if (id == _held) {
      final side = _plan.side;
      return Rect.fromCenter(
        center: _hand.value - _grab,
        width: side,
        height: side,
      );
    }
    final to = _plan.rectOf(_order.indexOf(id));
    final from = _from[id];
    return from == null ? to : Rect.lerp(from, to, _t)!;
  }

  WallPlan _planFor(List<String> order, String? open, {int? columns}) {
    final at = open == null ? -1 : order.indexOf(open);
    return WallPlan(
      count: order.length,
      columns:
          columns ?? WallPlan.columnsFor(order.length, _width, open: at >= 0),
      width: _width,
      open: at < 0 ? null : at,
      panel: _heightOf(open),
    );
  }

  double _heightOf(String? open) => CompanionPanel.heightFor(
    _width,
    MediaQuery.textScalerOf(context),
    songs: open == songsBrick.id ? ref.read(mySongsProvider).length : null,
  );

  /// Brings what opened clear of the dock, its own line still in sight.
  void _reveal() {
    if (!mounted || widget.open == null) return;
    final wall = context.findRenderObject();
    final at = _order.indexOf(widget.open!);
    if (wall == null || at < 0) return;
    final position = Scrollable.of(context).position;
    final top = RenderAbstractViewport.of(
      wall,
    ).getOffsetToReveal(wall, 0).offset;
    final line = _plan.rectOf(at);
    final end = line.bottom + WallPlan.gap + _heightOf(widget.open) + 16;
    final bar = MediaQuery.paddingOf(context);
    final to = math.min(
      top + end + bar.bottom - position.viewportDimension,
      top + line.top - bar.top - 16,
    );
    if (to <= position.pixels) return;
    _follow = (position, position.pixels, to);
    if (!_run.isAnimating) {
      _following();
      _follow = null;
    }
  }

  /// The page goes down as the wall grows, no further than it has grown, until
  /// a finger takes it.
  (ScrollPosition, double, double)? _follow;

  void _following() {
    if (_follow case (final position, final from, final to)?) {
      if (position.isScrollingNotifier.value) {
        _follow = null;
      } else {
        position.jumpTo(
          lerpDouble(from, to, _t)!.clamp(from, position.maxScrollExtent),
        );
      }
    }
  }

  /// Moves the wall from what is seen now to [order].
  void _change(List<String> order, String? open, {(String, Rect)? landed}) {
    final landing = landed?.$1;
    final before = _plan;
    final rows = {for (final (i, id) in _order.indexed) id: before.rowOf(i)};
    final now = {
      for (final id in _order) id: _rectOf(id),
      ?landing: ?landed?.$2,
    };
    final plus = Rect.lerp(_plusFrom, before.plus, _t)!;
    final height = lerpDouble(_heightFrom, before.height, _t)!;
    // The columns stay while pieces are being added by hand.
    final adding = order.any(_expected.containsKey);
    _plan = _planFor(order, open, columns: adding ? before.columns : null);
    final old = {..._order};
    _order = order;
    _from.clear();
    _out.clear();
    _fades.clear();
    _lands.clear();
    // Added from under the wall: the page goes along with what it grows by.
    var shift = 0.0;
    if (adding && widget.open == null) {
      shift = _plan.height - before.height;
      if (shift != 0) Scrollable.of(context).position.correctBy(shift);
    }
    final step = _plan.side + WallPlan.gap;
    for (final (i, id) in order.indexed) {
      final to = _plan.rectOf(i);
      if (!old.contains(id)) {
        if (_expected.remove(id) case final from?) {
          _from[id] = from.translate(0, shift);
          _lands.add(id);
        } else {
          _from[id] = Rect.fromCenter(
            center: to.center,
            width: to.width * .8,
            height: to.height * .8,
          );
          _fades.add(id);
        }
        continue;
      }
      final was = now[id]!.translate(0, shift);
      final row = _plan.rowOf(i);
      if (id != landing &&
          id != _held &&
          before.columns == _plan.columns &&
          rows[id] != row) {
        final way = row > rows[id]! ? 1.0 : -1.0;
        _out[id] = (was, way);
        _from[id] = to.translate(-way * step * _step, 0);
        _fades.add(id);
      } else if (was != to) {
        _from[id] = was;
      }
      if (id == landing) _lands.add(id);
    }
    _plusFrom = plus.translate(0, shift);
    // On another line it is another plus.
    if (before.columns == _plan.columns &&
        before.rowOf(before.count) != _plan.rowOf(_plan.count)) {
      _plusFrom = _plan.plus;
    }
    _heightFrom = shift == 0 ? height : _plan.height;
    if (FlumaelMotion.reduced(context)) {
      _run.value = 1;
      _from.clear();
      _out.clear();
      _fades.clear();
      _lands.clear();
      _leaving = null;
    } else {
      _run.value = 0;
      _run.animateWith(ArrivingSpring(FlumaelSprings.calm, still: 0.002));
    }
  }

  void _ended(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    if (_follow != null) {
      // Once the wall has all its height.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _following();
        _follow = null;
      });
    }
    setState(() {
      _from.clear();
      _out.clear();
      _fades.clear();
      _lands.clear();
      _plusFrom = _plan.plus;
      _heightFrom = _plan.height;
      _leaving = null;
      _song = null;
    });
  }

  @override
  void didUpdateWidget(MusicWall oldWidget) {
    super.didUpdateWidget(oldWidget);
    final order = [for (final p in widget.pieces) p.id];
    final same =
        order.length == _order.length &&
        order.indexed.every((e) => _order[e.$1] == e.$2);
    if (same && oldWidget.open == widget.open) return;
    _shownFrom = oldWidget.open == widget.open ? _shown : 0;
    if (oldWidget.open != widget.open) {
      final piece = oldWidget.pieces
          .where((p) => p.id == oldWidget.open)
          .firstOrNull;
      _leaving = piece == null || !order.contains(piece.id)
          ? null
          : _Leaving(
              piece,
              oldWidget.companions,
              under:
                  widget.open != null &&
                  _plan.rowOf(_order.indexOf(piece.id)) ==
                      _plan.rowOf(_order.indexOf(widget.open!)),
            );
    }
    if (_width > 0) {
      _change(order, widget.open);
      if (oldWidget.open != widget.open && widget.open != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
      }
    } else {
      _order = order;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The text may have another size.
    if (_width > 0) _rest();
  }

  void _rest() {
    _plan = _planFor(_order, widget.open);
    _plusFrom = _plan.plus;
    _heightFrom = _plan.height;
  }

  // Moved by hand

  Offset _local(Offset global) =>
      (_wall.currentContext!.findRenderObject()! as RenderBox).globalToLocal(
        global,
      );

  @override
  void lift(String id, Offset global) {
    final at = _local(global);
    setState(() {
      _grab = at - _rectOf(id).center;
      _hand.value = at;
      _held = id;
      _lastGlobal = global;
      _edge = EdgeDraggingAutoScroller(
        Scrollable.of(context),
        velocityScalar: 30,
        onScrollViewScrolled: () => carry(_lastGlobal),
      );
    });
  }

  @override
  void carry(Offset global) {
    final id = _held;
    if (id == null) return;
    _lastGlobal = global;
    _hand.value = _local(global);
    final side = _plan.side;
    _edge?.startAutoScrollIfNecessary(
      Rect.fromCenter(center: global, width: side * .6, height: side * .6),
    );
    final to = _plan.nearest(_hand.value - _grab);
    final at = _order.indexOf(id);
    if (to == at) return;
    _shownFrom = _shown;
    setState(
      () => _change(
        [..._order]
          ..removeAt(at)
          ..insert(to, id),
        widget.open,
      ),
    );
  }

  @override
  void drop() {
    final id = _held;
    if (id == null) return;
    _edge?.stopAutoScroll();
    final at = _rectOf(id);
    setState(() {
      _held = null;
      _shownFrom = _shown;
      _change([..._order], widget.open, landed: (id, at));
    });
    widget.onOrder(_order);
  }

  @override
  void dispose() {
    _edge?.stopAutoScroll();
    _run.dispose();
    _hand.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _built = null;
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
      sliver: SliverLayoutBuilder(
        builder: (context, c) {
          if (c.crossAxisExtent != _width) {
            _width = c.crossAxisExtent;
            _rest();
            _built = null;
          }
          final band = c.scrollOffset ~/ 160;
          if (_built == null || band != _band) {
            _band = band;
            _built = _content(
              band * 160.0 - 320,
              (band + 1) * 160.0 + c.viewportMainAxisExtent + 320,
            );
          }
          return _built!;
        },
      ),
    );
  }

  Widget _content(double top, double bottom) {
    bool near(Rect r) => r.bottom > top && r.top < bottom;
    final by = {for (final p in widget.pieces) p.id: p};
    final still = <Widget>[];
    final over = <Widget>[];
    for (final (i, id) in _order.indexed) {
      final to = _plan.rectOf(i);
      final from = _from[id];
      final piece = by[id];
      if (piece == null) continue;
      if (_out[id] case (final was, final way) when near(was)) {
        still.add(_leavingLine(piece, was, way));
      }
      if (id != _held && !near(to) && (from == null || !near(from))) continue;
      final last = id == _held || _lands.contains(id);
      (last ? over : still).add(_brick(piece, to));
    }
    return SliverToBoxAdapter(
      child: AnimatedBuilder(
        animation: _run,
        builder: (context, child) => SizedBox(
          height: math.max(0, lerpDouble(_heightFrom, _plan.height, _t)!),
          child: child,
        ),
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minHeight: _plan.height,
          maxHeight: _plan.height,
          child: Stack(
            key: _wall,
            clipBehavior: Clip.none,
            children: [
              if (_leaving case final gone?)
                Positioned.fill(
                  key: ValueKey('panel ${gone.piece.id}'),
                  child: _panel(gone.piece, gone.items, gone: true),
                ),
              if (widget.open != null && by[widget.open] != null)
                Positioned.fill(
                  key: ValueKey('panel ${widget.open}'),
                  child: _panel(by[widget.open]!, widget.companions),
                ),
              Positioned.fill(
                key: const ValueKey('plus'),
                child: AnimatedBuilder(
                  animation: _run,
                  builder: (context, child) {
                    final r = Rect.lerp(_plusFrom, _plan.plus, _t)!;
                    return Padding(
                      padding: EdgeInsets.only(
                        left: math.max(0, r.left),
                        top: math.max(0, r.top),
                        bottom: math.max(0, _plan.height - r.bottom),
                      ),
                      child: child,
                    );
                  },
                  child: WallPlus(onTap: widget.onAdd),
                ),
              ),
              if (_held case final id?)
                Positioned.fromRect(
                  key: const ValueKey('place'),
                  rect: _plan.rectOf(_order.indexOf(id)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: FlumaelTokens.of(context).surfaceContainer,
                      borderRadius: BorderRadius.circular(
                        WallPlan.cornerOf(_plan.side),
                      ),
                    ),
                  ),
                ),
              ...still,
              ...over,
              if (_song case (final song, final from))
                _songOnItsWay(song, from),
            ],
          ),
        ),
      ),
    );
  }

  Widget _songOnItsWay(MediaEntity song, Rect from) {
    final brick = _plan.rectOf(_order.indexOf(songsBrick.id));
    final albums = {
      for (final s in ref.read(mySongsProvider)) s.albumId ?? s.id,
    };
    final to = WallBrickFace.firstSong(
      brick.width,
      albums.length,
      MediaQuery.textScalerOf(context),
    ).shift(brick.topLeft);
    return Positioned.fromRect(
      key: const ValueKey('song'),
      rect: from,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _run,
          builder: (context, child) {
            final r = Rect.lerp(from, to, _t)!;
            return Transform(
              transform:
                  Matrix4.translationValues(
                    r.left - from.left,
                    r.top - from.top,
                    0,
                  )..scaleByDouble(
                    r.width / from.width,
                    r.width / from.width,
                    1,
                    1,
                  ),
              child: child,
            );
          },
          child: CommonImage(
            artwork: song.toArtworkRef(ref.watch(currentServerIdProvider)),
            placeholderIcon: AppIcons.music_note,
            width: from.width,
            height: from.width,
            disableFade: true,
          ),
        ),
      ),
    );
  }

  /// A brick that goes to another line, as it leaves this one.
  Widget _leavingLine(MediaEntity piece, Rect was, double way) => Positioned(
    key: ValueKey('out ${piece.id}'),
    left: was.left,
    top: was.top,
    width: was.width,
    height: was.height,
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: _run,
        builder: (context, child) => Transform.translate(
          offset: Offset(way * was.width * _step * _t, 0),
          child: Opacity(opacity: (1 - _t * 1.6).clamp(0, 1), child: child),
        ),
        child: WallBrickFace(piece: piece, side: was.width),
      ),
    ),
  );

  Widget _brick(MediaEntity piece, Rect to) {
    final id = piece.id;
    final held = id == _held;
    final surface = FlumaelTokens.of(context).ground;
    return Positioned.fromRect(
      key: ValueKey(id),
      rect: to,
      child: AnimatedBuilder(
        animation: Listenable.merge([_run, _hand]),
        builder: (context, child) {
          final r = _rectOf(id);
          return Transform(
            transform: Matrix4.translationValues(
              r.left - to.left,
              r.top - to.top,
              0,
            )..scaleByDouble(r.width / to.width, r.width / to.width, 1, 1),
            child: Opacity(
              opacity: _fades.contains(id) ? ((_t - .15) / .7).clamp(0, 1) : 1,
              child: child,
            ),
          );
        },
        // Held, it stands over the others on a line of the page's own colour.
        child: SpringTo.number(
          value: held ? 1 : 0,
          spring: FlumaelSprings.calm,
          builder: (context, v, child) => Transform.scale(
            scale: 1 + .06 * v,
            child: CustomPaint(
              painter: v < .01
                  ? null
                  : _Ring(surface, 6 * v, WallPlan.cornerOf(to.width)),
              child: child,
            ),
          ),
          child: RepaintBoundary(
            child: WallBrick(
              piece: piece,
              side: to.width,
              open: id == widget.open,
              onOpen: () => widget.onOpen(id),
              onFirst: () => widget.onOrder([
                id,
                for (final o in _order)
                  if (o != id) o,
              ]),
              carrier: this,
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(
    MediaEntity piece,
    List<MediaEntity> items, {
    bool gone = false,
  }) {
    final height = _heightOf(piece.id);
    final swap = _leaving?.under ?? false;
    // How far it is out, and how much of it is seen.
    double shown() => swap
        ? 1
        : gone
        ? (1 - _t * 1.3).clamp(0, 1)
        : _shown;
    double seen() => !swap
        ? 1
        : gone
        ? (2 - 2 * _t).clamp(0, 1)
        : _t.clamp(0, 1);
    return CoverScope.surface(
      // The songs have no cover of their own, and no colour.
      artwork: piece.id == songsBrick.id
          ? null
          : piece.toArtworkRef(ref.watch(currentServerIdProvider)),
      child: AnimatedBuilder(
        animation: Listenable.merge([_run, _hand]),
        builder: (context, child) {
          final tab = _order.contains(piece.id) ? _rectOf(piece.id) : Rect.zero;
          final v = shown();
          final top = tab.bottom + WallPlan.gap;
          final shape = _PanelShape(tab: tab, top: top, height: height * v);
          return IgnorePointer(
            ignoring: gone,
            child: Opacity(
              opacity: seen() * (v < .02 ? 0 : 1),
              child: CustomPaint(
                painter: _PanelPainter(shape, FlumaelTokens.of(context).ground),
                child: ClipPath(
                  clipper: _PanelClip(shape),
                  child: Transform.translate(
                    offset: Offset(0, top),
                    child: Align(
                      alignment: Alignment.topLeft,
                      heightFactor: 1,
                      child: Opacity(
                        opacity: ((v - .35) / .65).clamp(0, 1),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        child: SizedBox(
          width: _width,
          height: height,
          child: CompanionPanel(
            piece: piece,
            items: items,
            onAdd: widget.onCompanion,
            onClose: () => widget.onOpen(null),
          ),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  final Color color;
  final double width;
  final double corner;

  const _Ring(this.color, this.width, this.corner);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(corner),
    ).inflate(width),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_Ring old) =>
      old.color != color || old.width != width || old.corner != corner;
}

/// The panel and the place of its piece, one shape: the piece stands on a tab
/// of it.
class _PanelShape {
  final Rect tab;
  final double top;
  final double height;

  _PanelShape({required this.tab, required this.top, required this.height});

  (Size, Path)? _made;

  /// The fill and the cut ask for the same one in each frame.
  Path path(Size size) {
    final made = _made;
    if (made != null && made.$1 == size) return made.$2;
    final path = _outline(size);
    _made = (size, path);
    return path;
  }

  Path _outline(Size size) {
    final body = Rect.fromLTWH(0, top, size.width, height);
    final r = math.min(FlumaelShape.pane, height / 2);
    final corner = Radius.circular(WallPlan.cornerOf(tab.width));
    var path = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(body, Radius.circular(r))),
      Path()..addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(tab.left, tab.top, tab.right, top + r),
          topLeft: corner,
          topRight: corner,
        ),
      ),
    );
    // The two inner corners, as round as the gap is deep.
    const g = WallPlan.gap;
    for (final (x, way) in [(tab.left, -1.0), (tab.right, 1.0)]) {
      final far = x + way * g;
      if (far < r || far > size.width - r) continue;
      path = Path.combine(
        PathOperation.union,
        path,
        Path.combine(
          PathOperation.difference,
          Path()..addRect(
            Rect.fromPoints(Offset(x, top - g), Offset(far, top + 1)),
          ),
          Path()
            ..addOval(Rect.fromCircle(center: Offset(far, top - g), radius: g)),
        ),
      );
    }
    return path;
  }

  @override
  bool operator ==(Object other) =>
      other is _PanelShape &&
      other.tab == tab &&
      other.top == top &&
      other.height == height;

  @override
  int get hashCode => Object.hash(tab, top, height);
}

class _PanelPainter extends CustomPainter {
  final _PanelShape shape;
  final Color color;

  const _PanelPainter(this.shape, this.color);

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawPath(shape.path(size), Paint()..color = color);

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_PanelPainter old) =>
      old.shape != shape || old.color != color;
}

class _PanelClip extends CustomClipper<Path> {
  final _PanelShape shape;

  const _PanelClip(this.shape);

  @override
  Path getClip(Size size) => shape.path(size);

  @override
  bool shouldReclip(_PanelClip old) => old.shape != shape;
}
