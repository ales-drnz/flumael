import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// How much of a download is here, as a ring that fills: of a collection,
/// or of one song. Empty and still while it waits, nothing while there is no
/// download.
///
/// A step glides. At the end the ring closes as it fades; stopped, it fades
/// where it is.
class DownloadRing extends ConsumerWidget {
  /// The collection's, or the song's.
  final String id;
  final double size;
  final Color color;

  /// What stands behind the ring, there as long as it is.
  final Decoration? ground;

  const DownloadRing({
    super.key,
    required this.id,
    required this.size,
    required this.color,
    this.ground,
  });

  static const double stroke = 3;

  /// Of [color], for the part still to come.
  static const double trackAlpha = 0.24;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Ring(
    // Another download is not a step of this one.
    key: ValueKey(id),
    of: this,
    percent: ref.watch(downloadServiceProvider.select((s) => s.percentOf(id))),
  );
}

class _Ring extends ConsumerStatefulWidget {
  final DownloadRing of;

  /// As [DownloadState.percentOf] says it.
  final int? percent;

  const _Ring({super.key, required this.of, required this.percent});

  @override
  ConsumerState<_Ring> createState() => _RingState();
}

class _RingState extends ConsumerState<_Ring>
    with SingleTickerProviderStateMixin {
  /// Made by the first step: most covers never have one.
  AnimationController? _run;
  late Animation<double> _value = AlwaysStoppedAnimation(_share);
  Animation<double> _opacity = const AlwaysStoppedAnimation(1);

  /// What is being downloaded, to tell the end from a stop.
  Set<String> _tracks = const {};

  /// Still in sight after its download.
  bool _leaving = false;

  double get _share => (widget.percent ?? 0).clamp(0, 100) / 100;

  @override
  void initState() {
    super.initState();
    _readTracks();
  }

  void _readTracks() {
    if (widget.percent == null) return;
    final id = widget.of.id;
    _tracks = ref.read(downloadServiceProvider).batches[id] ?? {id};
  }

  @override
  void didUpdateWidget(_Ring old) {
    super.didUpdateWidget(old);
    _readTracks();
    if (old.percent == widget.percent) return;
    if (widget.percent == null) {
      _leave();
    } else if (old.percent == null && !_leaving) {
      _value = AlwaysStoppedAnimation(_share);
      _opacity = const AlwaysStoppedAnimation(1);
    } else {
      _leaving = false;
      _opacity = const AlwaysStoppedAnimation(1);
      _go(_share, FlumaelMotion.move(context, FlumaelMotion.state));
    }
  }

  void _leave() {
    final here = ref.read(downloadServiceProvider).fullyDownloadedIds;
    _leaving = true;
    _go(
      _tracks.every(here.contains) ? 1 : _value.value,
      FlumaelMotion.micro,
      atOnce: FlumaelMotion.reduced(context),
    );
    _opacity = Tween(
      begin: 1.0,
      end: 0.0,
    ).chain(CurveTween(curve: FlumaelMotion.reverseCurve)).animate(_run!);
  }

  /// The ring to [share], from where it is.
  void _go(double share, Duration duration, {bool atOnce = false}) {
    final run = _run ??= AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status.isCompleted && _leaving) setState(() => _leaving = false);
      });
    if (atOnce || duration == Duration.zero) {
      _value = AlwaysStoppedAnimation(share);
    } else {
      _value = Tween(
        begin: _value.value,
        end: share,
      ).chain(CurveTween(curve: FlumaelMotion.curve)).animate(run);
    }
    if (duration == Duration.zero) {
      run.stop();
    } else {
      run
        ..duration = duration
        ..forward(from: 0);
    }
  }

  @override
  void dispose() {
    _run?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final percent = widget.percent;
    if (percent == null && !_leaving) return const SizedBox.shrink();
    final DownloadRing(:size, :color, :ground) = widget.of;
    final l10n = AppLocalizations.of(context);
    final ring = Center(
      child: SizedBox.square(
        dimension: size,
        child: AnimatedBuilder(
          animation: _value,
          builder: (context, _) => CircularProgressIndicator(
            // One song whose length nobody said.
            value: percent != null && percent < 0
                ? (FlumaelMotion.reduced(context) ? 0.7 : null)
                : _value.value,
            strokeWidth: DownloadRing.stroke,
            strokeAlign: CircularProgressIndicator.strokeAlignInside,
            color: color,
            backgroundColor: color.withValues(alpha: DownloadRing.trackAlpha),
          ),
        ),
      ),
    );
    return IgnorePointer(
      child: Semantics(
        label: percent == null
            ? null
            : percent < 0
            ? l10n.trackDownloading
            : l10n.trackDownloadingPercent(percent),
        excludeSemantics: true,
        child: FadeTransition(
          opacity: _opacity,
          child: ground == null
              ? ring
              : DecoratedBox(decoration: ground, child: ring),
        ),
      ),
    );
  }
}
