import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/reachable.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/flumael/shelf.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A section of Home: its title on the page's inset, then what it holds.
/// The gap between sections is Home's, so one that hides takes none.
class SectionFrame extends StatelessWidget {
  final String title;

  /// Where "All" goes.
  final String? all;
  final Widget child;

  /// The content scrolls sideways out to the page's edges.
  final bool rail;

  const SectionFrame({
    super.key,
    required this.title,
    required this.child,
    this.all,
    this.rail = false,
  });

  @override
  Widget build(BuildContext context) {
    final inset = EdgeInsets.symmetric(horizontal: PageInset.of(context));
    final link = all;
    final action = link == null ? null : AppLocalizations.of(context).commonAll;
    final open = link == null ? null : () => context.go(link);
    final section = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: inset,
          child: rail
              ? ShelfHeader(title, action: action, onAction: open)
              : SectionHeader(title, action: action, onAction: open),
        ),
        const SizedBox(height: FlumaelTokens.titleGap),
        rail ? child : Padding(padding: inset, child: child),
      ],
    );
    return rail ? ShelfScope(child: section) : section;
  }
}

/// Things in [count] columns, read along the rows.
class EvenColumns extends StatelessWidget {
  final int count;
  final double gap;
  final double? rowGap;

  /// Those of a row are as tall as its tallest.
  final bool alike;
  final List<Widget> children;

  const EvenColumns({
    super.key,
    required this.count,
    required this.gap,
    required this.children,
    this.rowGap,
    this.alike = false,
  });

  @override
  Widget build(BuildContext context) => Column(
    spacing: rowGap ?? gap,
    children: [
      for (var i = 0; i < children.length; i += count)
        if (alike) IntrinsicHeight(child: _row(i)) else _row(i),
    ],
  );

  Widget _row(int from) => Row(
    spacing: gap,
    crossAxisAlignment: alike
        ? CrossAxisAlignment.stretch
        : CrossAxisAlignment.start,
    children: [
      for (var i = from; i < from + count; i++)
        Expanded(
          child: i < children.length ? children[i] : const SizedBox.shrink(),
        ),
    ],
  );
}

/// A play button there under the pointer only: nothing to press, to focus or
/// to hear while it does not show.
class HoverPlay extends StatelessWidget {
  final bool shown;
  final Widget child;

  const HoverPlay({super.key, required this.shown, required this.child});

  @override
  Widget build(BuildContext context) => Reachable(
    reachable: shown,
    child: AnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: FlumaelMotion.micro,
      child: SpringTo.number(
        value: shown ? 1 : 0.6,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: child,
      ),
    ),
  );
}
