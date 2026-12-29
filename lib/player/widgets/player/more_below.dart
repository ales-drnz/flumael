import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A page of the player that goes on under its end: it leaves through the
/// surface's own colour, and only while there is more of it.
class MoreBelow extends StatefulWidget {
  final Widget child;

  const MoreBelow({super.key, required this.child});

  static const double height = 24;

  @override
  State<MoreBelow> createState() => _MoreBelowState();
}

class _MoreBelowState extends State<MoreBelow> {
  /// 0 at the end of the page, 1 with [MoreBelow.height] or more under it.
  final _more = ValueNotifier<double>(0);

  @override
  void dispose() {
    _more.dispose();
    super.dispose();
  }

  bool _measure(ScrollMetrics m) {
    if (m.axis == Axis.vertical) {
      _more.value = (m.extentAfter / MoreBelow.height).clamp(0.0, 1.0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final ground = FlumaelTokens.of(context).ground;
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _measure(n.metrics),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (n) => _measure(n.metrics),
            child: widget.child,
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: IgnorePointer(
            child: ValueListenableBuilder(
              valueListenable: _more,
              builder: (context, more, _) => Container(
                height: MoreBelow.height,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      ground.withValues(alpha: more),
                      ground.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
