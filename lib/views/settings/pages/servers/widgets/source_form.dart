import 'dart:math' as math;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/router.dart' show branchNavigatorKeys;
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/detail/beside_sheet.dart';
import 'package:flumael/shared/widgets/detail/detail_page.dart';
import 'package:flumael/shared/widgets/flumael/equal_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/shared/widgets/permissions/permission_figure.dart';
import 'package:flumael/shared/widgets/permissions/permission_pass.dart';
import 'package:flumael/shared/widgets/permissions/permission_words.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flutter/foundation.dart' show clampDouble;
import 'package:material_ui/material_ui.dart';

/// One step of adding a source, and what was chosen in it.
typedef SourcePart = ({String name, String? value});

/// The page that adds a source: on the app's colour what it is and the steps,
/// each with what was chosen in it, and on the sheet what the step asks. The
/// steps are a column beside the sheet, or bars over it on a narrow page. The
/// buttons stand at the page's foot.
class SourceForm extends StatelessWidget {
  final String type;

  /// The steps, and which one this is; past the last, the source is added.
  final List<SourcePart> parts;
  final int at;

  /// What the step asks, over its [body].
  final String? title;
  final String? line;
  final Widget body;

  /// Slivers after the body: a list that can be long.
  final Widget? list;
  final String? error;

  /// At the start of the buttons' line: another way, or what is chosen.
  final Widget? beside;
  final String submitLabel;

  /// Null: nothing to submit yet.
  final VoidCallback? onSubmit;

  /// The button waits.
  final bool busy;

  /// Something is waited for, the button or not.
  final bool working;

  /// Gives up what is being waited for, and stays on the form; null while it
  /// cannot be.
  final VoidCallback? onStop;

  /// The step before; null on the first one, which is left instead.
  final VoidCallback? onBack;

  /// Whether the page can be cancelled: not once the server is added.
  final bool cancellable;

  /// The source is added: its name, and what follows.
  final (String, String)? added;

  /// Once that was shown.
  final VoidCallback? onAdded;

  /// A permission of the system's: while it is shown it takes the place of
  /// the question and of its buttons.
  final PermissionPass? pass;

  /// Back from it to the question; null: the page is left.
  final VoidCallback? onPassLeft;

  /// The way without it, once it was refused.
  final (String label, VoidCallback onTap)? without;

  const SourceForm({
    super.key,
    required this.type,
    required this.parts,
    required this.at,
    this.title,
    this.line,
    required this.body,
    this.list,
    this.error,
    this.beside,
    required this.submitLabel,
    required this.onSubmit,
    required this.busy,
    this.working = false,
    this.onStop,
    this.onBack,
    this.cancellable = true,
    this.added,
    this.onAdded,
    this.pass,
    this.onPassLeft,
    this.without,
  });

  /// From here the steps stand beside the sheet, and the least height they
  /// take.
  static const double _besideFrom = 760;
  static const double _least = 480;

  /// Under this the buttons go with the page: they would take too much of it.
  static const double _footFrom = 420;

  PassStage? get _stage => switch (pass?.stage) {
    _ when added != null => null,
    PassStage.open when !busy => null,
    final stage => stage,
  };
  bool get _waits => switch (_stage) {
    null || PassStage.open => busy,
    final stage => stage == PassStage.asking,
  };

