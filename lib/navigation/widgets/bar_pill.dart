import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/dock_ride.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Every page of a phone has its own bar, and all of them one pill of settings
/// and profile. Between two sections the pages fade one into the other: the
/// pill would go pale half way, so meanwhile it is drawn once, over them.
class BarPills {
  BarPills({required TickerProvider vsync, int? selected})
    : ride = DockRide(vsync: vsync, selected: selected);

  final DockRide ride;
  final Set<_BarPillState> _all = {};

  /// Where it is drawn over the pages; null when each bar has its own.
  final ValueNotifier<({Widget pill, double top, double end})?> over =
      ValueNotifier(null);

  /// The one of the page in sight, or null where that is not sure.
  _BarPillState? get _inSight {
    final seen = _all.where((p) => p._seen).toList();
    return seen.length == 1 ? seen.single : null;
  }

  /// The page is about to give way to another section's.
  void leave() {
    final from = _inSight?._rect;
    if (from == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _fly(from, 1));
  }

  /// The new page may take a frame more to be there.
  void _fly(Rect from, int more) {
    final next = _inSight;
    final to = next?._rect;
    if (next == null || to == null) {
      if (more > 0) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _fly(from, more - 1),
        );
      }
      return;
    }
    // One of them is scrolled: there is nothing that stays.
    if ((from.top - to.top).abs() > 0.5 || !ride.moving) return;
    final context = next.context;
    final window = MediaQuery.sizeOf(context).width;
    over.value = (
      pill: TokenScope(
        tokens: FlumaelTokens.of(context),
        child: next._pill(context),
      ),
      top: to.top,
      end: Directionality.of(context) == TextDirection.rtl
          ? to.left
          : window - to.right,
    );
  }

  /// The bars have theirs again.
  void land() => over.value = null;

  void dispose() {
    over.dispose();
    ride.dispose();
  }
}

/// The pill of one bar.
class BarPill extends StatefulWidget {
  /// Null where the bar is alone.
  final BarPills? pills;
  final int? selected;
  final ValueChanged<int> onDrag;
  final List<Widget> tools;

  const BarPill({
    super.key,
    required this.pills,
    required this.selected,
    required this.onDrag,
    required this.tools,
  });

  @override
  State<BarPill> createState() => _BarPillState();
}

class _BarPillState extends State<BarPill> {
  /// The page is the one in sight: its tickers run.
  bool _seen = false;

  Rect? get _rect {
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
  }

  @override
  void initState() {
    super.initState();
    widget.pills?._all.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seen =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
  }

  @override
  void didUpdateWidget(BarPill old) {
    super.didUpdateWidget(old);
    if (old.pills == widget.pills) return;
    old.pills?._all.remove(this);
    widget.pills?._all.add(this);
  }

  @override
  void dispose() {
    widget.pills?._all.remove(this);
    super.dispose();
  }

  Widget _pill(BuildContext context) => DockPill(
    hug: true,
    ride: widget.pills?.ride,
    selected: widget.selected,
    onDrag: widget.onDrag,
    tools: widget.tools,
  );

  @override
  Widget build(BuildContext context) {
    final pills = widget.pills;
    if (pills == null) return _pill(context);
    return ValueListenableBuilder(
      valueListenable: pills.over,
      // Still there for a finger and for a screen reader.
      builder: (context, over, child) => Opacity(
        opacity: over == null ? 1 : 0,
        alwaysIncludeSemantics: true,
        child: child,
      ),
      child: _pill(context),
    );
  }
}

/// The one pill while the pages change under it, for as long as they move.
class BarPillOver extends StatefulWidget {
  final BarPills pills;

  const BarPillOver({super.key, required this.pills});

  @override
  State<BarPillOver> createState() => _BarPillOverState();
}

class _BarPillOverState extends State<BarPillOver>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade =
      AnimationController(vsync: this, duration: FlumaelMotion.section)
        ..addStatusListener((status) {
          if (status.isCompleted) widget.pills.land();
        });

  @override
  void initState() {
    super.initState();
    widget.pills.over.addListener(_changed);
  }

  void _changed() {
    if (widget.pills.over.value != null) _fade.forward(from: 0);
    setState(() {});
  }

  @override
  void dispose() {
    widget.pills.over.removeListener(_changed);
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final over = widget.pills.over.value;
    if (over == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: Stack(
            children: [
              PositionedDirectional(
                top: over.top,
                end: over.end,
                child: over.pill,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
