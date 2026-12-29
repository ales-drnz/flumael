import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/mix_spec.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/widgets/player/source_play.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu_region.dart';
import 'package:flumael/shared/widgets/detail/cover_journey.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/image/cover_source.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/home/for_you/mix_menu.dart';
import 'package:flumael/views/home/home_section_state.dart';
import 'package:flumael/views/home/mix_page.dart';
import 'package:flumael/views/home/providers/home_settings_provider.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'first_mixes.dart';

/// The day's mixes, first thing on Home. Where there is room, one is open on
/// its cover, whole width, and the others stand beside it as strips of their
/// covers, which open when pressed or as the stage is dragged; elsewhere they
/// are cards in a row.
class StageSection extends ConsumerWidget {
  /// Whether something stands beside it: it is then taller, as a cover is.
  final bool beside;

  const StageSection({super.key, this.beside = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = homeSectionLoading(ref, HomeSection.forYou);
    final first = ref.watch(forYouFirstBuildProvider);
    final mixes = ref.watch(forYouCardsProvider);
    final covers = stageCovers(mixes, ref.watch(ownServerIdProvider));
    final inset = PageInset.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: AppLocalizations.of(context).commonForYou,
      child: LayoutBuilder(
        builder: (context, c) {
          final width = c.maxWidth - 2 * inset;
          final edge = PageBar.bareOf(context) ? StageMetrics.edge : inset;
          final stage = StageMetrics.of(
            context,
            c.maxWidth - 2 * edge,
            beside: beside,
          );
          if (stage.places > 1) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: edge),
              child: _Arriving(
                key: const ValueKey('stage'),
                first: loading && first,
                child: loading && first
                    ? _FirstMixes(
                        width: stage.width,
                        height: stage.height,
                        places: math.min(stage.places, 4),
                      )
                    : loading
                    ? _LoadingStage(stage)
                    : _Stage(metrics: stage, mixes: mixes, covers: covers),
              ),
            );
          }
          final side = MixCard.widthFor(width);
          final height = MixCard.heightFor(context, side);
          return PageInset(
            inset: edge,
            child: _Arriving(
              key: const ValueKey('cards'),
              first: loading && first,
              child: loading && first
                  ? Padding(
                      padding: EdgeInsets.symmetric(horizontal: edge),
                      child: _FirstMixes(
                        width: c.maxWidth - 2 * edge,
                        height: height,
                      ),
                    )
                  : Rail(
                      itemCount: loading ? 3 : mixes.length,
                      itemExtent: side,
                      height: height,
                      gap: FlumaelTokens.inlineGap,
                      fit: false,
                      itemBuilder: (context, i) => loading
                          ? const LoadingBlock(radius: StageMetrics.corner)
                          : MixCard(
                              key: ValueKey(mixes[i].id),
                              mix: mixes[i],
                              cover: covers[i],
                            ),
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// A cover for each mix, never the same twice where one of its others will do.
List<ArtworkRef?> stageCovers(List<ForYouMixResult> mixes, String? serverId) {
  final taken = <String>{};
  return [
    for (final mix in mixes)
      if (mix.coverAlbumIds.where((id) => !taken.contains(id)).firstOrNull ??
              mix.coverAlbumIds.firstOrNull
          case final id? when serverId != null && (taken.add(id) || true))
        ArtworkRef(serverId: serverId, itemId: id)
      else
        null,
  ];
}

/// Why a mix is here, over its name.
String mixKindLabel(AppLocalizations l10n, MixKind kind) => switch (kind) {
  MixKind.dailyMix => l10n.mixKindDaily,
  MixKind.heavyRotation => l10n.mixKindRotation,
  MixKind.rediscover => l10n.mixKindRediscover,
  MixKind.deepCuts => l10n.mixKindDeepCuts,
  MixKind.freshFinds => l10n.mixKindFresh,
  MixKind.genre => l10n.mixKindGenre,
};

/// The artists a mix has most of, three by name.
String mixArtists(AppLocalizations l10n, ForYouMixResult mix) {
  if (mix.artists.isEmpty) return l10n.songCount(mix.tracks.length);
  final names = mix.artists.take(3).join(', ');
  return mix.artists.length > 3 ? l10n.mixArtistsMore(names) : names;
}

/// The measures of the stage in a page [width] wide.
@immutable
class StageMetrics {
  final double width;
  final double height;

  /// What of the open one's cover is left in sight beside the words.
  final double cover;

  const StageMetrics(this.width, this.height, this.cover);

  factory StageMetrics.of(
    BuildContext context,
    double width, {
    bool beside = false,
  }) {
    final scaler = _scaler(context);
    // The words and Play, at the text size.
    final words =
        2 * _top +
        scaler.scale(14) * 1.5 * 3 +
        scaler.scale(_title) * TitleRole.page.height * 2 +
        3 * FlumaelTokens.inlineGap +
        FlumaelTokens.controlM;
    final height = math
        .max(
          words,
          beside
              ? (width * 0.6).clamp(392.0, 560.0)
              : (width * 0.36).clamp(280.0, 392.0),
        )
        .ceilToDouble();
    return StageMetrics(
      width,
      height,
      math.min(height - 2 * pad, beside ? _coverBeside : double.infinity),
    );
  }

  static const double gap = FlumaelTokens.inlineGap;
  static const double corner = FlumaelShape.xl;

  /// From the pane's edge, on three sides: one corner goes round the other,
  /// from the pane's to the stage's, to its button's.
  static const double edge = FlumaelShape.pane - corner;

  /// The width of a closed one, whose ends are half circles.
  static const double strip = 2 * corner;

  /// Round Play, which is concentric with the open one, and round the cover of
  /// a [MixCard].
  static const double pad = corner - FlumaelShape.cover;

  static const double _left = 24 - edge;
  static const double _top = 24;
  static const double _title = 40;

  /// The least the words of the open one have.
  static const double _least = 184;

  static TextScaler _scaler(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

  /// Tall, its cover is behind the words too: less is kept free of them.
  static const double _coverBeside = 240;

  /// The words of an open one [full] wide end here, where [veil] still holds.
  static double wordsIn(double full) => full * _veilHolds - _left;

  static const double _veilHolds = 0.52;

  static const List<(double, double)> _veil = [
    (0, 1),
    (0.3, 0.985),
    (0.42, 0.95),
    (_veilHolds, veilAtWords),
    (0.6, 0.74),
    (0.68, 0.54),
    (0.76, 0.32),
    (0.84, 0.14),
    (0.92, 0.03),
    (1, 0),
  ];

  /// The cover's own colour over the open one: whole where the words begin,
  /// and gone well before the end.
  /// From the foot up where it is [upright].
  static LinearGradient veil(Color ground, {bool upright = false}) =>
      LinearGradient(
        begin: upright ? Alignment.bottomCenter : Alignment.centerLeft,
        end: upright ? Alignment.topCenter : Alignment.centerRight,
        // Many, so that its end draws no line of its own.
        colors: [for (final (_, a) in _veil) ground.withValues(alpha: a)],
        stops: [for (final (at, _) in _veil) at],
      );

  /// How much of it there is where the words end.
  static const double veilAtWords = 0.88;

  /// How many stand in it, the open one and the strips. One alone where there
  /// is no room for a strip on each side: the others could not all be reached.
  int get places {
    final strips = (width - _left * 2 - _least - cover - pad) ~/ (strip + gap);
    return strips < 2 ? 1 : 1 + strips;
  }

  double openWith(int shown) => width - (shown - 1) * (strip + gap);
}

/// What takes the stage's place: it fades in over the shapes, and comes over
/// the first covers the way each of them came over the one before.
class _Arriving extends StatefulWidget {
  /// Whether [child] is the way of the first covers.
  final bool first;
  final Widget child;

  const _Arriving({
    required this.first,
    required super.key,
    required this.child,
  });

  @override
  State<_Arriving> createState() => _ArrivingState();
}

class _ArrivingState extends State<_Arriving> {
  bool _sweeps = false;

  @override
  void didUpdateWidget(_Arriving old) {
    super.didUpdateWidget(old);
    if (old.first != widget.first) _sweeps = old.first;
  }

  @override
  Widget build(BuildContext context) {
    final sweeps = _sweeps && !FlumaelMotion.reduced(context);
    final fade = FlumaelMotion.swap(context, FlumaelMotion.field);
    return AnimatedSwitcher(
      duration: sweeps ? _FirstMixes.sweep : fade,
      reverseDuration: widget.first ? _FirstMixes.sweep : fade,
      // The shapes stay whole until they are covered.
      switchOutCurve: widget.first ? Curves.linear : const Threshold(0),
      // One structure for both ways: another would start the covers over.
      transitionBuilder: (child, there) => FadeTransition(
        opacity: sweeps ? kAlwaysCompleteAnimation : there,
        child: AnimatedBuilder(
          animation: there,
          builder: (context, child) => ClipPath(
            clipBehavior: sweeps && !there.isCompleted
                ? Clip.antiAlias
                : Clip.none,
            clipper: _Sweep(
              Curves.easeInOutCubic.transform(there.value),
              leaving: child!.key == const ValueKey(true),
            ),
            child: child,
          ),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: widget.first
            ? const ValueKey(true)
            : ValueKey(widget.child.runtimeType),
        child: widget.child,
      ),
    );
  }
}

/// What comes, from the right end to the whole and with its own corner, or
/// what it leaves of the one before.
class _Sweep extends CustomClipper<Path> {
  final double share;
  final bool leaving;

  const _Sweep(this.share, {required this.leaving});

  @override
  Path getClip(Size size) {
    const corner = Radius.circular(StageMetrics.corner);
    return Path()..addRRect(
      leaving
          ? RRect.fromLTRBR(
              0,
              0,
              // Under the corner of the other.
              math.min(size.width, size.width * share + StageMetrics.corner),
              size.height,
              Radius.zero,
            )
          : RRect.fromLTRBAndCorners(
              size.width * (1 - share),
              0,
              size.width,
              size.height,
              topLeft: corner,
              bottomLeft: corner,
            ),
    );
  }

  @override
  bool shouldReclip(_Sweep old) => old.share != share || old.leaving != leaving;
}

class _LoadingStage extends StatelessWidget {
  final StageMetrics metrics;

  const _LoadingStage(this.metrics);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: metrics.height,
    child: Row(
      spacing: StageMetrics.gap,
      children: [
        const Expanded(child: LoadingBlock(radius: StageMetrics.corner)),
        for (var i = 1; i < math.min(metrics.places, 4); i++)
          const LoadingBlock(
            width: StageMetrics.strip,
            height: double.infinity,
            radius: StageMetrics.strip / 2,
          ),
      ],
    ),
  );
}

class _Stage extends StatefulWidget {
  final StageMetrics metrics;
  final List<ForYouMixResult> mixes;
  final List<ArtworkRef?> covers;

  const _Stage({
    required this.metrics,
    required this.mixes,
    required this.covers,
  });

  @override
  State<_Stage> createState() => _StageState();
}

class _StageState extends State<_Stage> with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  /// The open one, by its id: the feed can change under it.
  String? _open;

  /// The first in sight, where there are more than fit.
  int _first = 0;

  /// The shares the change on its way started from, the mix that was open
  /// then, and the first in sight.
  List<_Share>? _from;
  String? _fromOpen;
  int _fromFirst = 0;

  /// Whether a drag moves it.
  bool _held = false;

  int get _count => widget.mixes.length;
  int get _shown => math.min(widget.metrics.places, _count);
  int get _at => _indexOf(_open);

  int _indexOf(String? id) =>
      math.max(0, widget.mixes.indexWhere((m) => m.id == id));

  @override
  void didUpdateWidget(_Stage old) {
    super.didUpdateWidget(old);
    if (old.mixes.length != widget.mixes.length) {
      _from = null;
      _run.value = 1;
    }
    _keepInSight();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  /// The open one, with one on each side of it while there are any.
  void _keepInSight() {
    final last = math.max(0, _count - _shown);
    if (_at <= _first) _first = _at - 1;
    if (_at >= _first + _shown - 1) _first = _at - _shown + 2;
    _first = _first.clamp(0, last);
  }

  _Share _restOf(int i) => i == _at
      ? const _Share(1, 1)
      : i >= _first && i < _first + _shown
      ? const _Share(1, 0)
      : const _Share(0, 0);

  _Share _shareAt(int i) {
    final to = _restOf(i);
    final from = _from;
    return from == null || from.length != _count
        ? to
        : _Share.lerp(from[i], to, _run.value.clamp(0.0, 1.0));
  }

  List<_Share> _now() => [for (var i = 0; i < _count; i++) _shareAt(i)];

  List<_Share> _rest() => [for (var i = 0; i < _count; i++) _restOf(i)];

  void _show(int i) {
    final now = _now();
    final going = _rest();
    final came = _from;
    _fromOpen = widget.mixes[_at].id;
    _fromFirst = _first;
    setState(() {
      _open = widget.mixes[i].id;
      _keepInSight();
    });
    if (FlumaelMotion.reduced(context)) {
      _run.value = 1;
      return;
    }
    // Back to where it came from: the same way the other way round, at the
    // speed it had.
    final back = _run.isAnimating && listEquals(came, _rest());
    _from = back ? going : now;
    _run.animateWith(
      ArrivingSpring(
        FlumaelSprings.calm,
        from: back ? 1 - _run.value : 0,
        velocity: back ? -_run.velocity : 0,
      ),
    );
  }

  /// The way from one mix to the one beside it, which its edge goes along
  /// under the finger.
  double get _step =>
      math.max(1, widget.metrics.openWith(_shown) - StageMetrics.strip);

  /// Which way the change on its way goes: to the right, or to the left.
  int get _way => _at >= _indexOf(_fromOpen) ? 1 : -1;

  bool get _arrived => _from == null || _run.value >= 1;

  void _onDragStart(DragStartDetails _) {
    // Taken where it is, on its way too.
    _run.stop();
    _held = true;
  }

  void _onDragUpdate(DragUpdateDetails d) {
    var left = -d.primaryDelta! / _step;
    // A quick finger can pass more than one between two frames.
    for (var turns = 0; left != 0 && turns <= _count; turns++) {
      if (_arrived) {
        final next = _at + (left > 0 ? 1 : -1);
        if (next < 0 || next >= _count) return;
        _from = _rest();
        _fromOpen = widget.mixes[_at].id;
        _fromFirst = _first;
        _run.value = 0;
        setState(() {
          _open = widget.mixes[next].id;
          _keepInSight();
        });
      }
      final way = _way;
      final to = _run.value + left * way;
      if (to > 1) {
        left = (to - 1) * way;
        _run.value = 1;
      } else if (to < 0) {
        left = to * way;
        _run.value = 0;
        _turnBack();
      } else {
        _run.value = to;
        return;
      }
    }
  }

  void _onDragEnd(DragEndDetails d) => _letGo(-(d.primaryVelocity ?? 0));

  /// It goes on to the mix it was sent to, or back, at the speed it had.
  void _letGo(double velocity) {
    if (!_held) return;
    _held = false;
    if (_arrived) return;
    var speed = velocity / _step * _way;
    final on = velocity.abs() > kMinFlingVelocity * 2
        ? speed > 0
        : _run.value > _enough;
    if (!on) {
      _turnBack();
      speed = -speed;
    }
    if (FlumaelMotion.reduced(context)) {
      _run.value = 1;
      return;
    }
    _run.animateWith(
      ArrivingSpring(
        FlumaelSprings.calm,
        from: _run.value,
        velocity: speed,
        still: 0.001,
      ),
    );
  }

  /// How much of the way is enough to go on when let go still.
  static const double _enough = 0.25;

  /// The same place, on the way back to the mix it came from.
  void _turnBack() {
    final now = _now();
    final going = _rest();
    final left = _from;
    final value = _run.value;
    final (open, first) = (_open, _first);
    setState(() {
      _open = _fromOpen;
      _first = _fromFirst;
    });
    _fromOpen = open;
    _fromFirst = first;
    if (listEquals(left, _rest())) {
      _from = going;
      _run.value = 1 - value;
    } else {
      // It had been called elsewhere on its way: from where it stands.
      _from = now;
      _run.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.metrics;
    final open = m.openWith(_shown);
    // Built once for the whole way, which only moves and cuts them.
    final acts = [
      for (final (i, mix) in widget.mixes.indexed)
        _Act(
          mix: mix,
          cover: widget.covers[i],
          metrics: m,
          full: open,
          run: _run,
          share: () => _shareAt(i),
          onOpen: i == _at ? null : () => _show(i),
        ),
    ];
    final stage = SizedBox(
      height: m.height,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _run,
          builder: (context, _) {
            var x = 0.0;
            return Stack(
              children: [
                for (final (i, s) in _now().indexed)
                  if (s.widthIn(open, StageMetrics.strip) case final width)
                    Positioned(
                      key: ValueKey(widget.mixes[i].id),
                      left:
                          (x += width + StageMetrics.gap * s.there) -
                          width -
                          StageMetrics.gap * s.there,
                      width: width,
                      top: 0,
                      bottom: 0,
                      child: width < 1 ? const SizedBox.shrink() : acts[i],
                    ),
              ],
            );
          },
        ),
      ),
    );
    return RawGestureDetector(
      // The strips are buttons for whoever does not drag.
      excludeFromSemantics: true,
      gestures: {
        if (_count > 1)
          _StageDrag: GestureRecognizerFactoryWithHandlers<_StageDrag>(
            _StageDrag.new,
            (drag) => drag
              ..onStart = _onDragStart
              ..onUpdate = _onDragUpdate
              ..onEnd = _onDragEnd
              ..onCancel = () => _letGo(0),
          ),
      },
      child: stage,
    );
  }
}

/// A drag of the stage. A mouse goes some pixels before it is one, or a press
/// with an unsteady hand would open nothing.
class _StageDrag extends HorizontalDragGestureRecognizer {
  static const double _mouseSlop = 6;

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => pointerDeviceKind == PointerDeviceKind.mouse
      ? globalDistanceMoved.abs() > _mouseSlop
      : super.hasSufficientGlobalDistanceToAccept(
          pointerDeviceKind,
          deviceTouchSlop,
        );
}

/// How much of a mix is there, as a strip, and how much of it is open.
@immutable
class _Share {
  final double there;
  final double open;

  const _Share(this.there, this.open);

  static _Share lerp(_Share a, _Share b, double t) => _Share(
    math.max(0, lerpDouble(a.there, b.there, t)!),
    lerpDouble(a.open, b.open, t)!,
  );

  @override
  bool operator ==(Object other) =>
      other is _Share && other.there == there && other.open == open;

  @override
  int get hashCode => Object.hash(there, open);

  double widthIn(double full, double strip) =>
      math.max(0, strip * there + (full - strip) * open);
}

/// One mix of the stage: from a strip of its cover to its name, whose music
/// it is and Play over that same cover, which grows to all of it under a veil
/// of its colour.
class _Act extends ConsumerWidget {
  final ForYouMixResult mix;
  final ArtworkRef? cover;
  final StageMetrics metrics;

  /// The width of the open one.
  final double full;

  /// Moves it from a strip to the open one, and how far it is.
  final Listenable run;
  final _Share Function() share;

  /// Null: it is the open one, and a tap goes to its page.
  final VoidCallback? onOpen;

  const _Act({
    required this.mix,
    required this.cover,
    required this.metrics,
    required this.full,
    required this.run,
    required this.share,
    required this.onOpen,
  });

  /// What shows of the cover: a little over its middle, where it has its face.
  static const _part = Alignment(0, -0.25);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final m = metrics;
    return AppMenuRegion(
      contextMenuBuilder: (context) => mixMenuItems(context, ref, mix),
      child: CoverScope.surface(
        artwork: cover,
        child: Builder(
          builder: (context) {
            final t = FlumaelTokens.of(context);
            final words = _Words(mix: mix, playable: onOpen == null);
            // One size of picture, whatever shows of it.
            final picture = FittedBox(
              fit: BoxFit.cover,
              alignment: _part,
              clipBehavior: Clip.hardEdge,
              child: CommonImage(
                artwork: cover,
                placeholderIcon: AppIcons.album,
                width: full,
                height: full,
                iconSize: m.height * 0.3,
                borderRadius: 0,
                // A strip shows a tenth of it.
                sharp: onOpen == null,
              ),
            );
            final veil = DecoratedBox(
              decoration: BoxDecoration(gradient: StageMetrics.veil(t.ground)),
            );
            return CoverFrame(
              alignment: _part,
              corner: StageMetrics.corner,
              child: Pressable(
                onTap:
                    onOpen ??
                    () => openPage(
                      context,
                      MixPage(mixId: mix.id),
                      from: cover == null
                          ? null
                          : CoverStart.find(context, (i) => i.artwork == cover),
                    ),
                shape: const ControlShape.rounded(StageMetrics.corner),
                pressedScale: FlumaelTokens.pressLarge,
                fill: t.ground,
                overlayColor: t.ink,
                child: ClipRRect(
                  // Cut together, or the cover shows round the veil's corners.
                  clipBehavior: onOpen == null
                      ? Clip.antiAliasWithSaveLayer
                      : Clip.antiAlias,
                  borderRadius: BorderRadius.circular(StageMetrics.corner),
                  child: AnimatedBuilder(
                    animation: run,
                    builder: (context, _) {
                      final open = share().open.clamp(0.0, 1.0);
                      return Stack(
                        children: [
                          Positioned.fill(child: picture),
                          Positioned.fill(
                            child: CoverOver(
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: 0,
                                    top: 0,
                                    bottom: 0,
                                    width: full,
                                    child: Opacity(opacity: open, child: veil),
                                  ),
                                  Positioned(
                                    left: StageMetrics.pad,
                                    top: StageMetrics._top,
                                    bottom: StageMetrics.pad,
                                    width: StageMetrics.wordsIn(full),
                                    child: IgnorePointer(
                                      ignoring: onOpen != null,
                                      child: Opacity(
                                        opacity: ((open - 0.5) * 2).clamp(
                                          0.0,
                                          1.0,
                                        ),
                                        alwaysIncludeSemantics: true,
                                        child: words,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (onOpen != null)
                            Positioned.fill(
                              child: Tooltip(
                                message: l10n.mixOpen(mix.title),
                                excludeFromSemantics: true,
                                child: const SizedBox.expand(),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Words extends StatelessWidget {
  final ForYouMixResult mix;
  final bool playable;

  const _Words({required this.mix, required this.playable});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = FlumaelTokens.of(context);
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: StageMetrics._scaler(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The words stand on the page's line; Play as far from the edges as
          // its corner asks.
          Padding(
            padding: const EdgeInsets.only(
              left: StageMetrics._left - StageMetrics.pad,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mixKindLabel(l10n, mix.kind),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.body(color: t.ink),
                ),
                const SizedBox(height: FlumaelTokens.inlineGap),
                TitleText(
                  mix.title,
                  role: TitleRole.page,
                  maxLines: 2,
                  wholeWords: true,
                ),
                const SizedBox(height: FlumaelTokens.inlineGap),
                Text(
                  mixArtists(l10n, mix),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FlumaelTokens.body(color: t.ink),
                ),
              ],
            ),
          ),
          const Spacer(),
          ExcludeFocus(
            excluding: !playable,
            child: ExcludeSemantics(
              excluding: !playable,
              child: MixPlayButton(mix, labelled: true),
            ),
          ),
        ],
      ),
    );
  }
}

/// Plays a mix, or pauses it while it is what plays.
class MixPlayButton extends ConsumerWidget {
  final ForYouMixResult mix;

  /// With its word, where there is room.
  final bool labelled;

  const MixPlayButton(this.mix, {super.key, this.labelled = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final from = QueueSource.mix(id: mix.id, name: mix.title);
    final state = SourcePlay.watch(ref, from);
    final press = state.press(
      ref,
      () => unawaited(
        ref
            .read(playerControllerProvider.notifier)
            .playAlbum(mix.tracks, from: from),
      ),
    );
    return labelled
        ? FlumaelButton(
            icon: state.icon,
            label: state.label(l10n),
            otherLabel: state.otherLabel(l10n),
            onTap: press,
          )
        : FlumaelIconButton(
            icon: state.icon,
            filled: true,
            tooltip: state.label(l10n),
            onTap: press,
          );
  }
}

/// A mix as a card, where the stage has no room.
class MixCard extends ConsumerWidget {
  final ForYouMixResult mix;
  final ArtworkRef? cover;

  const MixCard({super.key, required this.mix, required this.cover});

  static const double _pad = StageMetrics.pad;
  static const double _text = 20;
  static const double _title = 28;

  /// The next one shows beside it.
  static double widthFor(double width) => math.min(320, width * 0.84);

  static double heightFor(BuildContext context, double width) =>
      width - _pad + _words(context) + _pad;

  static double _words(BuildContext context) =>
      _pad +
      math.max(
        FlumaelTokens.controlM,
        StageMetrics._scaler(context).scale(2 * _text + _title),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return AppMenuRegion(
      contextMenuBuilder: (context) => mixMenuItems(context, ref, mix),
      child: CoverScope.surface(
        artwork: cover,
        child: Builder(
          builder: (context) {
            final t = FlumaelTokens.of(context);
            Text line(String text, TextStyle style) => Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            );
            return Pressable(
              onTap: () => openPage(
                context,
                MixPage(mixId: mix.id),
                from: CoverStart.find(context, (i) => i.artwork == cover),
              ),
              shape: const ControlShape.rounded(StageMetrics.corner),
              pressedScale: FlumaelTokens.pressLarge,
              fill: t.ground,
              overlayColor: t.ink,
              child: Padding(
                padding: const EdgeInsets.all(_pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: CommonImage(
                        artwork: cover,
                        placeholderIcon: AppIcons.album,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Row(
                          spacing: FlumaelTokens.controlGap,
                          children: [
                            Expanded(
                              child: MediaQuery(
                                data: MediaQuery.of(context).copyWith(
                                  textScaler: StageMetrics._scaler(context),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    line(
                                      mixKindLabel(l10n, mix.kind),
                                      FlumaelTokens.meta(color: t.ink),
                                    ),
                                    line(
                                      mix.title,
                                      FlumaelTokens.titleL(color: t.ink),
                                    ),
                                    line(
                                      mixArtists(l10n, mix),
                                      FlumaelTokens.meta(color: t.inkMuted),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: MixPlayButton(mix),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
