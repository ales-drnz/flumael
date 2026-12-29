import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Covers that go from one page to the next, over everything: the ones
/// picked to where they stand there, the others into what takes their place.
/// One flight at a time; under reduce motion none.
class PieceFlights extends ChangeNotifier {
  PieceFlights._();

  static final PieceFlights instance = PieceFlights._();

  final Map<String, List<_PieceSpotState>> _spots = {};
  final Set<String> _flying = {};
  OverlayEntry? _entry;

  /// Where what is there becomes something else, and the places that were
  /// there before.
  Rect? _within;
  final Set<_PieceSpotState> _old = {};

  bool isFlying(String id) => _flying.contains(id);

  /// Makes [change] and carries [ids] from the places they had before it.
  ///
  /// With [within], what else is in sight there turns into what comes: a new
  /// one out of the piece it belongs to ([PieceSpot.outOf]), else out of the
  /// old one beside it, else it grows in its place.
  void carry(
    BuildContext context,
    Iterable<String> ids, {
    Rect? within,
    required VoidCallback change,
  }) {
    final overlay = Navigator.of(context, rootNavigator: true).overlay;
    if (_entry != null) _end();
    if (FlumaelMotion.reduced(context) || overlay == null) return change();
    final going = ids.toSet();
    final flights = [
      for (final id in going)
        if (_spots[id]?.lastOrNull case final spot?)
          if (spot.rect case final rect?) _Flight(spot, rect),
    ];
    _within = within;
    _old
      ..clear()
      ..addAll(_spots.values.expand((s) => s));
    final rest = [
      if (within != null)
        for (final MapEntry(:key, :value) in _spots.entries)
          if (!going.contains(key))
            if (value.lastOrNull case final spot? when spot.widget.becomes)
              if (spot.rect case final rect? when within.contains(rect.center))
                _Flight(spot, rect),
    ];
    if (flights.isNotEmpty || rest.isNotEmpty) {
      flights.sort((a, b) {
        final row = a.from.top.compareTo(b.from.top);
        return row != 0 ? row : a.from.left.compareTo(b.from.left);
      });
      _flying.addAll([for (final f in flights.followedBy(rest)) f.id]);
      final entry = _entry = OverlayEntry(
        builder: (_) => IgnorePointer(
          child: ExcludeSemantics(
            child: _Flying(flights: flights, rest: rest, onEnd: _end),
          ),
        ),
      );
      overlay.insert(entry);
      notifyListeners();
    }
    change();
  }

  /// How each new place in sight is come to.
  List<_Turn> _turns(List<_Flight> flights, List<_Flight> rest) {
    final seen = _within;
    if (seen == null) return const [];
    final carried = {for (final f in flights) f.id};
    final left = [
      for (final MapEntry(:key, :value) in _spots.entries)
        if (!carried.contains(key))
          for (final s in value)
            if (!_old.contains(s) && s.widget.becomes)
              if (s.rect case final r? when seen.contains(r.center)) (s, r),
    ];
    final turns = <_Turn>[];
    final opened = <_Flight, int>{};
    left.removeWhere((place) {
      final whose = place.$1.widget.outOf;
      if (whose == null) return false;
      for (final f in [...flights, ...rest]) {
        if (f.id != whose || !seen.contains(f.from.center)) continue;
        final before = opened[f] ?? 0;
        opened[f] = before + 1;
        turns.add(_Turn(f, place.$1, opens: true, after: before * 0.045));
        return true;
      }
      return false;
    });
    // The shortest ways first, one out of one: they make room, and are not
    // seen to cross.
    final free = {
      for (final f in rest)
        if (!opened.containsKey(f)) f,
    };
    final ways = [
      for (final f in free)
        for (final place in left)
          if ((f.from.center - place.$2.center).distance case final far
              when far < place.$2.width * _reach)
            (far, f, place),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, f, place) in ways) {
      if (!free.contains(f) || !left.contains(place)) continue;
      free.remove(f);
      left.remove(place);
      turns.add(_Turn(f, place.$1));
    }
    for (final (i, place) in left.indexed) {
      turns.add(_Turn(null, place.$1, after: 0.06 + math.min(i, 12) * 0.015));
    }
    return turns;
  }

  /// How far one goes to become another, in widths of it.
  static const double _reach = 1.1;

  void _hide(Iterable<String> ids) {
    _flying.addAll(ids);
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  void _end() {
    _entry?.remove();
    _entry = null;
    _flying.clear();
    _old.clear();
    notifyListeners();
  }
}

