import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart' show HorizontalDragGestureRecognizer;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A track's row under a finger: to the right its track goes to the end of
/// the queue, to the left it becomes a favourite, or stops being one. What it
/// uncovers is a slice of the list like the row, and turns to the main
/// button's colour once letting go does it; before that the row only comes
/// back. A mouse has the row's menu instead.
///
/// It makes no controller before the row is touched.
class RowSwipe extends ConsumerStatefulWidget {
  final MediaEntity track;
  final Widget child;

  /// The slice's own corners at its outer side.
  final BorderRadius corners;

  const RowSwipe({
    super.key,
    required this.track,
    required this.corners,
    required this.child,
  });

  @override
  ConsumerState<RowSwipe> createState() => _RowSwipeState();
}

class _RowSwipeState extends ConsumerState<RowSwipe>
    with SingleTickerProviderStateMixin, RowPull {
  /// Whether it was a favourite when the finger landed: the icon says so
  /// until the row is back.
  bool _wasFavourite = false;

  bool get _host => readHostLibrary(context, ref) != null;

  bool get _canQueue =>
      !_host || (ref.read(roomGuestProvider)?.permissions.add ?? false);

  bool get _canFavourite =>
      !_host && ref.read(ownMusicServiceProvider).capabilities.favourites;

  bool get _favourite => ref
      .read(favoritesRepositoryProvider)
      .effectiveFavorite(
        widget.track.id,
        serverIsFavorite: widget.track.isFavorite,
      );

  @override
  bool canPull(double dragged) => dragged > 0 ? _canQueue : _canFavourite;

  @override
  void pullStarted() => _wasFavourite = _favourite;

  @override
  void pullEnded(DragEndDetails details) {
    if (armed) unawaited(dragged > 0 ? _queue() : _toggle());
    goBack(details);
  }

  // What follows outlives the row: it can be scrolled away before the answer,
  // or before the message's button.

  Future<void> _queue() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context, rootNavigator: true);
    final player = ref.read(playerControllerProvider.notifier);
    final id = widget.track.id;
    final track = widget.track;
    final own = OwnLibraryScope.isOwn(context);
    try {
      await player.addAllToQueue([track], own: own);
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'row-swipe', context: 'queue');
      if (navigator.mounted) {
        await ErrorDialog.failure(navigator.context, l10n.menuQueueFailed, e);
      }
      return;
    }
    // A room has answered by itself.
    if (container.read(roomGuestProvider)?.joined ?? false) return;
    showAppMessage(
      messenger,
      l10n.menuQueuedLast(1),
      onUndo: () => unawaited(player.removeLastAdded(id)),
    );
  }

  Future<void> _toggle() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context, rootNavigator: true);
    final track = widget.track;
    final added = !_favourite;
    Future<bool> toggle() async {
      try {
        await toggleFavoriteIn(container, track);
        return true;
      } catch (e, s) {
        ErrorReporter.report(e, s, source: 'row-swipe', context: 'favourite');
        if (navigator.mounted) {
          await ErrorDialog.failure(
            navigator.context,
            l10n.menuFavoriteFailed,
            e,
          );
        }
        return false;
      }
    }

    if (!await toggle()) return;
    showAppMessage(
      messenger,
      added ? l10n.menuFavoriteAdded : l10n.menuFavoriteRemoved,
      onUndo: () => unawaited(toggle()),
    );
  }

  @override
  Widget build(BuildContext context) => pulled(
    ground: (dx) {
      final t = FlumaelTokens.of(context);
      return PulledGround(
        icon: dx > 0
            ? AppIcons.queue_music
            // What it is now, and what letting go makes it.
            : armed != _wasFavourite
            ? AppIcons.favorite
            : AppIcons.favorite_line,
        armed: armed,
        corners: RowPull.cornersFor(widget.corners, left: dx > 0),
        rest: (t.secondaryContainer, t.onSecondaryContainer),
        on: (t.primary, t.onPrimary),
      );
    },
    child: widget.child,
  );
}

