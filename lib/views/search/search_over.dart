import 'dart:math' as math;

import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/reachable.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/search/global_search.dart';
import 'package:flumael/views/search/recent_searches.dart';
import 'package:flumael/views/search/search_field.dart';
import 'package:flumael/views/search/search_results_view.dart';
import 'package:flumael/views/search/search_suggestions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The room of a page's bar on a phone.
class BarRoom extends StatelessWidget {
  final Widget child;

  const BarRoom({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final gutter = FlumaelTokens.gutter(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        gutter,
        // As far from a window's top as from its sides, where the system
        // keeps nothing for itself.
        math.max(MediaQuery.paddingOf(context).top + 8, gutter),
        gutter,
        12,
      ),
      child: SizedBox(
        // Room for the title at its largest.
        height: context.isWide ? 60 : DockPill.height,
        child: Center(child: child),
      ),
    );
  }
}

/// Where the page opened from the search is: not there, coming or going over
/// the search, or at rest and hiding it.
enum PageOverSearch { none, moving, still }

/// The pages, and the search over them while it is open: the suggestions
/// while the field is empty, else the results. The page underneath is kept
/// as it is, out of reach of the pointer, the keyboard and a screen reader,
/// and still.
///
/// A page opened from the search comes over it, and going leaves it as it
/// was: for that long the search is under the pages.
class SearchOver extends ConsumerWidget {
  final Widget child;

  /// The field is here, and not in a sidebar.
  final bool field;

  /// The field is at the window's foot, in a phone's dock: the page has all
  /// the room over it.
  final bool atFoot;

  /// What the page of the empty search starts with there.
  final WidgetBuilder? bar;

  /// The page opened from the search. Null: none is.
  final ValueListenable<PageOverSearch>? page;

  const SearchOver({
    super.key,
    required this.field,
    this.atFoot = false,
    this.bar,
    this.page,
    required this.child,
  });

  /// The field stands where the page's bar was, and stays.
  Widget _overBar(BuildContext context, Widget results) => !field || atFoot
      ? results
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const BarRoom(child: SearchField()),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: results,
              ),
            ),
          ],
        );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(globalSearchProvider, (prev, next) {
      // What was searched for is remembered as the search closes or is
      // emptied.
      if ((!next.open && (prev?.open ?? false)) ||
          ((prev?.query.isNotEmpty ?? false) && next.query.isEmpty)) {
        ref.read(recentSearchesProvider.notifier).add(prev!.query);
      }
    });
    final search = ref.watch(globalSearchProvider);
    final page = this.page;
    return page == null
        ? _layers(context, search, PageOverSearch.none)
        : ValueListenableBuilder(
            valueListenable: page,
            builder: (context, page, _) => _layers(context, search, page),
          );
  }

  Widget _layers(
    BuildContext context,
    GlobalSearchState search,
    PageOverSearch page,
  ) {
    final moving = page == PageOverSearch.moving;
    final layers = [
      ExcludeFocus(
        key: const ValueKey('pages'),
        excluding: search.open,
        child: ExcludeSemantics(
          excluding: search.open,
          // One that goes is still seen.
          child: TickerMode(enabled: !search.open || moving, child: child),
        ),
      ),
      AnimatedSwitcher(
        key: const ValueKey('over'),
        duration: FlumaelMotion.micro,
        // The ground first, then what stands on it: the names of two pages
        // are never read one over the other.
        transitionBuilder: (child, animation) => Stack(
          fit: StackFit.expand,
          children: [
            if (child is _Kept)
              IgnorePointer(
                child: FadeTransition(
                  opacity: animation.drive(
                    CurveTween(curve: const Interval(0, 0.5)),
                  ),
                  child: AnimatedOpacity(
                    opacity: child.shown ? 1 : 0,
                    duration: child.fade,
                    child: ColoredBox(color: FlumaelTokens.of(context).ground),
                  ),
                ),
              ),
            FadeTransition(
              opacity: animation.drive(
                CurveTween(curve: const Interval(0.4, 1)),
              ),
              child: child,
            ),
          ],
        ),
        child: !search.open && !search.under
            ? const SizedBox.shrink()
            // Expanded: the switcher would let it be as small as what it
            // shows, and the page under it would show around that.
            : _Kept(
                key: const ValueKey('search'),
                reachable: search.open,
                shown: search.open || moving,
                child: Container(
                  constraints: const BoxConstraints.expand(),
                  color: FlumaelTokens.of(context).ground,
                  child: _overBar(
                    context,
                    _SearchBody(
                      query: search.query.trim(),
                      field: field && !atFoot,
                      air: atFoot ? FlumaelTokens.itemGap : PageBar.air,
                      bar: atFoot ? bar : null,
                    ),
                  ),
                ),
              ),
      ),
    ];
    return Stack(
      fit: StackFit.expand,
      children: page == PageOverSearch.none ? layers : layers.reversed.toList(),
    );
  }
}

