import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/equal_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Marks the pages shown as sections of Settings: their name is the tab
/// above them, so they draw no title.
class SettingsRoot extends InheritedWidget {
  const SettingsRoot({super.key, required super.child});

  static bool isOver(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsRoot>() != null;

  /// Whether this page was opened from the list a phone has in place of the
  /// tabs, where some of what the tabs hold together has a row of its own.
  static bool isListed(BuildContext context) =>
      !isOver(context) && !context.isWide;

  @override
  bool updateShouldNotify(SettingsRoot old) => false;
}

/// The frame of every Settings page: its title when it is pushed, then its
/// sections one under the other.
///
/// The sections are built whole, not lazily: they are few, and one far down
/// must exist for [focus] to bring it into view.
class SettingsPage extends StatefulWidget {
  final String title;
  final Widget? leading;

  /// Beside the title, and under it: what the page is about, in a line.
  final List<Widget> actions;
  final Widget? line;
  final List<Widget> sections;

  /// A page with nothing in it says so, in the middle of what is left.
  final PageMessage? message;
  final Future<void> Function()? onRefresh;

  /// The section to show when the page opens.
  final GlobalKey? focus;

  const SettingsPage({
    super.key,
    required this.title,
    this.leading,
    this.actions = const [],
    this.line,
    required this.sections,
    this.message,
    this.onRefresh,
    this.focus,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  @override
  void initState() {
    super.initState();
    if (widget.focus == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = widget.focus?.currentContext;
      if (target == null || !mounted) return;
      Scrollable.ensureVisible(
        target,
        // Clear of the system's bar.
        alignment: 0.15,
        duration: FlumaelMotion.move(context, FlumaelMotion.surfaceIn),
        curve: FlumaelMotion.curve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final root = SettingsRoot.isOver(context);
    final page = PageScroll(
      onRefresh: widget.onRefresh,
      slivers: [
        PageSliver(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!root) ...[
                PageTitle(
                  widget.title,
                  leading: widget.leading,
                  actions: widget.actions,
                ),
                if (widget.line case final line?) ...[
                  line,
                  const SizedBox(height: FlumaelTokens.titleGap),
                ],
                // A section's own title needs air under the page's.
                if (widget.sections.firstOrNull case SettingsSection(title: _?))
                  const SizedBox(height: FlumaelTokens.controlGap),
              ] else
                const SizedBox(height: FlumaelTokens.titleGap),
              for (final (i, section) in widget.sections.indexed) ...[
                if (i > 0) const SizedBox(height: FlumaelTokens.sectionGap),
                FocusTraversalGroup(child: section),
              ],
            ],
          ),
        ),
        if (widget.message case final message?)
          SliverPageMessage(child: message),
      ],
    );
    return root ? page : Scaffold(body: page);
  }
}

/// Sections in two columns where the page is wide, each control near its words,
/// and one under the other elsewhere: first the start's, then the end's.
///
/// One structure for both, so that a window resized keeps what is being typed.
class SettingsColumns extends StatelessWidget {
  final List<Widget> start;
  final List<Widget> end;

  const SettingsColumns({super.key, required this.start, required this.end});

  /// The room, at the usual text size, from which there are two.
  static const double twoFrom = 980;

  Widget _column(List<Widget> sections, {required bool wide}) => Flexible(
    flex: wide ? 1 : 0,
    fit: FlexFit.tight,
    child: FocusTraversalGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FlumaelTokens.sectionGap,
        children: [
          for (final section in sections) FocusTraversalGroup(child: section),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // One with nothing in it leaves all the room, and no gap, to the other.
      final both = start.isNotEmpty && end.isNotEmpty;
      final wide =
          both &&
          box.maxWidth >= MediaQuery.textScalerOf(context).scale(twoFrom);
      return Flex(
        direction: wide ? Axis.horizontal : Axis.vertical,
        mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: wide
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        spacing: wide
            ? PageInset.of(context)
            : both
            ? FlumaelTokens.sectionGap
            : 0,
        children: [
          _column(start, wide: wide),
          _column(end, wide: wide),
        ],
      );
    },
  );
}

/// A titled group of rows, and what closes it: a line of small print or a
/// few buttons.
class SettingsSection extends StatelessWidget {
  final String? title;
  final String? note;
  final String? action;
  final VoidCallback? onAction;
  final List<Widget> rows;

  /// Instead of [rows], what draws its own segments: a list to reorder, a
  /// browser of folders.
  final Widget? child;
  final String? footnote;

  /// Filled, all of them: their edge is the group's.
  final List<FlumaelButton> buttons;

  const SettingsSection({
    super.key,
    this.title,
    this.note,
    this.action,
    this.onAction,
    this.rows = const [],
    this.child,
    this.footnote,
    this.buttons = const [],
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null) ...[
        SectionHeader(title!, note: note, action: action, onAction: onAction),
        const SizedBox(height: FlumaelTokens.titleGap),
      ],
      if (rows.isNotEmpty) RowGroup(children: rows),
      ?child,
      if (footnote != null) ...[
        const SizedBox(height: FlumaelTokens.inlineGap),
        Text(
          footnote!,
          style: FlumaelTokens.meta(
            color: FlumaelTokens.of(context).inkMuted,
            height: 1.35,
          ),
        ),
      ],
      if (buttons.isNotEmpty) ...[
        const SizedBox(height: FlumaelTokens.titleGap),
        EqualButtons(start: true, children: buttons),
      ],
    ],
  );
}