/// A row pulled to a side by a finger, the one gesture of [RowSwipe] and
/// `RemoveSwipe`: what the row leaves is filled by a [PulledGround], and past
/// [threshold], said by a tick, letting go does something.
///
/// It makes no controller before the row is touched.
mixin RowPull<T extends StatefulWidget> on State<T>, TickerProvider {
  /// How far the row goes before letting go does something, and at most.
  static const double threshold = 72;
  static const double most = 96;

  AnimationController? _run;

  /// Where the finger took it, and what of that the row follows.
  double dragged = 0;
  final offset = ValueNotifier<double>(0);
  bool armed = false;

  /// The widest the ground gets: the row's own width, once it goes away.
  double groundMost = double.infinity;

  /// Whether the row goes to the side [dragged] is on.
  bool canPull(double dragged);

  /// A finger has just taken it.
  void pullStarted() {}

  void pullEnded(DragEndDetails details);

  @override
  void dispose() {
    _run?.dispose();
    offset.dispose();
    super.dispose();
  }

  /// One to one up to the threshold, then a third of it, up to [most].
  static double _follow(double dragged) {
    final far = dragged.abs();
    final shown = far <= threshold
        ? far
        : math.min(most, threshold + (far - threshold) / 3);
    return dragged.sign * shown;
  }

  /// The pull that shows [offset], the other way round.
  static double pullFor(double offset) {
    final shown = offset.abs();
    return shown <= threshold
        ? offset
        : offset.sign * (threshold + (shown - threshold) * 3);
  }

  void _start(DragStartDetails _) {
    _run?.stop();
    // Taken on its way back, it stays under the finger.
    dragged = pullFor(offset.value);
    armed = false;
    pullStarted();
  }

  void _update(DragUpdateDetails d) {
    dragged += d.primaryDelta!;
    if (dragged != 0 && !canPull(dragged)) dragged = 0;
    final now = dragged.abs() >= threshold;
    if (now && !armed) unawaited(HapticFeedback.lightImpact());
    armed = now;
    offset.value = _follow(dragged);
  }

  /// With the speed the finger left it, as far as the row had room for it: no
  /// farther out than a finger takes it, and never past its place.
  void goBack([DragEndDetails? details]) {
    final at = offset.value;
    final speed = (details?.primaryVelocity ?? 0) / (armed ? 3 : 1);
    final (least, greatest) = at > 0 ? (0.0, most) : (-most, 0.0);
    const spring = FlumaelSprings.calm;
    final pace = math.sqrt(spring.stiffness / spring.mass);
    springTo(
      0,
      velocity: at == 0
          ? 0
          : speed.clamp((least - at) * pace, (greatest - at) * pace),
    );
  }

  /// Null under reduce motion: it is there at once.
  TickerFuture? springTo(double to, {double velocity = 0}) {
    if (FlumaelMotion.reduced(context)) {
      _run?.stop();
      offset.value = to;
      return null;
    }
    final run = _run ??= AnimationController.unbounded(vsync: this)
      ..addListener(() => offset.value = _run!.value);
    return run.animateWith(
      ArrivingSpring(
        FlumaelSprings.calm,
        from: offset.value,
        to: to,
        velocity: velocity,
      ),
    );
  }

  /// [child] under the finger, over the ground it uncovers.
  Widget pulled({
    required Widget Function(double dx) ground,
    required Widget child,
  }) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      HorizontalDragGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
            () => HorizontalDragGestureRecognizer(
              debugOwner: this,
              supportedDevices: const {
                PointerDeviceKind.touch,
                PointerDeviceKind.stylus,
                PointerDeviceKind.invertedStylus,
              },
            ),
            (r) => r
              ..onStart = _start
              ..onUpdate = _update
              ..onEnd = pullEnded
              ..onCancel = goBack,
          ),
    },
    child: ValueListenableBuilder(
      valueListenable: offset,
      builder: (context, dx, child) => Stack(
        children: [
          // The gap between two slices stands between it and the row.
          if (dx.abs() > FlumaelTokens.segmentGap)
            Positioned(
              key: const ValueKey('action'),
              left: dx > 0 ? 0 : null,
              right: dx < 0 ? 0 : null,
              top: 0,
              bottom: 0,
              width: math.min(dx.abs() - FlumaelTokens.segmentGap, groundMost),
              child: ground(dx),
            ),
          Transform.translate(
            key: const ValueKey('row'),
            offset: Offset(dx, 0),
            child: child,
          ),
        ],
      ),
      child: child,
    ),
  );

  /// The list's own at its side, a slice's towards the row.
  static BorderRadius cornersFor(BorderRadius c, {required bool left}) {
    const inner = Radius.circular(FlumaelShape.xs);
    return BorderRadius.only(
      topLeft: left ? c.topLeft : inner,
      bottomLeft: left ? c.bottomLeft : inner,
      topRight: left ? inner : c.topRight,
      bottomRight: left ? inner : c.bottomRight,
    );
  }
}

/// What the row uncovers: one icon in the middle of the room it left.
class PulledGround extends StatelessWidget {
  final IconData icon;
  final bool armed;
  final BorderRadius corners;

  /// Its fill and its ink: before, and once letting go does it.
  final (Color, Color) rest;
  final (Color, Color) on;

  const PulledGround({
    super.key,
    required this.icon,
    required this.armed,
    required this.corners,
    required this.rest,
    required this.on,
  });

  static const double _icon = 24;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: armed ? 1 : 0),
    duration: FlumaelMotion.micro,
    builder: (context, at, _) => Container(
      decoration: BoxDecoration(
        color: Color.lerp(rest.$1, on.$1, at),
        borderRadius: corners,
      ),
      clipBehavior: Clip.antiAlias,
      child: OverflowBox(
        minWidth: _icon,
        maxWidth: double.infinity,
        child: SpringTo.number(
          value: armed ? 1 : 0.8,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Icon(
            icon,
            size: _icon,
            // Halfway its ground reads with either.
            color: at < 0.5 ? rest.$2 : on.$2,
          ),
        ),
      ),
    ),
  );
}
