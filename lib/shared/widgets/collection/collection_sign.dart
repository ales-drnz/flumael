import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/glyph_swap.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What adding [entity] is called.
String collectionAddLabel(AppLocalizations l10n, MediaEntity entity) =>
    entity.type == MediaItemType.artist
    ? l10n.collectionAddArtist
    : l10n.collectionAddTo;

/// Adds [entity] and says so, where no sign on a cover does.
void addToCollection(BuildContext context, WidgetRef ref, MediaEntity entity) {
  final controller = ref.read(collectionProvider.notifier);
  unawaited(controller.add(entity));
  showAppMessage(
    ScaffoldMessenger.maybeOf(context),
    entity.type == MediaItemType.artist
        ? AppLocalizations.of(context).collectionArtistIsIn(entity.name)
        : AppLocalizations.of(context).collectionIsIn(entity.name),
    onUndo: () => controller.remove(entity),
  );
}

void removeFromCollection(
  BuildContext context,
  WidgetRef ref,
  MediaEntity entity,
) {
  final before = ref.read(collectionProvider);
  final controller = ref.read(collectionProvider.notifier);
  unawaited(controller.remove(entity));
  showAppMessage(
    ScaffoldMessenger.maybeOf(context),
    AppLocalizations.of(context).collectionIsOut(entity.name),
    onUndo: () => controller.put(before),
  );
}

/// When a plus is seen. A check always is.
enum SignShow {
  /// Under the pointer alone: where much else is on the page, and what it opens
  /// has a plus of its own.
  quiet,

  /// Also at rest where there is no pointer: a place one adds from.
  adding,
}

/// Whether there is a pointer that can be over things.
class PointerPresence extends StatelessWidget {
  final Widget Function(BuildContext context, bool pointer) builder;

  const PointerPresence({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final tracker = RendererBinding.instance.mouseTracker;
    return ListenableBuilder(
      listenable: tracker,
      builder: (context, _) => builder(context, tracker.mouseIsConnected),
    );
  }
}

/// On a cover's top corner, clear of the mark of what plays at the bottom: a
/// check on what is in the Library, and on what is not a plus when [show] says.
/// The one that is in is squared like every control that is on, its corner
/// concentric with the cover's.
class CollectionSign extends ConsumerWidget {
  final MediaEntity entity;
  final SignShow show;

  /// The pointer or the keyboard is on the cover.
  final bool active;

  /// On an artist's round picture it stands on the edge.
  final bool circle;

  /// In place of adding it.
  final VoidCallback? onAdd;

  const CollectionSign({
    super.key,
    required this.entity,
    this.show = SignShow.quiet,
    this.active = false,
    this.circle = false,
    this.onAdd,
  });

  static const double size = 32;
  static const double inset = FlumaelTokens.inlineGap;

  /// Its place in the box of a cover.
  static Widget place({required bool circle, required Widget child}) =>
      LayoutBuilder(
        builder: (context, c) {
          // Where the circle's edge is halfway between the top and the side.
          final at = circle
              ? c.maxWidth * (1 - math.sqrt1_2) / 2 - size / 2
              : inset;
          return Stack(
            clipBehavior: Clip.none,
            children: [PositionedDirectional(top: at, end: at, child: child)],
          );
        },
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(collectingProvider)) return const SizedBox.shrink();
    final has = ref.watch(collectionProvider.select((c) => c.says(entity)));
    if (has == null) return const SizedBox.shrink();
    return PointerPresence(
      builder: (context, pointer) => _sign(
        context,
        ref,
        on: has,
        shown: has || active || (!pointer && show == SignShow.adding),
      ),
    );
  }