/// The search while a page opened from it is over it: still there, out of
/// reach, and unseen once the page is at rest.
class _Kept extends StatelessWidget {
  final bool reachable;
  final bool shown;
  final Widget child;

  const _Kept({
    super.key,
    required this.reachable,
    required this.shown,
    required this.child,
  });

  /// At once back, under a page that is already going.
  Duration get fade => shown ? Duration.zero : FlumaelMotion.micro;

  @override
  Widget build(BuildContext context) => Reachable(
    reachable: reachable,
    // Outside the ticker mode, or it would stop before it has faded.
    child: AnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: fade,
      child: TickerMode(enabled: shown, child: child),
    ),
  );
}

/// The suggestions, and the results that take their place once there are some:
/// until then the suggestions stay, dimmed.
class _SearchBody extends StatefulWidget {
  final String query;
  final bool field;

  /// Over it where the field is not.
  final double air;

  /// What the page of the empty search starts with; null: [air].
  final WidgetBuilder? bar;

  const _SearchBody({
    required this.query,
    required this.field,
    required this.air,
    required this.bar,
  });

  @override
  State<_SearchBody> createState() => _SearchBodyState();
}

class _SearchBodyState extends State<_SearchBody> {
  /// The results have something to show.
  ValueNotifier<bool> _ready = ValueNotifier(false);

  /// The suggestions have faded: they are not kept under the results.
  bool _gone = false;

  @override
  void didUpdateWidget(_SearchBody old) {
    super.didUpdateWidget(old);
    if (widget.query.isEmpty && old.query.isNotEmpty) {
      _gone = false;
      final gone = _ready;
      _ready = ValueNotifier(false);
      // What reads it goes with this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
    }
  }

  @override
  void dispose() {
    _ready.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searching = widget.query.isNotEmpty;
    return Stack(
      fit: StackFit.expand,
      children: [
        ValueListenableBuilder(
          valueListenable: _ready,
          builder: (context, ready, child) {
            final gone = searching && ready;
            return IgnorePointer(
              ignoring: searching,
              child: ExcludeFocus(
                excluding: searching,
                child: ExcludeSemantics(
                  excluding: searching,
                  child: AnimatedOpacity(
                    opacity: gone
                        ? 0
                        : searching
                        ? 0.55
                        : 1,
                    // A little quicker than the results, never so much that
                    // the page is empty between the two.
                    duration: FlumaelMotion.swap(
                      context,
                      gone ? FlumaelMotion.state : FlumaelMotion.swapIn,
                    ),
                    curve: FlumaelMotion.fadeCurve,
                    onEnd: () {
                      if (gone) setState(() => _gone = true);
                    },
                    child: child,
                  ),
                ),
              ),
            );
          },
          child: _gone
              ? null
              : PageBar(
                  builder:
                      widget.bar ??
                      (_) => SizedBox(
                        height: widget.field
                            ? FlumaelTokens.titleGap
                            : widget.air,
                      ),
                  child: const SearchSuggestions(),
                ),
        ),
        if (searching)
          Padding(
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: SearchResultsView(
                query: widget.query,
                top: widget.field ? 0 : widget.air,
                ready: _ready,
              ),
            ),
          ),
      ],
    );
  }
}

/// What a `/search` link lands on: it opens the search over Home and gets out
/// of the way.
class SearchEntryPage extends ConsumerStatefulWidget {
  const SearchEntryPage({super.key});

  @override
  ConsumerState<SearchEntryPage> createState() => _SearchEntryPageState();
}

class _SearchEntryPageState extends ConsumerState<SearchEntryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      GoRouter.of(context).go('/');
      ref.read(globalSearchProvider.notifier).open();
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
