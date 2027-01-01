import 'dart:math' as math;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/equal_buttons.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_text_field.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The one sheet: every choice and every confirmation opens in it. From the
/// bottom edge on a phone, in the middle of the window on a desktop — the
/// same content either way.
///
/// It opens on the root navigator — over the player, and outside the section's
/// navigator, so Esc closes it on a phone as on a desktop.
///
/// [dragToDismiss] false keeps a phone's sheet from being swiped away: the
/// bottom sheet's drag closes it with a plain `Navigator.pop`, past any
/// `PopScope` the content sets while it is busy.
Future<T?> showFlumaelSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dragToDismiss = true,
  // Material's 560, and the room round it.
  double maxWidth = 560 + 2 * FlumaelTokens.sheetPad,
}) {
  if (!context.isPhoneWindow) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: FlumaelTokens.scrim,
      // Reduce motion: a plain fade, nothing scales.
      transitionDuration: FlumaelMotion.swap(context, FlumaelMotion.sheet),
      // A tablet counts as a desktop and has a software keyboard: the card
      // centres in what the keyboard leaves.
      pageBuilder: (context, _, _) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: const EdgeInsets.all(FlumaelTokens.sheetPad),
              child: _SheetCard(
                radius: BorderRadius.circular(FlumaelTokens.radiusSheet),
                builder: builder,
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (context, a, _, child) =>
          _DesktopSheetTransition(animation: a, child: child),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: dragToDismiss,
    sheetAnimationStyle: AnimationStyle(
      duration: FlumaelMotion.move(context, FlumaelSprings.surfaceTime),
      reverseDuration: FlumaelMotion.move(context, FlumaelSprings.surfaceTime),
      curve: FlumaelSprings.surfaceCurve,
      reverseCurve: FlumaelSprings.surfaceCurve.flipped,
    ),
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: FlumaelTokens.scrim,
    // The bottom sheet does not move for the keyboard by itself, and it is
    // on the root navigator, where no Scaffold resizes: the sheet stands on
    // the keyboard's top edge, or the field and its buttons are under it.
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: _SheetCard(
        radius: const BorderRadius.vertical(
          top: Radius.circular(FlumaelTokens.radiusSheet),
        ),
        bottomInset: true,
        builder: builder,
      ),
    ),
  );
}

/// The desktop sheet's arrival: it fades in and settles from 97 %. Its curves
/// live in a State: the transition builder runs on every tick, and a curve made
/// there would never be disposed. Under reduce motion it only fades.
class _DesktopSheetTransition extends StatefulWidget {
  final Animation<double> animation;
  final Widget child;

  const _DesktopSheetTransition({required this.animation, required this.child});

  @override
  State<_DesktopSheetTransition> createState() =>
      _DesktopSheetTransitionState();
}

class _DesktopSheetTransitionState extends State<_DesktopSheetTransition> {
  late CurvedAnimation _scale;
  late CurvedAnimation _fade;
  late Animation<double> _scaleTween;

  @override
  void initState() {
    super.initState();
    _curve();
  }

  void _curve() {
    _scale = CurvedAnimation(
      parent: widget.animation,
      curve: FlumaelMotion.curve,
      reverseCurve: FlumaelMotion.reverseCurve,
    );
    _fade = CurvedAnimation(
      parent: widget.animation,
      curve: FlumaelMotion.fadeCurve,
    );
    _scaleTween = Tween(
      begin: FlumaelMotion.settleFrom,
      end: 1.0,
    ).animate(_scale);
  }

  @override
  void didUpdateWidget(_DesktopSheetTransition old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      _scale.dispose();
      _fade.dispose();
      _curve();
    }
  }

  @override
  void dispose() {
    _scale.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = FlumaelMotion.reduced(context);
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: reduced ? kAlwaysCompleteAnimation : _scaleTween,
        child: widget.child,
      ),
    );
  }
}

/// How tall a [FlumaelSheetBody] may be inside the sheet's card, so it can
/// keep its actions in view and scroll the rest.
class _SheetFrame extends InheritedWidget {
  final double maxHeight;

  const _SheetFrame({required this.maxHeight, required super.child});

  static double? maxHeightOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetFrame>()?.maxHeight;

  @override
  bool updateShouldNotify(_SheetFrame oldWidget) =>
      oldWidget.maxHeight != maxHeight;
}

class _SheetCard extends StatelessWidget {
  final BorderRadius radius;
  final bool bottomInset;
  final WidgetBuilder builder;