/// A new place, and what it comes out of: null where it grows by itself.
class _Turn {
  final _Flight? from;
  final _PieceSpotState to;

  /// It was in there all along: it comes out as it is.
  final bool opens;

  /// How many seconds later than the first.
  final double after;

  const _Turn(this.from, this.to, {this.opens = false, this.after = 0});
}

/// A cover on its way, as it was drawn where it left.
class _Flight {
  final String id;
  final MediaEntity? picture;
  final IconData icon;
  final _PieceSpotState origin;
  final Rect from;
  final double corner;

  _Flight(this.origin, this.from)
    : id = origin.widget.id,
      picture = origin.widget.picture,
      icon = origin.widget.icon,
      corner = math.min(origin.widget.corner, from.width / 2);

  /// The newest of the other places it has.
  _PieceSpotState? get to => PieceFlights.instance._spots[id]
      ?.where((s) => s != origin && s.mounted)
      .lastOrNull;
}

/// A place where a piece can stand. While it is on its way there or from
/// there, the place is empty.
class PieceSpot extends StatefulWidget {
  final String id;

  /// Whose cover it is, and what stands in for one.
  final MediaEntity? picture;
  final IconData icon;

  /// The cover's corner here; [round] for who is.
  final double corner;

  static const double round = 1000;

  /// When it is not carried, it turns into what takes its place.
  final bool becomes;

  /// The piece this one belongs to, where that was in sight.
  final String? outOf;

  final Widget child;

  const PieceSpot({
    super.key,
    required this.id,
    this.picture,
    required this.icon,
    required this.corner,
    this.becomes = false,
    this.outOf,
    required this.child,
  });

  @override
  State<PieceSpot> createState() => _PieceSpotState();
}

class _PieceSpotState extends State<PieceSpot> {
  Rect? get rect {
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize
        ? MatrixUtils.transformRect(
            box.getTransformTo(null),
            Offset.zero & box.size,
          )
        : null;
  }

  @override
  void initState() {
    super.initState();
    (PieceFlights.instance._spots[widget.id] ??= []).add(this);
  }

  void _leave(String id) {
    final all = PieceFlights.instance._spots[id];
    all?.remove(this);
    if (all?.isEmpty ?? false) PieceFlights.instance._spots.remove(id);
  }

  @override
  void didUpdateWidget(PieceSpot old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    _leave(old.id);
    (PieceFlights.instance._spots[widget.id] ??= []).add(this);
  }

  @override
  void dispose() {
    _leave(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PieceFlights.instance,
    builder: (context, child) => Opacity(
      opacity: PieceFlights.instance.isFlying(widget.id) ? 0 : 1,
      child: child,
    ),
    child: widget.child,
  );
}

class _Flying extends ConsumerStatefulWidget {
  final List<_Flight> flights;
  final List<_Flight> rest;
  final VoidCallback onEnd;

  const _Flying({
    required this.flights,
    required this.rest,
    required this.onEnd,
  });

  @override
  ConsumerState<_Flying> createState() => _FlyingState();
}

class _FlyingState extends ConsumerState<_Flying>
    with SingleTickerProviderStateMixin {
  static final ArrivingSpring _path = ArrivingSpring(
    FlumaelSprings.calm,
    still: 0.002,
  );

  /// How much later each one leaves, and the last one at most.
  static const double _apart = 0.035;
  static const double _spread = 0.28;

  /// After this the places are not coming.
  static const double _patience = 1.5;

  late final Ticker _ticker;
  double _now = 0;
  double? _start;
  bool _ended = false;

  List<_Turn> _turns = const [];

  double get _step =>
      math.min(_apart, _spread / math.max(1, widget.flights.length));

  /// The last to leave.
  double get _last => math.max(
    widget.flights.length * _step,
    _turns.fold(0, (last, t) => math.max(last, t.after)),
  );

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1e6;
    // What comes next is laid out, and what it reads is there.
    if (_start == null && _now > 0) {
      _turns = PieceFlights.instance._turns(widget.flights, widget.rest);
      if (_turns.isNotEmpty || widget.flights.any((f) => f.to?.rect != null)) {
        _start = _now;
        PieceFlights.instance._hide([for (final t in _turns) t.to.widget.id]);
      }
    }
    final start = _start;
    final over = start == null
        ? _now > _patience
        : _path.isDone(_now - start - _last);
    if (over && !_ended) {
      _ended = true;
      _ticker.stop();
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onEnd();
      });
      return;
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  double _since(double after) =>
      _start == null ? 0 : math.max(0, _now - _start! - after);

