import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flutter/widgets.dart';

/// A box on the page's inset, for a part whose siblings run out to the
/// page's edges.
class PageColumn extends StatelessWidget {
  final Widget child;

  const PageColumn({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
    child: child,
  );
}