  @override
  Widget build(BuildContext context) => pass == null
      ? _build(context)
      : ListenableBuilder(
          listenable: pass!,
          builder: (context, _) => PopScope(
            // Back from it is back to the form.
            canPop: _stage == null || onPassLeft == null,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) onPassLeft?.call();
            },
            child: _build(context),
          ),
        );

  Widget _build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final beside =
        size.width >= _besideFrom * math.max(1, scale) && size.height >= _least;
    final steps = _Steps(
      type: type,
      parts: parts,
      at: at,
      working: _stage == null ? busy || working : _waits,
      beside: beside,
    );
    final sheet = Builder(
      builder: (context) => _sheet(
        context,
        steps: beside ? null : steps,
        stands: size.height >= _footFrom,
      ),
    );
    if (!beside) return sheet;
    return BesideSheet(
      column: clampDouble(size.width * 0.36, 272, 340),
      head: steps,
      sheet: sheet,
    );
  }

  Widget _sheet(
    BuildContext context, {
    required Widget? steps,
    required bool stands,
  }) {
    // Beside the steps the sheet is narrow, but not a phone's.
    final foot = added == null
        ? _foot(context, wide: steps == null || context.isWide)
        : null;
    final page = PageScroll(
      head: steps == null ? null : PageHead(cover: null, child: steps),
      air: steps == null ? PageInset.of(context) : null,
      slivers: [
        PageSliver(
          child: _FromTop(
            step: _stage == null ? at : -1 - at,
            child: AnimatedSwitcher(
              duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
              layoutBuilder: (now, before) => Stack(
                alignment: Alignment.topCenter,
                children: [...before, ?now],
              ),
              child: KeyedSubtree(
                key: ValueKey((at, added != null, _stage != null)),
                child: _stage != null
                    ? _permission(context)
                    : added == null
                    ? _question(context)
                    : _Added(added!, onAdded),
              ),
            ),
          ),
        ),
        if (added == null && _stage == null) ?list,
        if (!stands && foot != null)
          PageSliver(
            child: Padding(
              padding: const EdgeInsets.only(
                top: FlumaelTokens.sectionGapDense,
              ),
              child: foot,
            ),
          ),
      ],
    );
    return Scaffold(
      body: !stands || foot == null
          ? page
          : Builder(
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeBottom: true,
                      child: page,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      PageInset.of(context),
                      FlumaelTokens.controlGap,
                      PageInset.of(context),
                      PageInset.of(context) +
                          MediaQuery.paddingOf(context).bottom,
                    ),
                    child: foot,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _permission(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final pass = this.pass!;
    final line = pass.line(l10n, deviceKind(context));
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(pass.title(l10n)),
          if (line != null) ...[
            const SizedBox(height: FlumaelTokens.subtitleGap),
            Text(line, style: FlumaelTokens.body(color: t.inkMuted)),
          ],
          const SizedBox(height: FlumaelTokens.titleGap),
          PermissionFigure(stage: _stage!, what: pass.what, type: type),
        ],
      ),
    );
  }

  Widget _question(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) SectionHeader(title!),
        if (line != null) ...[
          const SizedBox(height: FlumaelTokens.subtitleGap),
          Text(line!, style: FlumaelTokens.body(color: t.inkMuted)),
        ],
        if (title != null) const SizedBox(height: FlumaelTokens.titleGap),
        body,
        if (error != null) ...[
          const SizedBox(height: FlumaelTokens.itemGap),
          Semantics(
            liveRegion: true,
            child: NoteBox(error!, icon: AppIcons.error, danger: true),
          ),
        ],
      ],
    );
  }

  Widget _foot(BuildContext context, {required bool wide}) {
    final l10n = AppLocalizations.of(context);
    final asks = _stage != null;
    final busy = _waits;
    final beside = !asks
        ? this.beside
        : _stage != PassStage.refused || without == null
        ? null
        : FlumaelButton(
            label: without!.$1,
            style: FlumaelButtonStyle.soft,
            expand: !wide,
            size: wide ? ControlSize.m : ControlSize.l,
            onTap: without!.$2,
          );
    final submit = FlumaelButton(
      label: asks ? pass!.action(l10n) : submitLabel,
      loading: busy,
      expand: !wide,
      size: wide ? ControlSize.m : ControlSize.l,
      onTap: asks ? pass!.press : onSubmit,
    );
    // The system's question is the only way on: nothing else is offered.
    if (_stage == PassStage.explain || _stage == PassStage.asking) {
      return wide ? EqualButtons(children: [submit]) : submit;
    }
    final stop = busy ? onStop : null;
    // A phone has the bar's own arrow.
    final leaves =
        stop != null ||
        !context.isPhoneWindow && (onBack != null || cancellable);
    final leave = leaves
        ? FlumaelButton(
            label: stop == null && onBack != null
                ? l10n.commonBack
                : l10n.commonCancel,
            style: FlumaelButtonStyle.soft,
            expand: !wide,
            size: wide ? ControlSize.m : ControlSize.l,
            onTap: busy ? stop : onBack ?? () => Navigator.of(context).pop(),
          )
        : null;
    if (!wide) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FlumaelTokens.inlineGap,
        children: [?beside, submit, ?leave],
      );
    }
    final buttons = EqualButtons(children: [?leave, submit]);
    if (beside == null) return buttons;
    return OverflowBar(
      alignment: MainAxisAlignment.spaceBetween,
      overflowAlignment: OverflowBarAlignment.end,
      spacing: FlumaelTokens.itemGap,
      overflowSpacing: FlumaelTokens.controlGap,
      children: [
        beside,
        IntrinsicWidth(child: buttons),
      ],
    );
  }
}