  Widget _picture(
    MediaEntity? picture,
    IconData icon,
    String? serverId,
    double corner,
  ) => ClipRRect(
    borderRadius: BorderRadius.circular(corner),
    child: CommonImage(
      artwork: picture?.toArtworkRef(serverId),
      placeholderIcon: icon,
      width: double.infinity,
      height: double.infinity,
      borderRadius: 0,
      disableFade: true,
    ),
  );

  /// One that nothing takes after.
  Widget _left(_Flight f, String? serverId) {
    final v = (_since(0) / 0.16).clamp(0.0, 1.0);
    return Positioned.fromRect(
      key: ValueKey(('left', f.id)),
      rect: f.from.deflate(f.from.width * 0.07 * v),
      child: Opacity(
        opacity: 1 - v,
        child: _picture(f.picture, f.icon, serverId, f.corner),
      ),
    );
  }

  /// Its shape, its place and its picture turn together.
  Widget _turned(_Turn turn, String? serverId) {
    final time = _since(turn.after);
    final v = _path.x(time);
    final spot = turn.to;
    final f = turn.from;
    final to = spot.mounted ? spot.rect : null;
    final start = f?.from ?? to?.deflate(to.width * 0.12) ?? Rect.zero;
    final rect = to == null ? start : Rect.lerp(start, to, v)!;
    final end = math.min(spot.widget.corner, rect.width / 2);
    final corner = f == null
        ? end
        : f.corner + (end - f.corner) * v.clamp(0, 1);
    final comes = Curves.easeInOut.transform(
      ((time - (turn.opens ? 0 : 0.04)) / (turn.opens ? 0.1 : 0.2)).clamp(
        0.0,
        1.0,
      ),
    );
    return Positioned.fromRect(
      key: ValueKey(('turn', spot.widget.id)),
      rect: rect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (f != null && !turn.opens)
            _picture(f.picture, f.icon, serverId, corner),
          Opacity(
            opacity: comes,
            child: _picture(
              spot.widget.picture,
              spot.widget.icon,
              serverId,
              corner,
            ),
          ),
        ],
      ),
    );
  }

  Widget _carried(int i, _Flight f, String? serverId) {
    final time = _since(i * _step);
    final v = _path.x(time);
    final to = _start == null ? null : f.to;
    final place = to?.rect;
    final rect = place == null ? f.from : Rect.lerp(f.from, place, v)!;
    final end = to == null
        ? f.corner
        : math.min(to.widget.corner, (place ?? f.from).width / 2);
    return Positioned.fromRect(
      key: ValueKey(f.id),
      rect: rect,
      child: Opacity(
        // With no place to go to it is gone.
        opacity: place == null && _start != null
            ? (1 - time * 5).clamp(0.0, 1.0)
            : 1,
        child: _picture(
          f.picture,
          f.icon,
          serverId,
          math.min(f.corner + (end - f.corner) * v.clamp(0, 1), rect.width / 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final serverId = ref.watch(currentServerIdProvider);
    final taken = {
      for (final t in _turns)
        if (!t.opens) ?t.from,
    };
    return Stack(
      children: [
        for (final f in widget.rest)
          if (!taken.contains(f)) _left(f, serverId),
        for (final opens in const [false, true])
          for (final t in _turns)
            if (t.opens == opens) _turned(t, serverId),
        for (final (i, f) in widget.flights.indexed) _carried(i, f, serverId),
      ],
    );
  }
}