  const _SheetCard({
    required this.radius,
    required this.builder,
    this.bottomInset = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    // With the keyboard up the sheet stands on it, and the home indicator
    // is under the keyboard: no room for it.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final pad = bottomInset && !keyboard
        ? MediaQuery.paddingOf(context).bottom
        : 0.0;
    // From the bottom it carries a handle, and a phone's own margins.
    final padding = bottomInset
        ? EdgeInsets.fromLTRB(24, 16, 24, 24 + pad)
        : const EdgeInsets.all(FlumaelTokens.sheetPad);
    return Material(
      type: MaterialType.transparency,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        decoration: BoxDecoration(
          color: bottomInset ? t.surfaceContainerLow : t.surfaceContainerHigh,
          borderRadius: radius,
        ),
        clipBehavior: Clip.antiAlias,
        // A [FlumaelSheetBody] reads the room it has and scrolls only its
        // content, keeping its actions in view; anything else scrolls as a
        // whole, here.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (bottomInset)
              Container(
                width: 32,
                height: 4,
                margin: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  color: t.onSurfaceVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            Flexible(
              child: LayoutBuilder(
                builder: (context, constraints) => _SheetFrame(
                  // Never negative: a landscape phone with the keyboard up
                  // leaves the card little more than its own padding.
                  maxHeight: math.max(
                    0,
                    constraints.maxHeight - padding.vertical,
                  ),
                  child: SingleChildScrollView(
                    padding: padding,
                    child: FillLevel(
                      surface: bottomInset
                          ? FillSurface.sheet
                          : FillSurface.dialog,
                      child: Builder(builder: builder),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A sheet's content: a title, an optional message, whatever the
/// sheet is for ([body]), and its actions at the end.
class FlumaelSheetBody extends StatelessWidget {
  final String title;
  final String? message;
  final Widget? body;
  final List<Widget> actions;

  const FlumaelSheetBody({
    super.key,
    required this.title,
    this.message,
    this.body,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The sheet's name: what a screen reader says when it opens.
        Semantics(
          header: true,
          namesRoute: true,
          child: TitleText(title, role: TitleRole.headline),
        ),
        if (message != null) ...[
          const SizedBox(height: FlumaelTokens.titleGap),
          Text(message!, style: FlumaelTokens.bodyL(color: t.inkMuted)),
        ],
        if (body != null) ...[
          const SizedBox(height: FlumaelTokens.titleGap),
          body!,
        ],
      ],
    );
    if (actions.isEmpty) return content;
    final actionRow = Padding(
      padding: const EdgeInsets.only(top: FlumaelTokens.sheetPad),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: FlumaelTokens.inlineGap,
        runSpacing: FlumaelTokens.inlineGap,
        children: [
          ...actions.where((a) => a is! FlumaelButton),
          if (actions.any((a) => a is FlumaelButton))
            IntrinsicWidth(
              child: EqualButtons(
                children: [...actions.whereType<FlumaelButton>()],
              ),
            ),
        ],
      ),
    );
    final frame = _SheetFrame.maxHeightOf(context);
    if (frame == null || !frame.isFinite) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [content, actionRow],
      );
    }
    // In the sheet the actions stay in view: when the content is taller than
    // the room (large text, a long list of consequences), it scrolls above
    // them. At the end of a single scroll they would be under the fold with
    // nothing saying there is more.
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: frame),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(child: SingleChildScrollView(child: content)),
          actionRow,
        ],
      ),
    );
  }
}

/// What a destructive action takes with it, in figures: one row per thing,
/// its size or count on the right.
class SheetConsequences extends StatelessWidget {
  final List<(String, String)> items;

  const SheetConsequences({super.key, required this.items});

  @override
  Widget build(BuildContext context) => RowGroup(
    children: [for (final (what, much) in items) FactRow(what, much)],
  );
}

/// Asks before something is destroyed. Resolves to `true` only when the
/// destructive action was pressed. [note] is a thing to know first, and why.
Future<bool> showDestructiveConfirm(
  BuildContext context, {
  required String title,
  String? message,
  List<(String, String)> consequences = const [],
  (String, String)? note,
  String? footnote,
  required String confirmLabel,
}) async {
  final result = await showFlumaelSheet<bool>(
    context,
    builder: (context) {
      final t = FlumaelTokens.of(context);
      final l10n = AppLocalizations.of(context);
      return FlumaelSheetBody(
        title: title,
        message: message,
        body: consequences.isEmpty && footnote == null && note == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (consequences.isNotEmpty)
                    SheetConsequences(items: consequences),
                  if (note case (final what, final why))
                    RowGroup(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: SettingWords(title: what, description: why),
                        ),
                      ],
                    ),
                  if (footnote != null) ...[
                    const SizedBox(height: FlumaelTokens.controlGap),
                    Text(
                      footnote,
                      style: FlumaelTokens.meta(color: t.inkMuted),
                    ),
                  ],
                ],
              ),
        actions: [
          // The safe action has the keyboard: Enter cancels.
          FlumaelButton(
            label: l10n.commonCancel,
            style: FlumaelButtonStyle.soft,
            autofocus: true,
            onTap: () => Navigator.pop(context, false),
          ),
          FlumaelButton(
            label: confirmLabel,
            style: FlumaelButtonStyle.dangerFilled,
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      );
    },
  );
  return result == true;
}

