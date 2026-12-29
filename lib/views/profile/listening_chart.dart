import 'dart:math' as math;

import 'package:flumael/infrastructure/models/listening_stats.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/detail/detail_words.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/profile/listening_words.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// When the listening was: a bar for each day, or each month, of the
/// period. The line over them says the highest; under the pointer, or once
/// tapped, the bar it is about.
class ListeningChart extends StatefulWidget {
  final ListeningStats stats;

  const ListeningChart({super.key, required this.stats});

  static const double height = 132;

  @override
  State<ListeningChart> createState() => _ListeningChartState();
}

class _ListeningChartState extends State<ListeningChart> {
  int? _at;

  void _point(int? at) {
    if (at != _at) setState(() => _at = at);
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final s = widget.stats;
    final bars = s.bars;
    final at = _at != null && _at! < bars.length ? _at : null;
    String when(int i) => listeningWhen(s.period, bars[i].start, locale);
    final highest = s.highest;
    String most(String Function(AppLocalizations, Duration) time) =>
        highest == null
        ? l10n.profileNoListens
        : l10n.profileMost(when(highest), time(l10n, bars[highest].time));
    final pointed = at == null
        ? null
        : toBeginningOfSentenceCase(
            '${when(at)}, ${bars[at].time > Duration.zero ? detailDurationLabel(l10n, bars[at].time) : l10n.profileNothingThen}',
            locale,
          );
    final title = s.period == ListeningPeriod.year
        ? l10n.profileByMonth
        : l10n.profileByDay;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title),
        const SizedBox(height: 2),
        Semantics(
          // The time in words: "h" is read as a letter.
          label: most(listeningTime),
          excludeSemantics: true,
          // Always the room of the longer one: a bar pointed at moves nothing.
          child: Stack(
            children: [
              for (final (text, visible) in [
                (most(detailDurationLabel), pointed == null),
                if (pointed != null) (pointed, true),
              ])
                Visibility.maintain(
                  visible: visible,
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: FlumaelTokens.meta(color: t.inkMuted),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: FlumaelTokens.titleGap),
        ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, c) {
              final span = _Span(c.maxWidth, bars.length);
              int barAt(Offset p) => span.at(p.dx);
              return MouseRegion(
                onHover: (e) => _point(barAt(e.localPosition)),
                onExit: (_) => _point(null),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // A second tap on a bar lets it go.
                  onTapUp: (d) {
                    final i = barAt(d.localPosition);
                    final touched = d.kind != PointerDeviceKind.mouse;
                    _point(touched && i == _at ? null : i);
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: ListeningChart.height,
                        child: CustomPaint(
                          painter: _Bars(
                            values: [
                              for (final b in bars) b.time.inMilliseconds,
                            ],
                            at: at,
                            track: t.surfaceContainer,
                            bar: t.primary,
                            quiet: t.inkQuiet,
                          ),
                        ),
                      ),
                      const SizedBox(height: FlumaelTokens.inlineGap),
                      _Labels(
                        labels: _labels(context, locale, span.step),
                        color: t.inkMuted,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// What stands under each bar, null for none: every day of a week, a date
  /// a week over a month, every month of a year by as much of its name as
  /// there is room for.
  List<String?> _labels(BuildContext context, String locale, double cell) {
    final s = widget.stats;
    final n = s.bars.length;
    final format = switch (s.period) {
      ListeningPeriod.week => DateFormat.E(locale),
      ListeningPeriod.month => DateFormat.MMMd(locale),
      ListeningPeriod.year =>
        cell >= MediaQuery.textScalerOf(context).scale(30)
            ? DateFormat.MMM(locale)
            : DateFormat('MMMMM', locale),
    };
    final every = s.period == ListeningPeriod.month ? 7 : 1;
    return [
      for (final (i, b) in s.bars.indexed)
        (n - 1 - i) % every == 0 ? format.format(b.start) : null,
    ];
  }
}

/// Where [bars] stand across [width], the first and the last on its edges.
class _Span {
  final int bars;
  final double gap;
  final double bar;

  _Span._(this.bars, this.gap, double width)
    : bar = (width - gap * (bars - 1)) / bars;

  factory _Span(double width, int bars) =>
      _Span._(bars, (width / bars * 0.34).clamp(2.0, 40.0), width);

  double get step => bar + gap;
  double left(int i) => step * i;
  double middle(int i) => left(i) + bar / 2;

  /// The bar at [x]: the gap around one is half its own.
  int at(double x) => ((x + gap / 2) / step).floor().clamp(0, bars - 1);
}

/// The words under the bars, each in the middle of its own: those at the
/// ends stay inside the chart.
class _Labels extends StatelessWidget {
  final List<String?> labels;
  final Color color;

  const _Labels({required this.labels, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(12) * 16 / 12,
    child: CustomMultiChildLayout(
      delegate: _UnderBars(labels.length),
      children: [
        for (final (i, label) in labels.indexed)
          if (label != null)
            LayoutId(
              id: i,
              child: Text(
                label,
                maxLines: 1,
                style: FlumaelTokens.caption(color: color),
              ),
            ),
      ],
    ),
  );
}

class _UnderBars extends MultiChildLayoutDelegate {
  final int bars;

  _UnderBars(this.bars);

  @override
  void performLayout(Size size) {
    final span = _Span(size.width, bars);
    for (var i = 0; i < bars; i++) {
      if (!hasChild(i)) continue;
      final label = layoutChild(i, BoxConstraints.loose(size));
      final x = span.middle(i) - label.width / 2;
      positionChild(
        i,
        Offset(x.clamp(0, math.max(0, size.width - label.width)), 0),
      );
    }
  }

  @override
  bool shouldRelayout(_UnderBars old) => old.bars != bars;
}

/// Ink on a quiet track; while one is pointed at the others stand back.
class _Bars extends CustomPainter {
  final List<int> values;
  final int? at;
  final Color track;
  final Color bar;
  final Color quiet;

  const _Bars({
    required this.values,
    required this.at,
    required this.track,
    required this.bar,
    required this.quiet,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final span = _Span(size.width, values.length);
    final radius = Radius.circular(math.min(span.bar / 3, FlumaelShape.m));
    final top = values.fold(0, math.max);
    for (final (i, v) in values.indexed) {
      void draw(double height, Color color) => canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(span.left(i), size.height - height, span.bar, height),
          radius,
        ),
        Paint()..color = color,
      );
      draw(size.height, track);
      if (v <= 0) continue;
      // The shortest listen still shows.
      draw(
        math.max(4, size.height * v / top),
        at == null || at == i ? bar : quiet,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) =>
      old.at != at ||
      old.bar != bar ||
      old.track != track ||
      old.values.length != values.length ||
      Iterable<int>.generate(
        values.length,
      ).any((i) => old.values[i] != values[i]);
}