  Widget _sign(
    BuildContext context,
    WidgetRef ref, {
    required bool on,
    required bool shown,
  }) {
    // The same on a page and on a card in a cover's colour.
    final t = FlumaelTokens.page(context);
    final label = on
        ? AppLocalizations.of(context).collectionRemove
        : collectionAddLabel(AppLocalizations.of(context), entity);
    final ink = on ? t.onPrimary : FlumaelTokens.onCoverVeil;
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeFocus(
        excluding: !shown,
        child: ExcludeSemantics(
          excluding: !shown,
          child: AnimatedOpacity(
            opacity: shown ? 1 : 0,
            duration: FlumaelMotion.micro,
            child: Pressable(
              onTap: () => !on && onAdd != null
                  ? onAdd!()
                  : ref.read(collectionProvider.notifier).toggle(entity),
              toggled: on,
              semanticLabel: '$label, ${entity.name}',
              shape: on
                  ? const ControlShape.rounded(FlumaelShape.cover - inset)
                  : const ControlShape.pill(),
              pressedShape: const ControlShape.rounded(FlumaelShape.s),
              // On the page beside a round picture the veil would be a hole.
              fill: on
                  ? t.primary
                  : circle
                  ? FlumaelTokens.pageVeil
                  : FlumaelTokens.coverVeil,
              overlayColor: ink,
              child: SizedBox.square(
                dimension: size,
                child: Center(
                  child: GlyphSwap(
                    on ? AppIcons.check : AppIcons.add,
                    size: 20,
                    color: ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

typedef CollectionAdd = ({IconData icon, String label, VoidCallback onTap});

/// The one place of the heart: while [entity] is out of the collection it is a
/// plus, which answers with a check, and then the heart comes back. The
/// [builder] is given the plus or the check, or null for the heart.
class CollectionPlace extends ConsumerStatefulWidget {
  final MediaEntity? entity;
  final Widget Function(BuildContext context, CollectionAdd? add) builder;

  const CollectionPlace({
    super.key,
    required this.entity,
    required this.builder,
  });

  @override
  ConsumerState<CollectionPlace> createState() => _CollectionPlaceState();
}

class _CollectionPlaceState extends ConsumerState<CollectionPlace> {
  static const Duration _said = Duration(milliseconds: 1400);

  String? _added;
  Timer? _timer;

  void _add(MediaEntity entity) {
    unawaited(ref.read(collectionProvider.notifier).add(entity));
    setState(() => _added = entity.id);
    _timer?.cancel();
    _timer = Timer(_said, () => setState(() => _added = null));
  }

  void _takeBack(MediaEntity entity) {
    _timer?.cancel();
    unawaited(ref.read(collectionProvider.notifier).remove(entity));
    setState(() => _added = null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entity = widget.entity;
    final out =
        entity != null &&
        entity.name.isNotEmpty &&
        ref.watch(collectingProvider) &&
        ref.watch(collectionProvider.select((c) => !c.holds(entity)));
    return widget.builder(
      context,
      out
          ? (
              icon: AppIcons.add,
              label: collectionAddLabel(AppLocalizations.of(context), entity),
              onTap: () => _add(entity),
            )
          : entity != null && _added == entity.id
          ? (
              icon: AppIcons.check,
              label: AppLocalizations.of(context).collectionRemove,
              onTap: () => _takeBack(entity),
            )
          : null,
    );
  }
}

/// At the end of a song's row: a check while it is in the Library, and under
/// the pointer a plus while it is not. Bare, or a list of twelve would be
/// twelve buttons; without a pointer it is at rest where one adds from
/// ([SignShow.adding]), else in the row's menu. Its room is there all the same,
/// so that nothing moves.
class SongSign extends ConsumerWidget {
  final MediaEntity track;
  final SignShow show;
  final Color? color;

  const SongSign({
    super.key,
    required this.track,
    required this.show,
    this.color,
  });

  static const double size = 36;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(collectingProvider)) return const SizedBox.shrink();
    return PointerPresence(
      builder: (context, pointer) => _sign(context, ref, pointer: pointer),
    );
  }

  Widget _sign(BuildContext context, WidgetRef ref, {required bool pointer}) {
    final t = FlumaelTokens.of(context);
    final on = ref.watch(collectionProvider.select((c) => c.holds(track)));
    final shown =
        on || (pointer ? RowHover.of(context) : show == SignShow.adding);
    return IgnorePointer(
      ignoring: !shown,
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: FlumaelMotion.micro,
        child: Pressable(
          onTap: () => ref.read(collectionProvider.notifier).toggle(track),
          toggled: on,
          semanticLabel:
              '${on ? AppLocalizations.of(context).collectionRemove : AppLocalizations.of(context).collectionAddTo}, '
              '${track.name}',
          shape: const ControlShape.pill(),
          overlayColor: t.ink,
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: GlyphSwap(
                on ? AppIcons.check : AppIcons.add,
                size: 20,
                color: color ?? (on ? t.ink : t.inkMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether the pointer is over the row around.
class RowHover extends StatefulWidget {
  final Widget child;

  const RowHover({super.key, required this.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Hovered>()?.on ?? false;

  @override
  State<RowHover> createState() => _RowHoverState();
}

class _RowHoverState extends State<RowHover> {
  bool _on = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    opaque: false,
    onEnter: (_) => setState(() => _on = true),
    onExit: (_) => setState(() => _on = false),
    child: _Hovered(on: _on, child: widget.child),
  );
}

class _Hovered extends InheritedWidget {
  final bool on;

  const _Hovered({required this.on, required super.child});

  @override
  bool updateShouldNotify(_Hovered old) => on != old.on;
}