/// Takes the page back to its top when the [step] changes: the next one begins
/// there, wherever the one before was left.
class _FromTop extends StatefulWidget {
  final int step;
  final Widget child;

  const _FromTop({required this.step, required this.child});

  @override
  State<_FromTop> createState() => _FromTopState();
}

class _FromTopState extends State<_FromTop> {
  @override
  void didUpdateWidget(_FromTop old) {
    super.didUpdateWidget(old);
    if (old.step == widget.step) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.maybeOf(context)?.position.jumpTo(0);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// What is being added, and how far it is.
class _Steps extends StatelessWidget {
  final String type;
  final List<SourcePart> parts;
  final int at;
  final bool working;
  final bool beside;

  const _Steps({
    required this.type,
    required this.parts,
    required this.at,
    required this.working,
    required this.beside,
  });

  bool get _done => at >= parts.length;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final title = sourceTitle(l10n, type);
    final where = _done
        ? null
        : l10n.settingsAddAt(at + 1, parts.length, parts[at].name);
    if (!beside) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FlumaelTokens.itemGap,
        children: [
          Row(
            spacing: FlumaelTokens.itemGap,
            children: [
              _Ringed(type: type, size: 72, working: working, done: _done),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    DetailTitle(title),
                    if (parts.length > 1)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          where ?? '',
                          style: FlumaelTokens.body(color: t.inkMuted),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (parts.length > 1)
            Row(
              spacing: FlumaelTokens.inlineGap,
              children: [
                for (final (i, _) in parts.indexed)
                  Expanded(
                    child: AnimatedContainer(
                      duration: FlumaelMotion.swap(
                        context,
                        FlumaelMotion.swapIn,
                      ),
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= at ? t.primary : t.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      );
    }
    final inset = PageInset.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(vertical: inset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: FlumaelTokens.itemGap,
              children: [
                _Ringed(type: type, size: 96, working: working, done: _done),
                // The column is a phone's page: its title is too.
                MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    size: Size(340, MediaQuery.sizeOf(context).height),
                  ),
                  child: DetailTitle(title),
                ),
              ],
            ),
          ),
          const SizedBox(height: FlumaelTokens.sectionGapDense),
          // One alone says nothing that the page does not.
          if (parts.length > 1)
            for (final (i, part) in parts.indexed)
              Padding(
                // A step's number is on the line of the mark.
                padding: EdgeInsets.symmetric(
                  horizontal: inset - FlumaelTokens.inlineGap,
                ),
                child: _Step(part: part, number: i + 1, at: at),
              ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final SourcePart part;
  final int number;
  final int at;

  const _Step({required this.part, required this.number, required this.at});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final done = number <= at;
    final now = number == at + 1;
    final value = done ? part.value : null;
    final fill = done || now ? t.primary : t.surfaceContainerHighest;
    final ink = done || now ? t.onPrimary : t.inkMuted;
    final length = FlumaelMotion.swap(context, FlumaelMotion.swapIn);
    return Semantics(
      selected: now,
      container: true,
      child: AnimatedContainer(
        duration: length,
        padding: const EdgeInsets.all(FlumaelTokens.inlineGap),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: now
              ? t.surfaceContainerHighest
              : t.surfaceContainerHighest.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(32),
        ),
        child: Row(
          spacing: FlumaelTokens.controlGap,
          children: [
            AnimatedContainer(
              duration: length,
              width: FlumaelTokens.controlL,
              height: FlumaelTokens.controlL,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
              child: AnimatedSwitcher(
                duration: length,
                child: done
                    ? Icon(AppIcons.check, size: 24, color: ink)
                    : Text(
                        '$number',
                        textScaler: TextScaler.noScaling,
                        style: FlumaelTokens.titleS(color: ink),
                      ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    part.name,
                    style: FlumaelTokens.labelL(
                      color: done || now ? t.ink : t.inkMuted,
                    ),
                  ),
                  if (value != null && value.isNotEmpty)
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FlumaelTokens.meta(color: t.inkMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The source's mark, with a ring that turns round it while it is waited for
/// and closes when it is there.
class _Ringed extends StatelessWidget {
  final String type;
  final double size;
  final bool working;
  final bool done;

  const _Ringed({
    required this.type,
    required this.size,
    required this.working,
    required this.done,
  });

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        ServerMark(type, size: size),
        if (working || done)
          Positioned.fill(
            left: -6,
            top: -6,
            right: -6,
            bottom: -6,
            child: ExcludeSemantics(child: _Ring(done: done)),
          ),
      ],
    ),
  );
}

class _Ring extends StatelessWidget {
  final bool done;

  const _Ring({required this.done});

  @override
  Widget build(BuildContext context) => CircularProgressIndicator(
    value: done
        ? 1
        : FlumaelMotion.reduced(context)
        ? 0.25
        : null,
    strokeWidth: 4,
    color: FlumaelTokens.of(context).primary,
    backgroundColor: Colors.transparent,
  );
}

/// The source is there: a ring closes round a tick, and the page goes on by
/// itself.
class _Added extends StatefulWidget {
  final (String, String) words;
  final VoidCallback? onShown;

  const _Added(this.words, this.onShown);

  @override
  State<_Added> createState() => _AddedState();
}

class _AddedState extends State<_Added> with SingleTickerProviderStateMixin {
  late final AnimationController _run =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1100),
      )..addStatusListener((s) {
        if (s.isCompleted) widget.onShown?.call();
      });
  late final Animation<double> _ring = CurvedAnimation(
    parent: _run,
    curve: const Interval(0, 0.45, curve: FlumaelMotion.curve),
  );
  late final Animation<double> _tick = CurvedAnimation(
    parent: _run,
    curve: const Interval(0.25, 0.6, curve: FlumaelMotion.curve),
  );

  @override
  void initState() {
    super.initState();
    _run.forward();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final still = FlumaelMotion.reduced(context);
    final (title, line) = widget.words;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: EdgeInsets.only(
          top: math.min(160, MediaQuery.sizeOf(context).height * 0.16),
        ),
        child: Column(
          children: [
            SizedBox.square(
              dimension: 152,
              child: AnimatedBuilder(
                animation: _run,
                builder: (context, child) => CircularProgressIndicator(
                  value: still ? 1 : _ring.value,
                  strokeWidth: 5,
                  color: t.primary,
                  backgroundColor: t.surfaceContainerHigh,
                  semanticsLabel: title,
                ),
              ),
            ).withTick(
              ScaleTransition(
                scale: still ? kAlwaysCompleteAnimation : _tick,
                child: Icon(AppIcons.check, size: 72, color: t.primary),
              ),
            ),
            const SizedBox(height: FlumaelTokens.sectionGapDense),
            Text(
              title,
              textAlign: TextAlign.center,
              style: FlumaelTokens.titleL(color: t.ink),
            ),
            const SizedBox(height: FlumaelTokens.subtitleGap),
            Text(
              line,
              textAlign: TextAlign.center,
              style: FlumaelTokens.bodyL(color: t.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}

extension on Widget {
  Widget withTick(Widget tick) =>
      Stack(alignment: Alignment.center, children: [this, tick]);
}

/// Leaves the form for Home, at its first page: the source just added is
/// the one in use, and a page open there was another one's.
void leaveForHome(BuildContext context) {
  final go = context.getInheritedWidgetOfExactType<PageOpener>()?.go;
  Navigator.of(context).pop();
  branchNavigatorKeys.first.currentState?.popUntil((r) => r.isFirst);
  go?.call('/');
}
