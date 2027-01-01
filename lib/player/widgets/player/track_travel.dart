import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/cover_flight.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The name and Play of the player on their way from one place to another, and
/// back.
///
/// They are in both places, as they are used there ([TravelStop]). Between
/// the two neither is painted, and [TravellingTrack] draws one of each from
/// where the first stands to where the second does: read as it paints, so it
/// starts and lands exactly on them. A press on one that travels is its stop's.
abstract class TrackTravel {
  TrackTravel(this.way);

  /// 0 = at the first place, 1 = at the second.
  final Animation<double> way;

  /// Whose the presses are.
  bool toEnd = false;

  final Map<TravelEnd, List<_RenderTravelStop>> _stops = {
    for (final end in TravelEnd.values) end: [],
  };

  /// The last that came: an end may be about to take another's place.
  _RenderTravelStop _at(TravelEnd end) => _stops[end]!.last;

  /// Whether they are on the way, and drawn there.
  bool get travelling {
    final e = way.value;
    return e > 0 &&
        e < 1 &&
        TravelEnd.values.every(
          (end) => _stops[end]!.lastOrNull?.hasSize ?? false,
        );
  }

  /// How far the first ones are from their place now, with what stands round
  /// them.
  double get along => 0;

  /// Whether a press on the name that travels is one on its stop.
  bool get nameAnswers => true;

  /// Where a line of the names is between two places; [head]: those of the
  /// first line, the title.
  Offset lineAt(Offset from, Offset to, ({Offset from, Offset to}) head);

  /// The same for Play, in all the [room] there is.
  Rect playAt(Rect from, Rect to, ({Offset from, Offset to}) head, Size room);
}

/// From under the cover of a phone's open player to the header of its sheet.
class SheetTravel extends TrackTravel {
  SheetTravel(super.rise);

  @override
  double along = 0;

  @override
  Offset lineAt(Offset from, Offset to, ({Offset from, Offset to}) head) {
    final e = way.value;
    // Clear of the cover's side before the two are level.
    final across = math.min(1.0, e / 0.86);
    return Offset(
      ui.lerpDouble(from.dx, to.dx, across * across * across)!,
      ui.lerpDouble(from.dy, to.dy, e)!,
    );
  }

  @override
  Rect playAt(Rect from, Rect to, ({Offset from, Offset to}) head, Size room) =>
      Rect.lerp(from, to, way.value)!;
}

/// From a phone's pill to the open player: the name goes under the cover as
/// that grows, with Play at its end until there is room under it.
class PlayerTravel extends TrackTravel {
  PlayerTravel(this.flight) : super(flight.expansion);

  final CoverFlight flight;

  /// The sheet's own, in the open player: one of the two at a time.
  SheetTravel? sheet;

  static PlayerTravel? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TravelScope>()?.travel;

  @override
  bool get travelling =>
      flight.flying && !(sheet?.travelling ?? false) && super.travelling;

  /// Under it is the pill's own press.
  @override
  bool get nameAnswers => false;

  /// How soon the name is under the cover, and how far from it.
  static const double _under = 0.16;
  static const double _gap = 6;

  /// Where Play leaves the name's side for its place under it.
  static const double _leaves = 0.4;
  static const double _down = 0.85;

  static double _smooth(double x) {
    final v = x.clamp(0.0, 1.0);
    return v * v * (3 - 2 * v);
  }

  /// With the sheet up the names are beside the cover all along.
  bool _goesUnder(Offset title) => title.dy > flight.open.center.dy;

  double _titleTop(({Offset from, Offset to}) head) {
    final e = way.value;
    return ui.lerpDouble(
      head.from.dy,
      flight.rect.bottom +
          // One of two lines ends on the foot of the cover, once that melts.
          ui.lerpDouble(_gap, head.to.dy - flight.open.bottom, e * e * e)!,
      _smooth(e / _under),
    )!;
  }

