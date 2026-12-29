import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The name and Play of a phone's open player on their way to the header of
/// its sheet, and back.
///
/// They are in both places, as they are used there ([TravelStop]). Between
/// the two neither is painted, and [TravellingTrack] draws one of each from
/// where the first stands to where the second does: read as it paints, so it
/// starts and lands exactly on them. A press on one that travels is its stop's.
class SheetTravel {
  SheetTravel(this.rise);

  /// 0 = under the cover, 1 = in the header.
  final Animation<double> rise;

  /// How far the open ones are from their place now, with what fades round
  /// them.
  double along = 0;

  /// Whose the presses are: the header's once the sheet goes up.
  bool toHeader = false;

  final Map<TravelEnd, _RenderTravelStop> _stops = {};

  /// Whether they are on the way, and drawn there.
  bool get travelling {
    final e = rise.value;
    return e > 0 &&
        e < 1 &&
        TravelEnd.values.every((end) => _stops[end]?.hasSize ?? false);
  }
}

enum TravelEnd { openNames, openPlay, headerNames, headerPlay }

/// One end of the way: there while nothing travels. Without a [travel] it is
/// only its child.
class TravelStop extends StatelessWidget {
  final SheetTravel? travel;
  final TravelEnd end;
  final Widget child;

  const TravelStop(this.travel, this.end, {super.key, required this.child});

  @override
  Widget build(BuildContext context) => switch (travel) {
    null => child,
    final travel => _Stop(travel, end, child: child),
  };
}

class _Stop extends SingleChildRenderObjectWidget {
  final SheetTravel travel;
  final TravelEnd end;

  const _Stop(this.travel, this.end, {super.child});

  @override
  _RenderTravelStop createRenderObject(BuildContext context) =>
      _RenderTravelStop(travel, end);
}

class _RenderTravelStop extends RenderProxyBox {
  _RenderTravelStop(this.travel, this.end);

  final SheetTravel travel;
  final TravelEnd end;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    travel._stops[end] = this;
    travel.rise.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    travel.rise.removeListener(markNeedsPaint);
    if (travel._stops[end] == this) travel._stops.remove(end);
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

/// What [SheetTravel] carries, over everything the two ends stand in.
class TravellingTrack extends ConsumerWidget {
  final SheetTravel travel;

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
  final SheetTravel travel;
  final bool playing;

  /// Beside the glyph where the open one is a [HereButton].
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

/// A name on the way: the text it leaves, the one it becomes, its place now.
typedef _Line = ({RenderParagraph from, RenderParagraph to, Offset at});

class _RenderTrack extends RenderProxyBox {
  _RenderTrack(this.travel);

  final SheetTravel travel;
  late bool playing;
  String? word;
  late TextScaler scaler;
  late Color fill;
  late Color glyph;

  double get _e => travel.rise.value;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    travel.rise.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    travel.rise.removeListener(markNeedsPaint);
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

  Offset get _back => Offset(0, -travel.along);

  Rect get _play {
    final from = travel._stops[TravelEnd.openPlay]!;
    final to = travel._stops[TravelEnd.headerPlay]!;
    return Rect.lerp(
      _placeOf(from) + _back & from.size,
      _placeOf(to) & to.size,
      _e,
    )!;
  }

  List<_Line> get _lines {
    final from = travel._stops[TravelEnd.openNames]!.texts;
    // Clear of the cover's side before the two are level.
    final across = math.min(1.0, _e / 0.86);
    return [
      for (final to in travel._stops[TravelEnd.headerNames]!.texts)
        // By what it says: while the track changes, the old names are still
        // there, fading.
        if (from.where((a) => _says(a) == _says(to)).lastOrNull case final a?)
          (
            from: a,
            to: to,
            at: Offset(
              ui.lerpDouble(
                (_placeOf(a) + _back).dx,
                _placeOf(to).dx,
                across * across * across,
              )!,
              ui.lerpDouble((_placeOf(a) + _back).dy, _placeOf(to).dy, _e)!,
            ),
          ),
    ];
  }

  static String _says(RenderParagraph p) => p.text.toPlainText();

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!travel.travelling) return false;
    final header = travel.toHeader;
    if (_play.contains(position)) {
      final stop =
          travel._stops[header ? TravelEnd.headerPlay : TravelEnd.openPlay]!;
      return stop.press(result, position, stop.size.center(Offset.zero));
    }
    final stop =
        travel._stops[header ? TravelEnd.headerNames : TravelEnd.openNames]!;
    for (final line in _lines) {
      final size = Size.lerp(line.from.size, line.to.size, _e)!;
      if (!(line.at & size).inflate(4).contains(position)) continue;
      final text = header ? line.to : line.from;
      final target = text.localToGlobal(
        text.size.center(Offset.zero),
        ancestor: stop,
      );
      return stop.press(result, position, target);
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
    final x = -(HereButton.gap + word.width) / 2 * (1 - _e);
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

  void _paintLine(Canvas canvas, Offset offset, _Line line) {
    final (:from, :to, :at) = line;
    final (a, b) = (from.text.style!, to.text.style!);
    final tall = from.textScaler.scale(a.fontSize!) * a.height!;
    if (from.size.height > tall * 1.5) {
      // Two lines do not become one on the way: they give way to it.
      _paintText(canvas, from, offset + at, a, from.size.width, 1 - _e / 0.35);
      _paintText(
        canvas,
        to,
        offset + at,
        b,
        to.constraints.maxWidth,
        (_e - 0.35) / 0.35,
      );
      return;
    }
    _paintText(
      canvas,
      to,
      offset + at,
      TextStyle.lerp(a, b, _e)!.copyWith(
        fontSize: ui.lerpDouble(
          from.textScaler.scale(a.fontSize!),
          to.textScaler.scale(b.fontSize!),
          _e,
        ),
      ),
      ui.lerpDouble(from.constraints.maxWidth, to.constraints.maxWidth, _e)!,
      1,
      scaler: TextScaler.noScaling,
    );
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

  void _paintPlay(Canvas canvas, Rect rect) {
    final open = travel._stops[TravelEnd.openPlay]!.size.height;
    final corner = ui.lerpDouble(
      !playing
          ? open / 2
          : open > 64
          ? FlumaelShape.xl
          : open == 64
          ? FlumaelShape.lPlus
          : FlumaelShape.l,
      FlumaelTokens.controlL / 2,
      _e,
    )!;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(corner)),
      Paint()..color = fill,
    );
    final icon = playing ? AppIcons.pause : AppIcons.play_arrow;
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: ui.lerpDouble(word == null ? 32 : HereButton.glyph, 24, _e),
          height: 1,
          color: glyph,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final at = rect.center + _aside;
    painter.paint(canvas, at - painter.size.center(Offset.zero));
    painter.dispose();
    final opacity = 1 - _e / 0.35;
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
