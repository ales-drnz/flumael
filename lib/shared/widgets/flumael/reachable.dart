import 'package:material_ui/material_ui.dart';

/// What is there to press, to focus and to hear only while [reachable]: off,
/// it may still be painted.
class Reachable extends StatelessWidget {
  final bool reachable;
  final Widget child;

  const Reachable({super.key, required this.reachable, required this.child});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !reachable,
    child: ExcludeFocus(
      excluding: !reachable,
      child: ExcludeSemantics(excluding: !reachable, child: child),
    ),
  );
}