  @override
  Offset lineAt(Offset from, Offset to, ({Offset from, Offset to}) head) {
    final e = way.value;
    final at = Offset.lerp(from, to, e)!;
    if (!_goesUnder(head.to)) return at;
    final title = Offset.lerp(head.from, head.to, e)!;
    return at.translate(0, _titleTop(head) - title.dy);
  }

  @override
  Rect playAt(Rect from, Rect to, ({Offset from, Offset to}) head, Size room) {
    final e = way.value;
    if (!_goesUnder(head.to)) return Rect.lerp(from, to, e)!;
    final size = Size.lerp(from.size, to.size, _smooth((e - 0.55) / 0.4))!;
    final beside = _titleTop(head) + from.top - head.from.dy;
    final down = _smooth((e - _leaves) / (_down - _leaves));
    final right = ui.lerpDouble(
      from.right,
      to.right,
      _smooth((e - 0.55) / 0.4),
    )!;
    // The room under the names opens as the player does.
    final top = math.min(
      ui.lerpDouble(beside, to.top, down)!,
      room.height - size.height - FlumaelTokens.inlineGap,
    );
    return Offset(right - size.width, top) & size;
  }
}

/// Has the ends in both players find their [travel].
class TravelScope extends InheritedWidget {
  final PlayerTravel travel;

  const TravelScope({super.key, required this.travel, required super.child});

  @override
  bool updateShouldNotify(TravelScope old) => old.travel != travel;
}

enum TravelEnd { fromNames, fromPlay, toNames, toPlay }

/// One end of the way: there while nothing travels. Without a [travel] it is
/// only its child.
class TravelStop extends StatelessWidget {
  final TrackTravel? travel;
  final TravelEnd end;
  final Widget child;

  const TravelStop(this.travel, this.end, {super.key, required this.child});

  /// Of the open player, whose name and Play come from the pill too, wherever
  /// its [sheet] has them.
  static Widget open(
    SheetTravel? sheet,
    TravelEnd end, {
    required Widget child,
  }) => sheet == null
      ? child
      : Builder(
          builder: (context) =>
              TravelStop(PlayerTravel.maybeOf(context), switch (end) {
                TravelEnd.fromNames || TravelEnd.toNames => TravelEnd.toNames,
                TravelEnd.fromPlay || TravelEnd.toPlay => TravelEnd.toPlay,
              }, child: TravelStop(sheet, end, child: child)),
        );

  @override
  Widget build(BuildContext context) => switch (travel) {
    null => child,
    final travel => _Stop(travel, end, child: child),
  };
}

class _Stop extends SingleChildRenderObjectWidget {
  final TrackTravel travel;
  final TravelEnd end;

  const _Stop(this.travel, this.end, {super.child});

  @override
  _RenderTravelStop createRenderObject(BuildContext context) =>
      _RenderTravelStop(travel, end);
}

class _RenderTravelStop extends RenderProxyBox {
  _RenderTravelStop(this.travel, this.end);

  final TrackTravel travel;
  final TravelEnd end;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    travel._stops[end]!.add(this);
    travel.way.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    travel.way.removeListener(markNeedsPaint);
    travel._stops[end]!.remove(this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!travel.travelling) super.paint(context, offset);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !travel.travelling && super.hitTest(result, position: position);

  /// A press on the one that travels, as if it were here, on [target].
  bool press(BoxHitTestResult result, Offset position, Offset target) =>
      result.addWithPaintOffset(
        offset: position - target,
        position: position,
        hitTest: (result, at) => child!.hitTest(result, position: at),
      );

  /// The texts in it, in order: the name, then who plays it.
  List<RenderParagraph> get texts {
    final found = <RenderParagraph>[];
    void visit(RenderObject o) =>
        o is RenderParagraph ? found.add(o) : o.visitChildren(visit);
    visitChildren(visit);
    return found;
  }
}

/// What a [TrackTravel] carries, over everything the two ends stand in.
class TravellingTrack extends ConsumerWidget {
  final TrackTravel travel;

