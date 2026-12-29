import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/widgets/shell_section.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The container of a [StatefulShellRoute]'s branches, which move as
/// every other change of section ([SectionRun]) instead of being hard-swapped as
/// `indexedStack` does. From a sidebar, whose sections stand one over the other,
/// they only fade. Used via
/// `StatefulShellRoute(navigatorContainerBuilder: ...)` in the router.
///
/// State preservation is identical to the stock IndexedStack: every
/// branch Navigator stays in the tree. Inactive branches are kept
/// [Offstage] once they are gone: not painted, and with the size
/// and the [MediaQuery] they had, or a pane that moves would lay all of them
/// out in every frame. They take the ones of now as they come back.
/// Their tickers are disabled the whole time they're inactive, which also
/// tells their pages to sit out a change of colour (`PageColours`).
class AnimatedBranchContainer extends StatefulWidget {
  final int currentIndex;
  final List<Widget> children;

  const AnimatedBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  @override
  State<AnimatedBranchContainer> createState() =>
      _AnimatedBranchContainerState();
}

class _AnimatedBranchContainerState extends State<AnimatedBranchContainer>
    with SingleTickerProviderStateMixin, SectionRunning {
  /// The branch that is going, until nothing of it is seen.
  int? _leaving;

  @override
  void initState() {
    super.initState();
    run.progress.addListener(() {
      if (_leaving != null && run.leaving.opacity <= 0) {
        setState(() => _leaving = null);
      }
    });
  }

  @override
  void didUpdateWidget(AnimatedBranchContainer old) {
    super.didUpdateWidget(old);
    final (from, to) = (old.currentIndex, widget.currentIndex);
    if (from == to) return;
    // One that was still going is gone.
    _leaving = null;
    final beside = !PageOpener.hasSidebar(context);
    if (change(
      beside ? placeOfBranch(from) : null,
      beside ? placeOfBranch(to) : null,
    )) {
      _leaving = from;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final (i, child) in widget.children.indexed)
        _Branch(
          run: run,
          active: i == widget.currentIndex,
          leaving: i == _leaving,
          child: child,
        ),
    ],
  );
}

class _Branch extends StatefulWidget {
  final SectionRun run;
  final bool active;
  final bool leaving;
  final Widget child;

  const _Branch({
    required this.run,
    required this.active,
    required this.leaving,
    required this.child,
  });

  @override
  State<_Branch> createState() => _BranchState();
}

class _BranchState extends State<_Branch> {
  /// What the window was when the branch was last on screen.
  MediaQueryData? _window;

  @override
  Widget build(BuildContext context) {
    final offstage = !widget.active && !widget.leaving;
    final now = MediaQuery.of(context);
    final window = offstage ? _window ??= now : _window = now;
    return Offstage(
      offstage: offstage,
      child: IgnorePointer(
        ignoring: !widget.active,
        child: SectionMoves(
          run: widget.run,
          leaves: widget.leaving,
          child: TickerMode(
            enabled: widget.active,
            child: _KeptSize(
              kept: offstage,
              child: MediaQuery(data: window, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// While [kept] its child stays laid out as it last was, whatever the room is
/// now.
class _KeptSize extends SingleChildRenderObjectWidget {
  final bool kept;

  const _KeptSize({required this.kept, super.child});

  @override
  _RenderKeptSize createRenderObject(BuildContext context) =>
      _RenderKeptSize(kept);

  @override
  void updateRenderObject(BuildContext context, _RenderKeptSize renderObject) =>
      renderObject.kept = kept;
}

class _RenderKeptSize extends RenderProxyBox {
  _RenderKeptSize(this._kept);

  BoxConstraints? _last;

  bool _kept;
  set kept(bool value) {
    if (value == _kept) return;
    _kept = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final room = _kept ? _last ?? constraints : constraints;
    _last = room;
    child?.layout(room);
    size = constraints.biggest;
  }
}