/// Asks before something that is not destructive but worth a pause (turning
/// the equalizer on changes the audio pipeline). Resolves to `true` only
/// when the confirming action was pressed.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  String? message,
  Widget? body,
  required String confirmLabel,
  String? cancelLabel,
}) async {
  final result = await showFlumaelSheet<bool>(
    context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return FlumaelSheetBody(
        title: title,
        message: message,
        body: body,
        actions: [
          FlumaelButton(
            label: cancelLabel ?? l10n.commonCancel,
            style: FlumaelButtonStyle.soft,
            onTap: () => Navigator.pop(context, false),
          ),
          FlumaelButton(
            label: confirmLabel,
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      );
    },
  );
  return result == true;
}

/// Asks for a name. [validate] returns an error to show under the field,
/// or null to accept; the sheet stays open until the name is accepted or
/// the sheet is dismissed (which resolves to null).
///
/// [submit] runs the action itself (a network call, say) with the confirm
/// button loading meanwhile; it returns an error to show, or null when done:
/// the sheet then closes with the name. While it runs the sheet cannot be
/// dismissed, by Cancel, Esc, back, the barrier or a swipe: closing it would
/// look like "cancel" while the playlist is created anyway.
Future<String?> showTextInputSheet(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
  required String confirmLabel,
  String? Function(String value)? validate,
  Future<String?> Function(String value)? submit,
}) {
  return showFlumaelSheet<String>(
    context,
    dragToDismiss: submit == null,
    builder: (context) => _TextInputSheet(
      title: title,
      label: label,
      initial: initial,
      confirmLabel: confirmLabel,
      validate: validate,
      submit: submit,
    ),
  );
}

class _TextInputSheet extends StatefulWidget {
  final String title;
  final String label;
  final String initial;
  final String confirmLabel;
  final String? Function(String value)? validate;
  final Future<String?> Function(String value)? submit;

  const _TextInputSheet({
    required this.title,
    required this.label,
    required this.initial,
    required this.confirmLabel,
    required this.validate,
    required this.submit,
  });

  @override
  State<_TextInputSheet> createState() => _TextInputSheetState();
}

class _TextInputSheetState extends State<_TextInputSheet> {
  late final _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final value = _controller.text.trim();
    final error = widget.validate?.call(value);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final submit = widget.submit;
    if (submit != null) {
      setState(() => _busy = true);
      final failure = await submit(value);
      if (!mounted) return;
      if (failure != null) {
        setState(() {
          _busy = false;
          _error = failure;
        });
        return;
      }
    }
    if (mounted) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Busy, the sheet stays: Esc, back and the barrier all go through
    // `maybePop`, which this refuses; Cancel is disabled.
    return PopScope(
      canPop: !_busy,
      child: FlumaelSheetBody(
        title: widget.title,
        body: FlumaelTextField(
          label: widget.label,
          controller: _controller,
          autofocus: true,
          error: _error,
          enabled: !_busy,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        actions: [
          FlumaelButton(
            label: l10n.commonCancel,
            style: FlumaelButtonStyle.soft,
            onTap: _busy ? null : () => Navigator.pop(context),
          ),
          FlumaelButton(
            label: widget.confirmLabel,
            loading: _busy,
            onTap: _submit,
          ),
        ],
      ),
    );
  }
}

/// One row of a [showChoiceSheet].
class SheetChoice<T> {
  final T value;
  final String label;
  final String? subtitle;

  /// All the rows of a sheet have one, or none has.
  final IconData? icon;
  final bool enabled;

  const SheetChoice({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.enabled = true,
  });
}

/// A list to choose one from. Picking a row closes the sheet with its value;
/// dismissing it resolves to null.
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  String? message,
  required List<SheetChoice<T>> options,
  T? selected,
}) {
  return showFlumaelSheet<T>(
    context,
    builder: (context) => FlumaelSheetBody(
      title: title,
      message: message,
      body: RowGroup(
        children: [
          for (final o in options)
            ChoiceRow(
              title: o.label,
              description: o.subtitle,
              leading: switch (o.icon) {
                final icon? => IconMark(icon),
                null => null,
              },
              selected: o.value == selected,
              onTap: o.enabled ? () => Navigator.pop(context, o.value) : null,
            ),
        ],
      ),
    ),
  );
}