  const TravellingTrack(this.travel, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final play = ref.watch(playStateProvider);
    final glyph = play.enabled ? t.onPrimary : t.inkDisabled;
    final whole = ref.watch(roomControlsProvider.select((c) => c.canControl));
    return ExcludeSemantics(
      child: _Track(
        travel,
        playing: play.playing,
        word: whole
            ? null
            : HereButton.wordOf(
                AppLocalizations.of(context),
                playing: play.playing,
                enabled: play.enabled,
              ),
        scaler: MediaQuery.textScalerOf(context),
        fill: play.enabled ? t.primary : t.disabledFill,
        glyph: glyph,
        child: ref.watch(playLoadingProvider)
            ? PlayRing(color: glyph)
            : const SizedBox.shrink(),
      ),
    );
  }
}

class _Track extends SingleChildRenderObjectWidget {
  final TrackTravel travel;
  final bool playing;

  /// Beside the glyph where Play is wide and a [HereButton].
  final String? word;
  final TextScaler scaler;
  final Color fill;
  final Color glyph;

  const _Track(
    this.travel, {
    required this.playing,
    required this.word,
    required this.scaler,
    required this.fill,
    required this.glyph,
    super.child,
  });

  @override
  _RenderTrack createRenderObject(BuildContext context) => _RenderTrack(travel)
    ..playing = playing
    ..word = word
    ..scaler = scaler
    ..fill = fill
    ..glyph = glyph;

  @override
  void updateRenderObject(BuildContext context, _RenderTrack track) => track
    ..playing = playing
    ..word = word
    ..scaler = scaler
    ..fill = fill
    ..glyph = glyph
    ..markNeedsPaint();
}

/// A line on the way: the text it leaves, the one it becomes, its place now.
/// One that is only at an end goes, or comes, on the way.
typedef _Line = ({RenderParagraph? from, RenderParagraph? to, Offset at});

class _RenderTrack extends RenderProxyBox {
  _RenderTrack(this.travel);

  final TrackTravel travel;
  late bool playing;
  String? word;
  late TextScaler scaler;
  late Color fill;
  late Color glyph;

