import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A thumb at the edge of a long list of songs in the order of their names, on
/// a phone. Dragged, it says the letter it is at; let go, the list is there.
///
/// The rows are of one height, a [RenderSliverFixedExtentBoxAdaptor] under
/// [list]: where one stands is worked out, never laid out.
class LetterScroll extends StatefulWidget {
  /// The letters of the whole list, in its order; null for no thumb.
  final List<LetterRun>? letters;

  /// Key of the list's sliver.
  final GlobalKey list;

  /// The list is about to go to a letter: it must have all its rows from now
  /// on, read or not.
  final VoidCallback onGo;
  final Widget child;

  const LetterScroll({
    super.key,
    required this.letters,
    required this.list,
    required this.onGo,
    required this.child,
  });

  /// Under this many a list is scrolled.
  static const int least = 100;

  @override
  State<LetterScroll> createState() => _LetterScrollState();
}

class _LetterScrollState extends State<LetterScroll> {
  static const double _long = 48;
  static const double _wide = 4;
  static const double _hit = 48;
  static const double _bubble = 56;
  static const Duration _stays = Duration(milliseconds: 1200);

  double _at = 0;
  double? _held;
  bool _shown = false;
  Timer? _hide;

  List<LetterRun> get _runs => widget.letters ?? const [];

  RenderSliverFixedExtentBoxAdaptor? get _list {
    final list = widget.list.currentContext?.findRenderObject();
    return list is RenderSliverFixedExtentBoxAdaptor &&
            list.attached &&
            list.geometry != null
        ? list
        : null;
  }

  /// How tall a row is: from where the last one on screen starts, since the
  /// sliver's own answer may only be read as it is laid out.
  static double? _rowOf(RenderSliverFixedExtentBoxAdaptor list) {
    final last = list.lastChild;
    if (last == null) return null;
    final index = list.indexOf(last);
    return index < 1 ? null : list.childScrollOffset(last)! / index;
  }

  bool _scrolled(ScrollNotification n) {
    if (_runs.isEmpty || _held != null || n.metrics.axis != Axis.vertical) {
      return false;
    }
    final list = _list;
    final row = list == null ? null : _rowOf(list);
    if (list == null || row == null) return false;
    final index =
        (n.metrics.pixels +
            MediaQuery.paddingOf(context).top -
            list.constraints.precedingScrollExtent) /
        row;
    setState(() {
      _at = (index / math.max(1, _total - 1)).clamp(0, 1);
      _shown = n.metrics.pixels > 0;
    });
    _later();
    return false;
  }

  void _later() {
    _hide?.cancel();
    _hide = Timer(_stays, () {
      if (mounted) setState(() => _shown = false);
    });
  }

  int get _total => _runs.fold(0, (n, run) => n + run.count);

  /// The run the thumb is in.
  int get _run {
    final index = ((_held ?? _at) * (_total - 1)).round();
    var end = 0;
    for (final (i, run) in _runs.indexed) {
      end += run.count;
      if (index < end) return i;
    }
    return math.max(0, _runs.length - 1);
  }

  String _letterAt(int run) =>
      run < 0 || run >= _runs.length ? '' : _runs[run].letter;

  void _drag(double dy, double room) {
    final held = _held;
    if (held == null) return;
    final before = _run;
    setState(() => _held = (held + dy / room).clamp(0, 1));
    if (_run != before) unawaited(HapticFeedback.selectionClick());
  }

  void _drop() {
    if (_held == null) return;
    final run = _run;
    setState(() {
      _at = _held!;
      _held = null;
    });
    _go(run);
    _later();
  }

  /// To the first song of [run].
  void _go(int run) {
    if (run < 0 || run >= _runs.length) return;
    final index = _runs.take(run).fold(0, (n, r) => n + r.count);
    widget.onGo();
    // It may have grown for this, and a sliver does not measure itself again
    // for rows added past what it shows: asked to, it has its end a frame
    // later.
    _afterFrame((list, position) {
      list.markNeedsLayout();
      _afterFrame((list, position) {
        final row = _rowOf(list);
        if (row == null) return;
        position.jumpTo(
          (list.constraints.precedingScrollExtent +
                  index * row -
                  MediaQuery.paddingOf(context).top)
              .clamp(0, position.maxScrollExtent),
        );
      });
    });
  }

  void _afterFrame(
    void Function(
      RenderSliverFixedExtentBoxAdaptor list,
      ScrollPosition position,
    )
    run,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final list = _list;
      if (!mounted || list == null) return;
      run(list, Scrollable.of(widget.list.currentContext!).position);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final run = _run;
    final padding = MediaQuery.paddingOf(context);
    final held = _held;
    final fade = FlumaelMotion.swap(context, const Duration(milliseconds: 100));
    return LayoutBuilder(
      builder: (context, c) {
        final top = padding.top + FlumaelTokens.itemGap;
        final room = math.max(
          1.0,
          c.maxHeight - top - padding.bottom - FlumaelTokens.itemGap - _long,
        );
        final y = top + (held ?? _at) * room;
        final shown = _shown || held != null;
        return Stack(
          fit: StackFit.expand,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _scrolled,
              child: widget.child,
            ),
            Positioned(
              right: _hit + FlumaelTokens.itemGap,
              top: (y + (_long - _bubble) / 2).clamp(
                top,
                math.max(top, c.maxHeight - padding.bottom - _bubble),
              ),
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: held == null ? 0 : 1,
                  duration: fade,
                  child: Container(
                    width: _bubble,
                    height: _bubble,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.primaryContainer,
                      borderRadius: BorderRadius.circular(FlumaelShape.l),
                    ),
                    child: Text(
                      _letterAt(run),
                      style: FlumaelTokens.titleL(color: t.onPrimaryContainer),
                    ),
                  ),
                ),
              ),
            ),
            if (_runs.isNotEmpty)
              Positioned(
                right: 0,
                top: y,
                child: Semantics(
                  container: true,
                  slider: true,
                  label: l10n.libraryLetters,
                  value: _letterAt(run),
                  increasedValue: _letterAt(run + 1),
                  decreasedValue: _letterAt(run - 1),
                  onIncrease: run + 1 < _runs.length
                      ? () => _go(run + 1)
                      : null,
                  onDecrease: run > 0 ? () => _go(run - 1) : null,
                  child: IgnorePointer(
                    ignoring: !shown,
                    child: GestureDetector(
                      key: const ValueKey('letter-thumb'),
                      // A press beside it is the row's.
                      behavior: HitTestBehavior.translucent,
                      excludeFromSemantics: true,
                      onVerticalDragStart: (_) {
                        _hide?.cancel();
                        setState(() => _held = _at);
                      },
                      onVerticalDragUpdate: (d) => _drag(d.delta.dy, room),
                      onVerticalDragEnd: (_) => _drop(),
                      onVerticalDragCancel: () => setState(() => _held = null),
                      child: AnimatedOpacity(
                        opacity: shown ? 1 : 0,
                        duration: fade,
                        child: Container(
                          width: _hit,
                          height: _long,
                          alignment: AlignmentDirectional.centerEnd,
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: Container(
                            width: _wide,
                            decoration: BoxDecoration(
                              color: held == null
                                  ? t.onSurfaceVariant
                                  : t.primary,
                              borderRadius: BorderRadius.circular(_wide / 2),
                            ),
                          ),
                        ),
                      ),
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
