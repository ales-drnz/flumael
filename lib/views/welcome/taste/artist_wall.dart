import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/sheets/cover_wall.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Who stands on the wall and where; it outlives the wall, for the way back.
class ArtistPlaces {
  final List<MediaEntity> all;

  /// By place: the one whose near ones it belongs to.
  final Map<int, String> _near = {};

  /// How early each was asked for: the first are the likeliest to be liked.
  final Map<String, int> _order;

  ArtistPlaces(List<MediaEntity> first)
    : all = [...first],
      _order = {for (final (i, a) in first.indexed) a.id: i};

  Set<String> get ids => {for (final a in all) a.id};

  /// [artist], who was looked for, in the first place that [kept] leaves;
  /// who stood there goes to the end.
  void bring(MediaEntity artist, bool Function(MediaEntity) kept) {
    if (ids.contains(artist.id)) return;
    final at = all.indexWhere((a) => !kept(a));
    if (at < 0) return all.add(artist);
    all.add(all[at]);
    all[at] = artist;
    _near.remove(at);
    _order[artist.id] = 0;
  }
}

/// Artists as a honeycomb of portraits, each with six round it. Pressing one
/// chooses it, and whoever goes with it comes out from behind it into the
/// places round it. Nothing else moves: not the one pressed, nor one already
/// chosen. Who stood there goes to the end of the wall.
class ArtistWall extends StatefulWidget {
  final ArtistPlaces places;
  final bool Function(MediaEntity artist) chosen;

  /// Turns the choice, and answers whether it is one now.
  final bool Function(MediaEntity artist) onTap;
  final Future<List<MediaEntity>> Function(MediaEntity artist, int count) near;

  const ArtistWall({
    super.key,
    required this.places,
    required this.chosen,
    required this.onTap,
    required this.near,
  });

  @override
  State<ArtistWall> createState() => _ArtistWallState();
}

class _ArtistWallState extends State<ArtistWall> {
  static const double _wide = 720;

  /// Places taken from another chosen one's circle only while there are not
  /// this many others.
  static const int _few = 2;

  /// How many come out at once: of the six round one, two stay.
  static const int _most = 4;

  late _Comb _comb;

  /// The last ones that came, by place.
  final Map<int, _Coming> _coming = {};

  /// Painted last, over whoever comes out from behind it.
  int? _front;

  List<MediaEntity> get _all => widget.places.all;