  double get _e => travel.way.value;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    travel.way.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    travel.way.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    child!.layout(constraints.loosen());
  }

  /// Where [box] stands in the player.
  Offset _placeOf(RenderBox box) =>
      box.localToGlobal(Offset.zero, ancestor: parent);

  Offset _fromOf(RenderBox box) => _placeOf(box) - Offset(0, travel.along);

  ({Offset from, Offset to}) get _head => (
    from: _fromOf(travel._at(TravelEnd.fromNames).texts.first),
    to: _placeOf(travel._at(TravelEnd.toNames).texts.first),
  );

  Rect get _play {
    final from = travel._at(TravelEnd.fromPlay);
    final to = travel._at(TravelEnd.toPlay);
    return travel.playAt(
      _fromOf(from) & from.size,
      _placeOf(to) & to.size,
      _head,
      size,
    );
  }

  /// By what they say: at one end there may be more than at the other.
  List<_Line> get _lines {
    final head = _head;
    final left = [...travel._at(TravelEnd.fromNames).texts];
    final lines = <_Line>[];
    for (final to in travel._at(TravelEnd.toNames).texts) {
      final from = left.where((a) => _says(a) == _says(to)).firstOrNull;
      left.remove(from);
      final end = _placeOf(to);
      final start = from == null ? head.from + end - head.to : _fromOf(from);
      lines.add((from: from, to: to, at: travel.lineAt(start, end, head)));
    }
    for (final from in left) {
      final start = _fromOf(from);
      final end = head.to + start - head.from;
      lines.add((from: from, to: null, at: travel.lineAt(start, end, head)));
    }
    // What follows a title of two lines makes room for the second.
    final title = lines.first;
    if (_brokenOf(title) case final broken?) {
      final room = _heightOf(title) * (_opens(broken.way) - broken.way);
      for (var i = 1; i < lines.length; i++) {
        final (:from, :to, :at) = lines[i];
        lines[i] = (from: from, to: to, at: at.translate(0, room));
      }
    }
    return lines;
  }

  /// The end where [line] is broken in two, and how far it is towards it.
  ({RenderParagraph text, double way})? _brokenOf(_Line line) {
    if (line case (:final from?, :final to?, at: _)) {
      if (_isBroken(to)) return (text: to, way: _e);
      if (_isBroken(from)) return (text: from, way: 1 - _e);
    }
    return null;
  }

  static bool _isBroken(RenderParagraph p) {
    final style = p.text.style!;
    return p.size.height >
        p.textScaler.scale(style.fontSize!) * style.height! * 1.5;
  }

  static double _opens(double way) => ((way - 0.15) / 0.3).clamp(0.0, 1.0);

  double _heightOf(_Line line) {
    final style = _styleOf(line.from!, line.to!);
    return style.fontSize! * style.height!;
  }

  static String _says(RenderParagraph p) => p.text.toPlainText();

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!travel.travelling) return false;
    final to = travel.toEnd;
    if (_play.contains(position)) {
      final stop = travel._at(to ? TravelEnd.toPlay : TravelEnd.fromPlay);
      return stop.press(result, position, stop.size.center(Offset.zero));
    }
    if (!travel.nameAnswers) return false;
    final stop = travel._at(to ? TravelEnd.toNames : TravelEnd.fromNames);
    for (final line in _lines) {
      if (line case (:final from?, to: final end?, :final at)) {
        final size = Size.lerp(from.size, end.size, _e)!;
        if (!(at & size).inflate(4).contains(position)) continue;
        final text = to ? end : from;
        final target = text.localToGlobal(
          text.size.center(Offset.zero),
          ancestor: stop,
        );
        return stop.press(result, position, target);
      }
    }
    return false;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!travel.travelling) return;
    final canvas = context.canvas;
    for (final line in _lines) {
      _paintLine(canvas, offset, line);
    }
    final play = _play.shift(offset);
    _paintPlay(canvas, play);
    final at = play.center + _aside;
    context.paintChild(child!, at - child!.size.center(Offset.zero));
  }

  /// How far from the middle of Play its glyph is, for the word beside it.
  Offset get _aside {
    final word = _wordPainter();
    if (word == null) return Offset.zero;
    final x = -(HereButton.gap + word.width) / 2 * _worded;
    word.dispose();
    return Offset(x, 0);
  }

  TextPainter? _wordPainter({double opacity = 1}) => word == null
      ? null
      : (TextPainter(
          text: TextSpan(
            text: word,
            style: HereButton.styleOf(
              glyph.withValues(alpha: glyph.a * opacity),
            ),
          ),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout());

  /// The style between the two, its size already the reader's.
  TextStyle _styleOf(RenderParagraph from, RenderParagraph to) {
    final (a, b) = (from.text.style!, to.text.style!);
    return TextStyle.lerp(a, b, _e)!.copyWith(
      fontSize: ui.lerpDouble(
        from.textScaler.scale(a.fontSize!),
        to.textScaler.scale(b.fontSize!),
        _e,
      ),
    );
  }

  void _paintLine(Canvas canvas, Offset offset, _Line line) {
    final (:from, :to, :at) = line;
    if (from == null || to == null) {
      final only = (from ?? to)!;
      _paintText(
        canvas,
        only,
        offset + at,
        only.text.style!,
        only.constraints.maxWidth,
        from == null ? _e * 2 - 1 : 1 - _e * 2,
      );
      return;
    }
    final style = _styleOf(from, to);
    final width = ui.lerpDouble(
      from.constraints.maxWidth,
      to.constraints.maxWidth,
      _e,
    )!;
    if (_brokenOf(line) case final broken?) {
      _paintBroken(canvas, offset + at, broken, style, width);
      return;
    }
    _paintText(
      canvas,
      to,
      offset + at,
      style,
      width,
      1,
      scaler: TextScaler.noScaling,
    );
  }

  /// A title that is of two lines at one end alone. The words both have on the
  /// first stay there; the rest goes at its end as it comes under it.
  void _paintBroken(
    Canvas canvas,
    Offset at,
    ({RenderParagraph text, double way}) broken,
    TextStyle style,
    double width,
  ) {
    final (:text, :way) = broken;
    final says = _says(text);
    final whole = TextPainter(
      text: TextSpan(text: says, style: text.text.style),
      textDirection: text.textDirection,
      textScaler: text.textScaler,
    )..layout(maxWidth: text.constraints.maxWidth);
    final end = whole.getLineBoundary(const TextPosition(offset: 0)).end;
    whole.dispose();
    TextPainter made(String words, double opacity, [double? width]) =>
        TextPainter(
          text: TextSpan(
            text: words,
            style: style.copyWith(
              color: style.color!.withValues(alpha: style.color!.a * opacity),
            ),
          ),
          textDirection: text.textDirection,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: width ?? double.infinity);
    final head = made(says.substring(0, end).trimRight(), 1)..paint(canvas, at);
    final goes = 1 - way / 0.3;
    if (goes > 0) {
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTWH(at.dx + head.width, at.dy, width, head.height),
        );
      made(says, goes, width)
        ..paint(canvas, at)
        ..dispose();
      canvas.restore();
    }
    final comes = ((way - 0.3) / 0.2).clamp(0.0, 1.0);
    if (comes > 0) {
      made(says.substring(end), comes, width)
        ..paint(canvas, at.translate(0, head.height))
        ..dispose();
    }
    head.dispose();
  }

  static void _paintText(
    Canvas canvas,
    RenderParagraph like,
    Offset at,
    TextStyle style,
    double width,
    double opacity, {
    TextScaler? scaler,
  }) {
    if (opacity <= 0) return;
    final painter = TextPainter(
      text: TextSpan(
        text: _says(like),
        style: opacity >= 1
            ? style
            : style.copyWith(color: style.color!.withValues(alpha: opacity)),
      ),
      textDirection: like.textDirection,
      textScaler: scaler ?? like.textScaler,
      maxLines: like.maxLines,
      ellipsis: '…',
    )..layout(maxWidth: width);
    painter.paint(canvas, at);
    painter.dispose();
  }

  /// How Play is drawn at an end: a circle, or wide in a transport.
  ({double corner, double glyph, double worded}) _lookOf(TravelEnd end) {
    final Size(:width, :height) = travel._at(end).size;
    if (width <= height) return (corner: height / 2, glyph: 24, worded: 0);
    return (
      corner: !playing
          ? height / 2
          : height > 64
          ? FlumaelShape.xl
          : height == 64
          ? FlumaelShape.lPlus
          : FlumaelShape.l,
      glyph: word == null ? 32 : HereButton.glyph,
      worded: word == null ? 0 : 1,
    );
  }

  /// How much of the word beside the glyph has its room.
  double get _worded => ui.lerpDouble(
    _lookOf(TravelEnd.fromPlay).worded,
    _lookOf(TravelEnd.toPlay).worded,
    _e,
  )!;

  void _paintPlay(Canvas canvas, Rect rect) {
    final from = _lookOf(TravelEnd.fromPlay);
    final to = _lookOf(TravelEnd.toPlay);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(ui.lerpDouble(from.corner, to.corner, _e)!),
      ),
      Paint()..color = fill,
    );
    final icon = playing ? AppIcons.pause : AppIcons.play_arrow;
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: ui.lerpDouble(from.glyph, to.glyph, _e),
          height: 1,
          color: glyph,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final at = rect.center + _aside;
    painter.paint(canvas, at - painter.size.center(Offset.zero));
    painter.dispose();
    final opacity = 1 - (1 - _worded) / 0.35;
    if (opacity <= 0) return;
    if (_wordPainter(opacity: opacity) case final word?) {
      word.paint(
        canvas,
        at + Offset(HereButton.glyph / 2 + HereButton.gap, -word.height / 2),
      );
      word.dispose();
    }
  }
}
