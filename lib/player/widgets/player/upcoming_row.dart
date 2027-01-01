import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/widgets/player/queue_row.dart';
import 'package:flumael/player/widgets/player/room_adders.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/leaving_rows.dart';
import 'package:flumael/shared/widgets/library/remove_swipe.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart' show RendererBinding;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Under each row, its last one too: a leaving row takes its gap with it.
const queueRowGap = EdgeInsets.only(bottom: FlumaelTokens.segmentGap);

/// Round a row held over the others: it is whole, and one tone nearer. It is
/// drawn in the overlay, which has neither the player's colours nor its list.
class HeldRow extends InheritedWidget {
  const HeldRow({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HeldRow>() != null;

  @override
  bool updateShouldNotify(HeldRow old) => false;
}

/// A track still to come: the shared row, plus its drag handle and, for a
/// mouse, its ×; swipe to remove on touch, Delete and Alt+↑/↓ on the keyboard,
/// and the same three as a screen reader's actions.
class UpcomingRow extends StatelessWidget {
  final PlayableTrack track;
  final int index;
  final RowPlace place;
  final FocusNode focusNode;
  final VoidCallback? onTap;
  final VoidCallback onRemove;

  /// Over the row, which begins a part of the list.
  final String? heading;

  /// Removed by a swipe, which has already closed its place; null: as
  /// [onRemove].
  final VoidCallback? onSwiped;

  /// Swiped away, but gone from the list before its place closed.
  final VoidCallback? onSwipeCut;

  /// How it comes into the list; null: it was there.
  final RowArrival? arrival;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  /// False for a room guest without the queue permission: no ×, no
  /// handle, no swipe, no keys — the row as it is.
  final bool editable;
  final RoomMember? adder;

  /// Folding away ([LeavingRows]): drawn as it was, but not a control: no
  /// swipe, keys or actions.
  final bool leaving;

  const UpcomingRow({
    required super.key,
    required this.track,
    required this.index,
    required this.place,
    this.heading,
    required this.focusNode,
    required this.editable,
    this.leaving = false,
    this.adder,
    required this.onTap,
    required this.onRemove,
    this.onSwiped,
    this.onSwipeCut,
    this.arrival,
    this.onMoveUp,
    this.onMoveDown,
  });

  @override
  Widget build(BuildContext context) {
    final row = _ArrivingRow(arrival: arrival, child: _row(context));
    final heading = this.heading;
    if (heading == null) return row;
    return Builder(
      // Held, the row is alone, at the foot of the place it had.
      builder: (context) => HeldRow.of(context)
          ? Align(alignment: Alignment.bottomCenter, child: row)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(
                    top: FlumaelTokens.sectionGapDense,
                    bottom: FlumaelTokens.controlGap,
                  ),
                  child: SectionHeader(heading, role: TitleRole.group),
                ),
                row,
              ],
            ),
    );
  }

  Widget _queueRow(Widget Function(Widget? length) end) => Builder(
    builder: (context) {
      final held = HeldRow.of(context);
      return QueueRow(
        track: track,
        onTap: onTap,
        focusNode: focusNode,
        place: held ? RowPlace.only : place,
        color: held ? FlumaelTokens.of(context).surfaceContainerHighest : null,
        end: end,
      );
    },
  );

  Widget _row(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final up = onMoveUp;
    final down = onMoveDown;
    if (!editable || leaving) {
      return Padding(
        padding: queueRowGap,
        child: editable
            ? _RowTools(
                builder: (tools) => _queueRow(
                  (length) => _RowEnd(
                    tools: tools,
                    adder: adder,
                    length: length,
                    handle: const _Handle(),
                  ),
                ),
              )
            : _queueRow((length) => AddedLength(adder, length: length)),
      );
    }
    return RemoveSwipe(
      // With the row, whose place in the list changes when one above it goes:
      // a finger on it would lose it.
      key: GlobalObjectKey(focusNode),
      corners: place.corners(FlumaelShape.l),
      gap: queueRowGap,
      onRemoved: onSwiped ?? onRemove,
      onCut: onSwipeCut,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): ?up,
          const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): ?down,
          const SingleActivator(LogicalKeyboardKey.delete): onRemove,
          const SingleActivator(LogicalKeyboardKey.backspace): onRemove,
        },
        child: ControlActions(
          actions: {
            CustomSemanticsAction(label: l10n.queueMoveUp): ?up,
            CustomSemanticsAction(label: l10n.queueMoveDown): ?down,
            CustomSemanticsAction(label: l10n.queueRemove): onRemove,
          },
          child: _RowTools(
            focusNode: focusNode,
            builder: (tools) => _queueRow(
              (length) => _RowEnd(
                tools: tools,
                adder: adder,
                length: length,
                onRemove: onRemove,
                handle: ReorderableDragStartListener(
                  index: index,
                  child: const _Handle(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the end of a row shows of its × and its handle: with a mouse nothing
/// ([mouse]) until the row is under the pointer, has the keyboard or is
/// dragged ([shown]), and for a finger the handle alone.
typedef _Tools = ({bool mouse, bool shown, bool known});

class _RowTools extends StatefulWidget {
  /// Null: a drawing, which never shows more.
  final FocusNode? focusNode;
  final Widget Function(_Tools tools) builder;

  const _RowTools({this.focusNode, required this.builder});

  @override
  State<_RowTools> createState() => _RowToolsState();
}

class _RowToolsState extends State<_RowTools> {
  late final Listenable _changes = Listenable.merge([
    RendererBinding.instance.mouseTracker,
    widget.focusNode,
  ]);
  bool _hovered = false;

  /// Shown once: until then a row holds nothing that moves.
  bool _known = false;

  void _hover(bool hovered) {
    if (widget.focusNode != null) setState(() => _hovered = hovered);
  }

  @override
  Widget build(BuildContext context) {
    final held = HeldRow.of(context);
    return MouseRegion(
      onEnter: (_) => _hover(true),
      onExit: (_) => _hover(false),
      child: ListenableBuilder(
        listenable: _changes,
        builder: (context, _) {
          final shown =
              held || _hovered || (widget.focusNode?.hasFocus ?? false);
          _known |= shown;
          return widget.builder((
            mouse: RendererBinding.instance.mouseTracker.mouseIsConnected,
            shown: shown,
            known: _known,
          ));
        },
      ),
    );
  }
}

/// Who added a song, and its length.
class AddedLength extends StatelessWidget {
  final RoomMember? adder;
  final Widget? length;

  const AddedLength(this.adder, {super.key, required this.length});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      RoomAdderMark(member: adder),
      ?length,
    ],
  );
}

/// The end of a row that can be moved and removed. The × and the handle come
/// in the place of the length, which leaves them the room: the name never
/// moves for them.
class _RowEnd extends StatelessWidget {
  final _Tools tools;
  final RoomMember? adder;
  final Widget? length;

  /// Null: the row is on its way out.
  final VoidCallback? onRemove;
  final Widget handle;

  const _RowEnd({
    required this.tools,
    required this.adder,
    required this.length,
    this.onRemove,
    required this.handle,
  });

  static const double _room = 2 * FlumaelTokens.controlS;

  @override
  Widget build(BuildContext context) {
    if (!tools.mouse) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AddedLength(adder, length: length),
          handle,
        ],
      );
    }
    final remove = onRemove;
    return AddedLength(
      adder,
      length: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: _room),
        child: !tools.known || remove == null
            ? Align(
                alignment: Alignment.centerRight,
                widthFactor: 1,
                heightFactor: 1,
                child: length,
              )
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: tools.shown ? 1 : 0),
                duration: FlumaelMotion.micro,
                builder: (context, shown, child) => Stack(
                  alignment: Alignment.centerRight,
                  children: [
                    if (length != null)
                      Opacity(
                        opacity: 1 - shown,
                        alwaysIncludeSemantics: true,
                        child: length,
                      ),
                    Opacity(opacity: shown, child: child),
                  ],
                ),
                child: IgnorePointer(
                  ignoring: !tools.shown,
                  child: ExcludeFocus(
                    excluding: !tools.shown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _RemoveButton(onTap: remove),
                        handle,
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _RemoveButton extends StatelessWidget {
  final VoidCallback onTap;

  const _RemoveButton({required this.onTap});

  @override
  Widget build(BuildContext context) => FlumaelIconButton(
    icon: AppIcons.close,
    size: FlumaelTokens.controlS,
    iconSize: 18,
    color: FlumaelTokens.of(context).inkMuted,
    tooltip: AppLocalizations.of(context).queueRemove,
    onTap: onTap,
  );
}

/// Where a row is held to be moved.
class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.grab,
    child: SizedBox(
      width: 32,
      height: FlumaelTokens.controlM,
      child: Align(
        alignment: Alignment.centerRight,
        child: Icon(
          AppIcons.drag_handle,
          size: 20,
          color: FlumaelTokens.of(context).inkMuted,
        ),
      ),
    ),
  );
}

/// A new row's way in: its place opens and it fades in ([unfold]), or, one of
/// many, it only fades.
enum RowArrival { unfold, fade }

/// The way back of [LeavingRow]. Only a row that arrives has a controller; it
/// arrives once, whatever it is told later.
class _ArrivingRow extends StatefulWidget {
  final RowArrival? arrival;
  final Widget child;

  const _ArrivingRow({required this.arrival, required this.child});

  @override
  State<_ArrivingRow> createState() => _ArrivingRowState();
}

class _ArrivingRowState extends State<_ArrivingRow>
    with SingleTickerProviderStateMixin {
  late final RowArrival? _arrival = widget.arrival;
  AnimationController? _c;
  CurvedAnimation? _in;

  @override
  void initState() {
    super.initState();
    if (_arrival == null) return;
    final c = _c = AnimationController(
      vsync: this,
      duration: FlumaelMotion.swapIn,
    )..forward();
    _in = CurvedAnimation(parent: c, curve: FlumaelMotion.curve);
  }

  @override
  void dispose() {
    _in?.dispose();
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return widget.child;
    final faded = FadeTransition(opacity: c, child: widget.child);
    return _arrival == RowArrival.fade
        ? faded
        : SizeTransition(
            sizeFactor: _in!,
            alignment: Alignment.topCenter,
            child: faded,
          );
  }
}