  Future<void> _press(int i) async {
    final artist = _all[i];
    final on = widget.onTap(artist);
    setState(() => _front = i);
    if (!on) return;
    final round = _comb.round(i).where((p) => p < _all.length).toList();
    final found = await widget.near(artist, round.length);
    // It may be gone from there, or let go again.
    if (!mounted || found.isEmpty || !widget.chosen(artist)) return;
    final free = [
      for (final p in round)
        if (!widget.chosen(_all[p])) p,
    ];
    bool others(int p) {
      final owner = widget.places._near[p];
      return owner != null &&
          owner != artist.id &&
          _all.any((a) => a.id == owner && widget.chosen(a));
    }

    final own = [
      for (final p in free)
        if (!others(p)) p,
    ];
    int order(int p) => widget.places._order[_all[p].id] ?? 0;
    final spots = [...own.length >= _few ? own : free]
      ..sort((a, b) => order(b).compareTo(order(a)));
    spots
      ..length = math.min(spots.length, _most)
      ..sort((a, b) => round.indexOf(a).compareTo(round.indexOf(b)));
    setState(() {
      for (final (k, p) in spots.indexed) {
        if (k >= found.length) break;
        final before = _all[p];
        _all[p] = found[k];
        _all.add(before);
        widget.places._order[found[k].id] = k;
        widget.places._near[p] = artist.id;
        _coming[p] = _Coming(before, _comb.at(i) - _comb.at(p), k);
      }
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final scaler = MediaQuery.textScalerOf(context);
      final comb = _comb = _Comb.of(
        c.maxWidth,
        wide: c.maxWidth >= _wide,
        scaler: scaler,
        count: _all.length,
      );
      final front = _front;
      return SizedBox(
        width: c.maxWidth,
        height: comb.heightFor(_all.length),
        child: Stack(
          children: [
            for (final i in [
              for (var i = 0; i < _all.length; i++)
                if (i != front) i,
              if (front != null && front < _all.length) front,
            ])
              Positioned.fromRect(
                key: ValueKey(i),
                rect: comb.rect(i),
                child: _Portrait(
                  artist: _all[i],
                  coming: _coming[i],
                  comb: comb,
                  chosen: widget.chosen(_all[i]),
                  onTap: () => unawaited(_press(i)),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// Who left a place as another came into it, from where, and after how many.
class _Coming {
  final MediaEntity before;
  final Offset from;
  final int order;

  const _Coming(this.before, this.from, this.order);
}

/// The honeycomb: rows of [columns] and of one less, each in the gaps of the
/// one before.
class _Comb {
  final int columns;
  final double width;
  final double side;
  final Size pitch;
  final double text;

  const _Comb(this.columns, this.width, this.side, this.pitch, this.text);

  factory _Comb.of(
    double width, {
    required bool wide,
    required TextScaler scaler,
    required int count,
  }) {
    final scale = scaler.scale(14) / 14;
    final least = (wide ? 144.0 : 112.0) * math.min(math.max(1, scale), 1.5);
    final columns = (width / least).floor().clamp(2, 8);
    final step = math.min(width / columns, wide ? 156.0 : 190.0);
    final side = step - (wide ? 36 : 22);
    final text = nameGap + (scaler.scale(14) * 1.4).ceilToDouble() + 1;
    // Fewer than a row stand in its middle.
    return _Comb(
      math.min(columns, math.max(1, count)),
      width,
      side,
      Size(step, side + text + 20),
      text,
    );
  }

  static const double nameGap = 8;

  (int, int) _cell(int i) {
    final pair = 2 * columns - 1;
    final row = i ~/ pair * 2;
    final at = i % pair;
    return at < columns ? (row, at) : (row + 1, at - columns);
  }

  int? _index(int row, int column) {
    final wide = row.isEven;
    if (row < 0 || column < 0 || column >= (wide ? columns : columns - 1)) {
      return null;
    }
    return row ~/ 2 * (2 * columns - 1) + (wide ? 0 : columns) + column;
  }

  /// The middle of a portrait.
  Offset at(int i) {
    final (row, column) = _cell(i);
    final left = (width - columns * pitch.width) / 2;
    return Offset(
      left + (column + (row.isEven ? 0.5 : 1)) * pitch.width,
      row * pitch.height + side / 2,
    );
  }

  Rect rect(int i) => Rect.fromLTWH(
    at(i).dx - pitch.width / 2,
    at(i).dy - side / 2,
    pitch.width,
    side + text,
  );

  /// The places round one, clockwise from the one over it at the left.
  List<int> round(int i) {
    final (row, column) = _cell(i);
    final left = row.isEven ? column - 1 : column;
    return [
      _index(row - 1, left),
      _index(row - 1, left + 1),
      _index(row, column + 1),
      _index(row + 1, left + 1),
      _index(row + 1, left),
      _index(row, column - 1),
    ].nonNulls.toList();
  }

  double heightFor(int count) =>
      count == 0 ? 0 : _cell(count - 1).$1 * pitch.height + side + text;
}

class _Portrait extends StatefulWidget {
  final MediaEntity artist;
  final _Coming? coming;
  final _Comb comb;
  final bool chosen;
  final VoidCallback onTap;

  const _Portrait({
    required this.artist,
    required this.coming,
    required this.comb,
    required this.chosen,
    required this.onTap,
  });

  @override
  State<_Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<_Portrait>
    with SingleTickerProviderStateMixin {
  static final ArrivingSpring _path = ArrivingSpring(FlumaelSprings.calm);

  /// How much later the next one round comes out.
  static const double _apart = 0.06;

  /// How long the one before takes to go, and a name to come.
  static const double _gone = 0.14;
  static const double _nameAfter = 0.2;

  static const Duration _length = Duration(milliseconds: 1200);

  /// Made by the first change.
  AnimationController? _run;

  @override
  void didUpdateWidget(_Portrait old) {
    super.didUpdateWidget(old);
    if (old.artist.id == widget.artist.id ||
        identical(old.coming, widget.coming)) {
      return;
    }
    if (FlumaelMotion.reduced(context)) {
      _run?.value = 1;
      return;
    }
    (_run ??= AnimationController(
      vsync: this,
      duration: _length,
    )).forward(from: 0);
  }

  @override
  void dispose() {
    _run?.dispose();
    super.dispose();
  }

  Widget _cover(MediaEntity artist, bool active) => SizedBox.square(
    dimension: widget.comb.side,
    child: ChosenCover(
      key: ValueKey(artist.id),
      entity: artist,
      chosen: widget.chosen && artist.id == widget.artist.id,
      markSize: widget.comb.side >= 104 ? 36 : 32,
      active: active,
      whole: widget.coming != null,
    ),
  );

  Widget _name(MediaEntity artist) => Padding(
    padding: const EdgeInsets.fromLTRB(4, _Comb.nameGap, 4, 0),
    child: Text(
      artist.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: FlumaelTokens.text(
        14,
        color: FlumaelTokens.of(context).ink,
        weight: FontWeight.w600,
        height: 1.4,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: widget.onTap,
    toggled: widget.chosen,
    semanticLabel: widget.artist.name,
    pressedScale: FlumaelTokens.pressLarge,
    builder: (context, states) {
      final active = states.hovered || states.pressed;
      final run = _run;
      final coming = widget.coming;
      return AnimatedBuilder(
        animation: run ?? kAlwaysCompleteAnimation,
        builder: (context, _) {
          final moving = run != null && run.isAnimating && coming != null;
          final time = moving
              ? run.value * _length.inMicroseconds / 1e6 - coming.order * _apart
              : double.infinity;
          final v = moving ? _path.x(math.max(0, time)) : 1.0;
          final went = moving ? (time / _gone).clamp(0.0, 1.0) : 1.0;
          double after(double s) =>
              moving ? ((time - s) / 0.15).clamp(0.0, 1.0) : 1.0;
          // One structure, whatever moves: a cover keeps its state.
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              if (moving && went < 1)
                ExcludeSemantics(
                  child: Opacity(
                    opacity: 1 - went,
                    child: Column(
                      children: [
                        Transform.scale(
                          scale: 1 - 0.15 * went,
                          child: _cover(coming.before, false),
                        ),
                        _name(coming.before),
                      ],
                    ),
                  ),
                ),
              Column(
                key: const ValueKey('here'),
                children: [
                  Transform.translate(
                    offset: moving ? coming.from * (1 - v) : Offset.zero,
                    child: Transform.scale(
                      scale: 0.6 + 0.4 * v,
                      // Whole from the start: it was behind the one pressed.
                      child: Opacity(
                        opacity: time >= 0 ? 1 : 0,
                        child: _cover(widget.artist, active),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: after(_nameAfter),
                    child: _name(widget.artist),
                  ),
                ],
              ),
            ],
          );
        },
      );
    },
  );
}
