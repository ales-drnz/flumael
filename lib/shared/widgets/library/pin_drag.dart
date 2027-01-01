import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/pins/pins_controller.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/library/entity_words.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An album or a playlist on its way to the pinned ones, or to the queue.
class DraggedItem {
  final MediaEntity item;

  /// It is of a room host's library: only the room's queue takes it.
  final bool host;
  const DraggedItem(this.item, {this.host = false});
}

/// The cover or the row of an album or a playlist, which the pointer drags to
/// the pinned ones of the sidebar or to the player. A finger scrolls what is
/// under it, and has both in the menu.
class PinDrag extends ConsumerWidget {
  final MediaEntity item;

  /// The way the drag begins; null: any. A list keeps up and down for itself.
  final Axis? affinity;
  final Widget child;

  const PinDrag({
    super.key,
    required this.item,
    this.affinity = Axis.horizontal,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final host = watchHostLibrary(context, ref) != null;
    if (!PinsController.canPin(item) ||
        !PageOpener.hasSidebar(context) ||
        host && !ref.watch(roomControlsProvider.select((c) => c.canAdd))) {
      return child;
    }
    return _PointerDraggable(
      affinity: affinity,
      data: DraggedItem(item, host: host),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      // Over the sidebar and the player too.
      rootOverlay: true,
      feedback: TokenScope(
        tokens: FlumaelTokens.of(context),
        child: DragPile(items: [item]),
      ),
      child: child,
    );
  }
}

class _PointerDraggable extends Draggable<DraggedItem> {
  const _PointerDraggable({
    super.affinity,
    super.data,
    super.dragAnchorStrategy,
    super.rootOverlay,
    required super.feedback,
    required super.child,
  });

  static const _pointers = {PointerDeviceKind.mouse, PointerDeviceKind.stylus};

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) =>
      (affinity == Axis.horizontal
            ? HorizontalMultiDragGestureRecognizer(supportedDevices: _pointers)
            : ImmediateMultiDragGestureRecognizer(supportedDevices: _pointers))
        ..onStart = onStart;
}

/// Up to three covers one over the other under the pointer, and how many
/// items they stand for.
class DragPile extends ConsumerWidget {
  final List<MediaEntity> items;

  const DragPile({super.key, required this.items});

  static const double _step = 8;
  static const double _ring = 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final server = ref.watch(currentServerIdProvider);
    final shown = items.take(3).toList();
    final radius = artworkBorderRadius(EntityRow.coverSize);
    final side =
        EntityRow.coverSize + 2 * _ring + _step * math.max(0, shown.length - 1);
    return Padding(
      // Clear of the pointer.
      padding: const EdgeInsets.only(left: 16, top: 12),
      child: SizedBox(
        width: side + 10,
        height: side + 10,
        child: Stack(
          children: [
            for (final (i, item) in shown.indexed.toList().reversed)
              Positioned(
                left: i * _step,
                top: i * _step,
                child: Container(
                  padding: const EdgeInsets.all(_ring),
                  decoration: BoxDecoration(
                    color: t.surfaceContainer,
                    borderRadius: BorderRadius.circular(radius + _ring),
                  ),
                  child: CommonImage(
                    artwork: item.toArtworkRef(server),
                    placeholderIcon: entityIcon(item),
                    width: EntityRow.coverSize,
                    height: EntityRow.coverSize,
                  ),
                ),
              ),
            if (items.length > 1)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  height: 24,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: t.primary,
                    borderRadius: BorderRadius.circular(FlumaelShape.m),
                  ),
                  child: Text(
                    '${items.length}',
                    style: FlumaelTokens.figures(
                      size: 13,
                      color: t.onPrimary,
                    ).copyWith(decoration: TextDecoration.none),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
