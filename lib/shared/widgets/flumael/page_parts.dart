import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The room every page leaves at its end: over a phone's dock, or the
/// keyboard.
class PageEnd extends StatelessWidget {
  const PageEnd({super.key});

  static const double height = 48;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: SizedBox(
      height:
          height +
          MediaQuery.paddingOf(context).bottom +
          MediaQuery.viewInsetsOf(context).bottom,
    ),
  );
}

/// A page's name and, at its end, what can be done with the whole page.
/// Scrolls away with the page.
class PageTitle extends StatelessWidget {
  final String title;
  final Widget? leading;
  final List<Widget> actions;
  final TitleRole role;

  const PageTitle(
    this.title, {
    super.key,
    this.leading,
    this.actions = const [],
    this.role = TitleRole.page,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: FlumaelTokens.titleGap),
    child: Row(
      children: [
        if (leading != null) ...[
          leading!,
          const SizedBox(width: FlumaelTokens.controlGap),
        ],
        Expanded(
          child: Semantics(header: true, child: TitleText(title, role: role)),
        ),
        if (actions.isNotEmpty) const SizedBox(width: FlumaelTokens.controlGap),
        // The last word or glyph stands on the page's edge, and a button
        // that is filled ends there.
        OnEdge.button(
          style: switch (actions.lastOrNull) {
            FlumaelButton(:final style) => style,
            _ => FlumaelButtonStyle.plain,
          },
          child: Row(mainAxisSize: MainAxisSize.min, children: actions),
        ),
      ],
    ),
  );
}

/// A name that opens its page (an artist, an album): plain text, underlined
/// under the pointer.
class TextLink extends StatelessWidget {
  final String label;
  final TextStyle style;
  final VoidCallback? onTap;

  const TextLink(this.label, {super.key, required this.style, this.onTap});

  @override
  Widget build(BuildContext context) {
    Text text(TextDecoration? decoration) => Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style.copyWith(
        decoration: decoration,
        decorationColor: style.color,
      ),
    );
    if (onTap == null) return text(null);
    return Pressable(
      onTap: onTap,
      builder: (context, states) => text(
        states.hovered || states.focused ? TextDecoration.underline : null,
      ),
    );
  }
}

/// A sliver on the page's inset.
class PageSliver extends StatelessWidget {
  final Widget child;

  const PageSliver({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
    sliver: SliverToBoxAdapter(child: child),
  );
}
