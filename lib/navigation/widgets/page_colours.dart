import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Where the shell's pages stand: on a pane beside the sidebar, or on a
/// phone on the window itself.
class PageGround extends InheritedWidget {
  final bool phone;

  const PageGround({super.key, required this.phone, required super.child});

  /// The set of what stands on the page's ground.
  static FlumaelTokens tokensOf(BuildContext context) {
    final page = FlumaelTokens.page(context);
    final phone = context
        .dependOnInheritedWidgetOfExactType<PageGround>()
        ?.phone;
    return phone ?? false ? page.onPhone : page;
  }

  @override
  bool updateShouldNotify(PageGround old) => old.phone != phone;
}

/// Gives one page of the shell its colours. Out of sight (another section,
/// under another page, the search or the open player: its tickers are off) it
/// takes only the last step of a change of album. Outside the shell it does
/// nothing.
class PageColours extends StatelessWidget {
  final Widget child;

  const PageColours({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (context.getInheritedWidgetOfExactType<PageGround>() == null) {
      return child;
    }
    return TintSettled(
      active: TickerMode.valuesOf(context).enabled,
      child: _PageScope(child: child),
    );
  }
}

class _PageScope extends StatelessWidget {
  final Widget child;

  const _PageScope({required this.child});

  @override
  Widget build(BuildContext context) {
    final t = PageGround.tokensOf(context);
    return Theme(
      data: Theme.of(context).copyWith(scaffoldBackgroundColor: t.ground),
      child: TokenScope(tokens: t, child: child),
    );
  }
}
