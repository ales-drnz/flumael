import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// A section whose content is a row that scrolls sideways (`Rail`): under a
/// mouse, or while the keyboard is in it, two arrows in its header move the row
/// by the covers in sight.
///
/// The arrows are outside the Tab order: a row is one stop, and in it Page Up
/// and Page Down do the same (`CarouselFocus`).
class ShelfScope extends StatefulWidget {
  final Widget child;

  const ShelfScope({super.key, required this.child});

  static ShelfScopeState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<ShelfScopeState>();

  @override
  State<ShelfScope> createState() => ShelfScopeState();
}

class ShelfScopeState extends State<ShelfScope> {
  final ValueNotifier<bool> _hovered = ValueNotifier(false);
  final ValueNotifier<bool> _focused = ValueNotifier(false);
  late final Listenable _used = Listenable.merge([_hovered, _focused]);
  ScrollController? _row;
  double _stride = 1;

  /// Where the arrows are taking the row, until it is there or something else
  /// moves it.
  double? _goal;

  /// The row says how it scrolls and how far one card is from the next.
  void attach(ScrollController row, double stride) {
    _row = row;
    _stride = stride;
  }

  bool get _shown => (_hovered.value || _focused.value) && _scrolls;

  bool get _scrolls =>
      (_row?.hasClients ?? false) &&
      _row!.position.hasContentDimensions &&
      _row!.position.maxScrollExtent > 0;

  /// To the card that was cut, or as many back: one always starts on the
  /// page's line. Pressed again on the way, it counts from where the row is
  /// going.
  void _move(int way) {
    final position = _row!.position;
    final by = (position.viewportDimension / _stride).floor().clamp(1, 99);
    final at = (_goal ?? position.pixels) / _stride;
    final first = way > 0 ? (at + 0.01).floor() + by : (at - 0.01).ceil() - by;
    final to = (first * _stride).clamp(0.0, position.maxScrollExtent);
    if (to == _goal) return;
    final duration = FlumaelMotion.move(context, FlumaelMotion.surfaceIn);
    if (duration == Duration.zero) {
      position.jumpTo(to);
    } else {
      _goal = to;
      // It is over too when a finger or the wheel takes the row.
      position
          .animateTo(to, duration: duration, curve: FlumaelMotion.curve)
          .whenComplete(() {
            if (_goal == to) _goal = null;
          });
    }
  }

  @override
  void dispose() {
    _hovered.dispose();
    _focused.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    opaque: false,
    onEnter: (e) => _hovered.value = e.kind == PointerDeviceKind.mouse,
    onExit: (_) => _hovered.value = false,
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (has) => _focused.value =
          has &&
          FocusManager.instance.highlightMode == FocusHighlightMode.traditional,
      child: widget.child,
    ),
  );
}

/// The header of a [ShelfScope]: a [SectionHeader] with the arrows.
class ShelfHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const ShelfHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => SectionHeader(
    title,
    action: action,
    onAction: onAction,
    tools: context.isWide ? _Arrows(title) : null,
  );
}

class _Arrows extends StatelessWidget {
  final String title;

  const _Arrows(this.title);

  @override
  Widget build(BuildContext context) {
    final shelf = ShelfScope.maybeOf(context);
    if (shelf == null) return const SizedBox.shrink();
    return ExcludeFocus(
      child: ListenableBuilder(
        listenable: shelf._used,
        builder: (context, _) {
          final shown = shelf._shown;
          return IgnorePointer(
            ignoring: !shown,
            child: AnimatedOpacity(
              opacity: shown ? 1 : 0,
              duration: FlumaelMotion.micro,
              child: !shelf._scrolls
                  ? const SizedBox.shrink()
                  : _Ways(shelf._row!, title: title, onMove: shelf._move),
            ),
          );
        },
      ),
    );
  }
}

/// The two arrows, each off where the row ends on its side. They follow [row],
/// which moves with every frame, and are built only when one of them turns.
class _Ways extends StatefulWidget {
  final ScrollController row;
  final String title;
  final ValueChanged<int> onMove;

  const _Ways(this.row, {required this.title, required this.onMove});

  @override
  State<_Ways> createState() => _WaysState();
}

class _WaysState extends State<_Ways> {
  /// As last built.
  late ({bool back, bool on}) _open;

  ({bool back, bool on}) _look() {
    final p = widget.row.position;
    return (back: p.pixels > 1, on: p.pixels < p.maxScrollExtent - 1);
  }

  void _onRow() {
    if (_look() != _open) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.row.addListener(_onRow);
  }

  @override
  void didUpdateWidget(_Ways old) {
    super.didUpdateWidget(old);
    if (old.row == widget.row) return;
    old.row.removeListener(_onRow);
    widget.row.addListener(_onRow);
  }

  @override
  void dispose() {
    widget.row.removeListener(_onRow);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    _open = _look();
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: FlumaelTokens.inlineGap,
      children: [
        for (final (way, icon, name, on) in [
          (
            -1,
            AppIcons.chevron_left,
            l10n.shelfPrevious(widget.title),
            _open.back,
          ),
          (1, AppIcons.chevron_right, l10n.shelfNext(widget.title), _open.on),
        ])
          FlumaelIconButton(
            icon: icon,
            size: FlumaelTokens.controlS,
            style: FlumaelButtonStyle.soft,
            tooltip: name,
            onTap: on ? () => widget.onMove(way) : null,
          ),
      ],
    );
  }
}
