part of 'track_info_view.dart';

/// A grey shape as tall as the line of text it stands for.
class _Waiting extends StatelessWidget {
  final TextStyle style;
  final double width;

  const _Waiting(this.style, {required this.width});

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.centerLeft,
    children: [
      Text(' ', style: style),
      LoadingBlock(width: width, height: 12),
    ],
  );
}

/// A group: its title, with what stands at its end, and what it holds.
class _Group extends StatelessWidget {
  final String title;

  /// After the title: a sign, then a button.
  final Widget? sign;
  final Widget? trailing;
  final Widget child;

  const _Group({
    required this.title,
    required this.child,
    this.sign,
    this.trailing,
  });

  /// Its place is kept with or without the button.
  static const double _head = FlumaelTokens.controlS;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _head),
        child: Row(
          children: [
            Expanded(child: SectionHeader(title)),
            ?sign,
            // The glyph, not its box, stands on the rows' edge.
            if (trailing != null)
              OnEdge.glyph(size: FlumaelTokens.controlS, child: trailing!),
          ],
        ),
      ),
      const SizedBox(height: FlumaelTokens.controlGap),
      child,
    ],
  );
}

/// One row of a group: the label, muted, and the value in ink at the end.
/// A long value takes what a short label leaves, then wraps under itself. A
/// null [value] is on its way, or there is nothing playing.
class _SpecRow extends StatelessWidget {
  final String label;
  final String? value;

  /// The value is not known ("—").
  final bool muted;

  /// A line under the value: what happens to it.
  final String? note;

  /// The line under it is on its way.
  final bool noteWaits;

  /// What was asked for is not what happens.
  final bool failed;

  /// The settings that decide it.
  final VoidCallback? onTap;

  const _SpecRow({
    required this.label,
    required this.value,
    this.muted = false,
    this.note,
    this.noteWaits = false,
    this.failed = false,
    this.onTap,
  });

  /// The value's part of a row whatever its label takes.
  static const double _share = 0.6;

  /// The label on one line, and its longest word.
  (double, double) _labelWidths(BuildContext context, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
    )..layout();
    final widths = (
      painter.width.ceilToDouble(),
      painter.minIntrinsicWidth.ceilToDouble(),
    );
    painter.dispose();
    return widths;
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final style = FlumaelTokens.titleS(color: muted ? t.inkMuted : t.ink);
    final labelStyle = FlumaelTokens.body(color: t.inkMuted);
    final noteStyle = FlumaelTokens.meta(
      color: failed ? t.danger : t.inkMuted,
      height: 1.35,
    );
    final (labelWidth, word) = _labelWidths(context, labelStyle);
    return MergeSemantics(
      child: HoverRow(
        minHeight: 48,
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, c) => Row(
            children: [
              Expanded(child: Text(label, style: labelStyle)),
              const SizedBox(width: FlumaelTokens.controlGap),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(
                    // The label may wrap, never inside a word.
                    math.min(
                      c.maxWidth * _share,
                      c.maxWidth - FlumaelTokens.controlGap - word,
                    ),
                    c.maxWidth - FlumaelTokens.controlGap - labelWidth,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (value case final value?)
                      Text(value, textAlign: TextAlign.end, style: style)
                    else
                      _Waiting(style, width: 88),
                    if (note case final note?)
                      Text(note, textAlign: TextAlign.end, style: noteStyle)
                    else if (noteWaits)
                      _Waiting(noteStyle, width: 64),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The file reaches the output as it is: at the end of the playback's title.
class _BitPerfect extends StatelessWidget {
  const _BitPerfect();

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(AppIcons.verified, size: 20, color: t.ink),
          Text(
            AppLocalizations.of(context).trackInfoVerdictBitPerfect,
            style: FlumaelTokens.titleS(color: t.ink),
          ),
        ],
      ),
    );
  }
}
