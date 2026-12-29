import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/utils/seek_interaction_mixin.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/preparing_next.dart';
import 'package:flumael/shared/utils/duration_utils.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where the track is: a line to drag (the seek lands on release) that waves
/// while it plays, with the time gone and the time left under it.
class PlayerProgress extends ConsumerStatefulWidget {
  /// Upright: it fills from the top, with this along it, turned the same way,
  /// and the times at its two ends.
  final Widget? beside;

  /// Whether the line stands at the middle of the height, level with what is
  /// beside it: the times' room is left over it too.
  final bool level;

  const PlayerProgress({super.key, this.level = false}) : beside = null;

  const PlayerProgress.upright({super.key, required Widget this.beside})
    : level = false;

  @override
  ConsumerState<PlayerProgress> createState() => _PlayerProgressState();
}

class _PlayerProgressState extends ConsumerState<PlayerProgress>
    with SeekInteractionMixin {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = FlumaelTokens.of(context);
    final track = ref.watch(currentTrackProvider.select((s) => s.value));
    // A quarter of a second is what a bar this long can show.
    final position = ref.watch(
      playerPositionProvider.select(
        (p) => Duration(
          milliseconds: ((p.value?.inMilliseconds ?? 0) ~/ 250) * 250,
        ),
      ),
    );
    handleTrackChange(track, position);
    final duration = track?.duration ?? Duration.zero;
    final total = duration.inMilliseconds.toDouble();
    final live = total > 0;
    // A guest without the controls sees where the track is, and no more.
    final canSeek = ref.watch(roomControlsProvider.select((c) => c.canControl));
    final playing = ref.watch(
      playerControllerProvider.select((s) => s.value?.playing ?? false),
    );
    final shown = live ? displayValueMs(position, duration) : 0.0;
    String time(double ms) =>
        formatDuration(Duration(milliseconds: ms.round()));
    final style = FlumaelTokens.figures(color: t.inkMuted);
    // One height, with the times or without a track.
    final strut = StrutStyle.fromTextStyle(style, forceStrutHeight: true);
    final bar = WavySeekBar(
      playing: live && playing,
      value: live ? shown / total : 0,
      enabled: live && canSeek,
      bare: live && !canSeek,
      semanticLabel: l10n.playerSeekPosition,
      semanticFormat: (v) => time(v * total),
      onChangeStart: (_) => onDragStart(),
      onChanged: (v) => onSliderChanged(v * total),
      onChangeEnd: (v) => finalizeSeek(v * total),
    );
    if (widget.beside case final beside?) {
      Widget end(String time) => ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(time, style: style, strutStyle: strut),
        ),
      );
      return Column(
        children: [
          end(live ? time(shown) : ''),
          const SizedBox(height: 4),
          Expanded(
            child: RotatedBox(
              quarterTurns: 1,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [beside, const SizedBox(height: 4), bar],
              ),
            ),
          ),
          const SizedBox(height: 4),
          end(live ? '−${time(total - shown)}' : ''),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.level)
          ExcludeSemantics(
            child: Text('', style: style, strutStyle: strut),
          ),
        bar,
        // The bar says the times itself.
        Row(
          children: [
            ExcludeSemantics(
              child: Text(
                live ? time(shown) : '',
                style: style,
                strutStyle: strut,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlumaelTokens.inlineGap,
                ),
                child: PreparingNext(strut: strut),
              ),
            ),
            ExcludeSemantics(
              child: Text(
                live ? '−${time(total - shown)}' : '',
                style: style,
                strutStyle: strut,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Where the track is, as a thin line: a phone's player at rest. It says it
/// to the eye alone; the open player has the bar. The position only repaints
/// it, and builds nothing.
///
/// Each track of a deck has its own, which goes with it: empty for one that
/// does not play yet, and where it was left for the one that gives way.
class PlayerLine extends ConsumerStatefulWidget {
  final String trackId;

  /// Where the playing track is, by its id: kept by who holds the deck.
  final Map<String, double> places;

  /// The deck's playing track, not its neighbour.
  final bool here;

  PlayerLine({required this.trackId, required this.places, required this.here})
    : super(key: ValueKey(trackId));

  static const double height = 3;

  @override
  ConsumerState<PlayerLine> createState() => _PlayerLineState();
}

class _PlayerLineState extends ConsumerState<PlayerLine> {
  /// The steps it moves in: about a point each on a phone.
  static const int _steps = 400;

  late final _part = ValueNotifier<double>(widget.places[widget.trackId] ?? 0);
  final _before = StalePosition();

  @override
  void initState() {
    super.initState();
    // The neighbour is built first, and has read its own already.
    if (widget.here) {
      if (widget.places.keys.any((id) => id != widget.trackId)) _begins();
      widget.places.removeWhere((id, _) => id != widget.trackId);
    }
  }

  @override
  void didUpdateWidget(PlayerLine old) {
    super.didUpdateWidget(old);
    if (widget.here && !old.here) _begins();
  }

  /// Its track takes the place of another: the position may still be that one's.
  void _begins() => _before.trackChanged(
    ref.read(playerPositionProvider).value ?? Duration.zero,
    () => setState(() {}),
  );

  @override
  void dispose() {
    _before.dispose();
    _part.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final total =
        ref.watch(
          currentTrackProvider.select(
            (s) => widget.here && s.value?.id == widget.trackId
                ? s.value?.duration?.inMilliseconds
                : null,
          ),
        ) ??
        0;
    double part(AsyncValue<Duration> p) => total <= 0
        ? 0
        : ((p.value?.inMilliseconds ?? 0) * _steps ~/ total).clamp(0, _steps) /
              _steps;
    void follow() {
      final p = ref.read(playerPositionProvider);
      widget.places[widget.trackId] = _part.value =
          _before.holds(p.value ?? Duration.zero) ? 0 : part(p);
    }

    if (widget.here) {
      ref.listen(playerPositionProvider.select(part), (_, _) => follow());
      follow();
    }
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(double.infinity, PlayerLine.height),
        painter: _LinePainter(
          _part,
          fill: t.ink,
          rest: t.ink.withValues(alpha: 0.25),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final ValueListenable<double> part;
  final Color fill;
  final Color rest;

  const _LinePainter(this.part, {required this.fill, required this.rest})
    : super(repaint: part);

  @override
  void paint(Canvas canvas, Size size) {
    final whole = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas
      ..clipRRect(whole)
      ..drawRect(Offset.zero & size, Paint()..color = rest)
      ..drawRect(
        Rect.fromLTWH(0, 0, size.width * part.value, size.height),
        Paint()..color = fill,
      );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.part != part || old.fill != fill || old.rest != rest;
}
