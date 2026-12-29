part of 'stage_section.dart';

/// In the place of the stage while the first mixes are made: the music it is
/// made of goes through it. Every cover takes the open place in its turn, over
/// the one before, and brings its colour; the words stay where they are.
class _FirstMixes extends ConsumerStatefulWidget {
  final double width;
  final double height;

  /// How many stand in it, the open one and the strips.
  final int places;

  const _FirstMixes({
    required this.width,
    required this.height,
    this.places = 1,
  });

  /// How long a cover takes to come over the one before.
  static const Duration sweep = Duration(milliseconds: 1060);

  @override
  ConsumerState<_FirstMixes> createState() => _FirstMixesState();
}

class _FirstMixesState extends ConsumerState<_FirstMixes>
    with SingleTickerProviderStateMixin {
  /// A cover's turn: it stands, then the next one comes over it.
  static const Duration _turn = Duration(milliseconds: 2800);
  static const double _stands = 0.62;

  late final AnimationController _run =
      AnimationController(vsync: this, duration: _turn)
        ..addStatusListener((status) {
          if (status != AnimationStatus.completed) return;
          setState(() => _open++);
          _run.value = 0;
          _follow();
        });

  /// The open one, counting every turn.
  int _open = 0;

  /// Where the covers begin: what stood before they were known has none.
  int? _from;

  List<ArtworkRef> _covers = const [];

  double get _way => Curves.easeInOutCubic.transform(
    ((_run.value - _stands) / (1 - _stands)).clamp(0.0, 1.0),
  );

  bool get _moves =>
      _covers.length > 1 &&
      WavySeekBar.animate &&
      !FlumaelMotion.reduced(context);

  void _follow() {
    if (_moves) {
      if (!_run.isAnimating) unawaited(_run.forward());
    } else {
      _run.value = 0;
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  ArtworkRef? _coverOf(int i) {
    final from = _from;
    return from == null || i < from
        ? null
        : _covers[(i - from) % _covers.length];
  }

  @override
  Widget build(BuildContext context) {
    final server = ref.watch(currentServerIdProvider);
    _covers = {
      for (final item in arrivalItems(ref)) ?item.toArtworkRef(server),
    }.take(8).toList();
    if (_covers.isEmpty) {
      _from = null;
    } else {
      _from ??= _open;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow();
    });

    final l10n = AppLocalizations.of(context);
    const gap = StageMetrics.gap;
    const step = StageMetrics.strip + gap;
    final shown = widget.places;
    final open = widget.width - (shown - 1) * step;
    return Semantics(
      container: true,
      liveRegion: true,
      label: '${l10n.mixesFirstTitle}. ${l10n.mixesFirstBody}',
      excludeSemantics: true,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: ClipRect(
          child: AnimatedBuilder(
            animation: _run,
            builder: (context, _) {
              final way = _way;
              double leftOf(int i) => open + gap + (i - 1) * step;
              return Stack(
                children: [
                  for (var i = 0; i <= shown; i++)
                    if (switch (i) {
                          0 => (0.0, open),
                          1 => (
                            lerpDouble(leftOf(1), 0, way)!,
                            lerpDouble(StageMetrics.strip, open, way)!,
                          ),
                          _ => (leftOf(i) - step * way, StageMetrics.strip),
                        }
                        case (final left, final width))
                      Positioned(
                        key: ValueKey(_open + i),
                        left: left,
                        width: width,
                        top: 0,
                        bottom: 0,
                        child: _Passing(
                          cover: _coverOf(_open + i),
                          full: open,
                          left: left,
                          upright: shown == 1,
                          // It draws nearer for as long as it is seen.
                          near: switch (i) {
                            0 => 1 + _run.value,
                            1 => way == 0 ? 0 : _run.value,
                            _ => 0,
                          },
                          large: i < 2,
                        ),
                      ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One cover on its way through the stage, cut to where it is. Its veil and
/// the words stand still in the open place, so that the colour goes over them.
class _Passing extends StatelessWidget {
  final ArtworkRef? cover;
  final double full;
  final double left;

  /// A card: the words are at its foot, and the cover over them.
  final bool upright;

  /// How many turns it has been coming nearer.
  final double near;
  final bool large;

  const _Passing({
    required this.cover,
    required this.full,
    required this.left,
    required this.upright,
    required this.near,
    required this.large,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    clipBehavior: Clip.antiAliasWithSaveLayer,
    borderRadius: BorderRadius.circular(StageMetrics.corner),
    child: CoverScope.surface(
      artwork: cover,
      child: Builder(
        builder: (context) {
          final t = FlumaelTokens.of(context);
          final ground = cover == null ? t.soft : t.ground;
          return Stack(
            children: [
              Positioned.fill(child: ColoredBox(color: ground)),
              if (cover != null) ...[
                Positioned.fill(
                  child: Transform.scale(
                    scale: 1 + 0.03 * near,
                    child: FittedBox(
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.25),
                      clipBehavior: Clip.hardEdge,
                      child: CommonImage(
                        artwork: cover,
                        placeholderIcon: AppIcons.album,
                        width: full,
                        height: full,
                        borderRadius: 0,
                        sharp: large,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: -left,
                  width: full,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: StageMetrics.veil(ground, upright: upright),
                    ),
                  ),
                ),
              ],
              Positioned(
                left: StageMetrics._left - left,
                top: StageMetrics._top,
                bottom: StageMetrics._top,
                width: upright
                    ? full - 2 * StageMetrics._left
                    : StageMetrics.wordsIn(full),
                child: _FirstWords(upright: upright),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _FirstWords extends StatelessWidget {
  final bool upright;

  const _FirstWords({required this.upright});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: StageMetrics._scaler(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: upright
            ? MainAxisAlignment.end
            : MainAxisAlignment.center,
        children: [
          TitleText(
            l10n.mixesFirstTitle,
            role: TitleRole.page,
            maxLines: 3,
            wholeWords: true,
          ),
          const SizedBox(height: FlumaelTokens.inlineGap),
          Text(
            l10n.mixesFirstBody,
            style: FlumaelTokens.body(color: FlumaelTokens.of(context).ink),
          ),
        ],
      ),
    );
  }
}
