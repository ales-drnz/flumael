import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/flumael/cover_scope.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/wall/reading_albums.dart';
import 'package:flumael/shared/widgets/wall/wall_covers.dart';
import 'package:flumael/shared/widgets/wall/wall_grid.dart';
import 'package:flumael/shared/widgets/wall/wall_view.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/home/for_you/stage_section.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The user's server while its files are read for the first time, from an
/// empty library: null at any other time, and always for a server that answers
/// by itself.
final firstReadingProvider = Provider<String?>((ref) {
  if (ref.watch(activeRoomLibraryProvider.select((r) => r != null))) {
    return null;
  }
  final own = ref.watch(ownServerIdProvider);
  final reading = ref.watch(
    localIndexingProvider.select(
      (s) => s.isIndexing && s.first ? s.activeServerId : null,
    ),
  );
  return reading == own ? reading : null;
});

enum _Phase {
  /// Home alone.
  home,

  /// The wall alone: there is nothing to put on Home yet.
  reading,

  /// Home is there, unseen, and the covers wait for their places on it.
  ending,

  /// They go to them.
  leaving,
}

/// Home, and in its place while the first library is read a wall that fills
/// with its covers. Then those that Home shows fly to where it shows them.
class FirstReading extends ConsumerStatefulWidget {
  final Widget home;

  const FirstReading({super.key, required this.home});

  @override
  ConsumerState<FirstReading> createState() => _FirstReadingState();
}

class _FirstReadingState extends ConsumerState<FirstReading>
    with SingleTickerProviderStateMixin {
  /// The albums looked at: more than the squares of a large window.
  static const int _most = 200;

  /// How many of the newest hang for sure in the end: Home shows those.
  static const int _newest = 12;

  /// The longest the end waits for the last covers, and for Home's own.
  static const Duration _look = Duration(milliseconds: 60);
  static const int _forCovers = 15;
  static const int _forHome = 40;

  late final AnimationController _leave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: 1,
  );
  late final Animation<double> _homeIn = CurvedAnimation(
    parent: _leave,
    curve: const Interval(0.5, 0.85, curve: Curves.easeInOut),
  );
  late final Animation<double> _way = CurvedAnimation(
    parent: _leave,
    curve: const Interval(0.08, 0.7, curve: Curves.easeInOutCubic),
  );
  late final Animation<double> _wallOut = CurvedAnimation(
    parent: ReverseAnimation(_leave),
    curve: const Interval(0, 0.15),
  );
  late final Animation<double> _cardOut = CurvedAnimation(
    parent: ReverseAnimation(_leave),
    curve: const Interval(0.75, 1),
  );

  late final WallCovers _covers = WallCovers(ref);
  final GlobalKey _homeKey = GlobalKey();
  final GlobalKey _stackKey = GlobalKey();

  _Phase _phase = _Phase.home;
  ReadingAlbums? _albums;
  Timer? _waiting;
  WallGrid? _grid;

  /// The squares under the card.
  Set<WallCell> _taken = const {};
  final List<MediaEntity> _found = [];
  final Set<String> _known = {};
  List<MediaEntity> _latest = const [];
  ({int albums, int artists, int songs}) _counts = _none;
  Map<WallCell, WallPlace> _places = const {};

  static const _none = (albums: 0, artists: 0, songs: 0);

  @override
  void initState() {
    super.initState();
    if (ref.read(firstReadingProvider) != null) _begin();
  }

  @override
  void dispose() {
    _albums?.dispose();
    _waiting?.cancel();
    _leave.dispose();
    _covers.dispose();
    super.dispose();
  }

  void _begin() {
    _clear();
    _phase = _Phase.reading;
    _leave.value = 0;
    _albums = ReadingAlbums(
      service: () => ref.read(musicServiceControllerProvider.notifier).service,
      most: _most,
      // Out of sight nothing is asked for.
      ready: () =>
          TickerMode.valuesOf(context).enabled &&
          ref.read(localIndexingProvider).total > 0,
      onFound: _onFound,
    )..start();
  }

  void _clear() {
    _albums?.dispose();
    _albums = null;
    _waiting?.cancel();
    _found.clear();
    _known.clear();
    _latest = const [];
    _places = const {};
    _counts = _none;
    _grid = null;
  }

  void _onFound(List<MediaEntity> found) {
    if (!mounted) return;
    _latest = found;
    _found.addAll(found.where((a) => _known.add(a.id)));
    _hang();
    unawaited(_count());
  }

  Future<void> _count() async {
    try {
      final c = await ref
          .read(musicServiceControllerProvider.notifier)
          .service
          ?.getCounts();
      if (c == null || !mounted || _phase == _Phase.home) return;
      setState(
        () => _counts = (albums: c.albums, artists: c.artists, songs: c.songs),
      );
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'library',
        key: 'first-counts',
        context: 'the figures of a library being read',
      );
    }
  }

  /// As much of the wall as was read of the library: full, it is done.
  void _hang() {
    final grid = _grid;
    if (grid == null || _found.isEmpty) return;
    final cells = [
      for (final c in grid.cells)
        if (!_taken.contains(c)) c,
    ];
    final full = _phase != _Phase.reading;
    final share = ref.read(localIndexingProvider).progress;
    _covers.hang(
      grid,
      first: full ? _firstOf(cells) : const {},
      others: List.of(_found),
      cells: cells.take(full ? cells.length : (share * cells.length).ceil()),
    );
  }

  /// The newest that found no square take those of others.
  Map<WallCell, MediaEntity> _firstOf(List<WallCell> cells) {
    final newest = _latest.take(_newest).toList();
    final kept = {for (final a in newest) ?_covers.cellOf(a.id)};
    final free = cells.where((c) => !kept.contains(c)).iterator;
    return {
      for (final a in newest)
        if (_covers.cellOf(a.id) == null && free.moveNext()) free.current: a,
    };
  }

  Future<void> _end() async {
    final albums = _albums;
    albums?.stop();
    await albums?.look(last: true);
    if (!mounted || _phase != _Phase.reading || _albums != albums) return;
    setState(() => _phase = _Phase.ending);
    _hang();
    var looks = 0;
    var before = -1;
    _waiting = Timer.periodic(_look, (_) {
      looks++;
      final places = _covers.isEmpty
          ? const <WallCell, WallPlace>{}
          : _placesOnHome();
      final still = places.length == before;
      before = places.length;
      final ready =
          (_covers.isDone || looks >= _forCovers) &&
          (places.isNotEmpty && still ||
              looks >= (_covers.isEmpty ? _forCovers : _forHome));
      if (ready) _go(places);
    });
  }

  void _go(Map<WallCell, WallPlace> places) {
    _waiting?.cancel();
    final still = FlumaelMotion.reduced(context);
    _leave.duration = still
        ? FlumaelMotion.swapIn
        : const Duration(milliseconds: 1100);
    setState(() {
      _phase = _Phase.leaving;
      _places = still ? const {} : places;
    });
    _leave.forward(from: 0).whenComplete(() {
      if (!mounted || _phase != _Phase.leaving) return;
      setState(() {
        _phase = _Phase.home;
        _clear();
      });
      _covers.takeDown();
    });
  }

  /// Another server is in use, or a room: this wall is of neither.
  void _drop() {
    _clear();
    _covers.takeDown();
    _phase = _Phase.home;
    _leave.value = 1;
  }

  /// Where Home draws the covers of the wall, each once and where it is
  /// largest, as far as they can be seen.
  Map<WallCell, WallPlace> _placesOnHome() {
    final page = _stackKey.currentContext?.findRenderObject();
    final home = _homeKey.currentContext;
    final grid = _grid;
    if (page is! RenderBox || home == null || grid == null) return const {};
    final cells = {
      for (final cell in grid.cells)
        if (_covers[cell] case final album?) album.id: cell,
    };
    final places = <WallCell, WallPlace>{};
    void visit(Element e) {
      final w = e.widget;
      if (w is Offstage && w.offstage) return;
      if (w is CommonImage) {
        if (w.artwork case SingleArtworkRef(:final itemId)) {
          final cell = cells[itemId];
          final box = e.renderObject;
          if (cell == null || box is! RenderBox) return;
          final place = _seen(box, page, w.borderRadius);
          final other = places[cell];
          if (place != null &&
              (other == null || place.rect.width > other.rect.width)) {
            places[cell] = place;
          }
        }
        return;
      }
      e.visitChildElements(visit);
    }

    home.visitChildElements(visit);
    return places;
  }

  /// What is seen of [box] on [page]: what stands around may cut it.
  static WallPlace? _seen(RenderBox box, RenderBox page, double? corner) {
    if (!box.attached || !box.hasSize || box.size.isEmpty) return null;
    var rect = Offset.zero & box.size;
    var cut = false;
    RenderObject child = box;
    while (child != page) {
      final parent = child.parent;
      if (parent == null) return null;
      final m = Matrix4.identity();
      parent.applyPaintTransform(child, m);
      rect = MatrixUtils.transformRect(m, rect);
      if (parent.describeApproximatePaintClip(child) case final clip?) {
        final left = rect.intersect(clip);
        cut =
            cut ||
            (left.width - rect.width).abs() > 1 ||
            (left.height - rect.height).abs() > 1;
        rect = left;
      }
      child = parent;
    }
    rect = rect.intersect(Offset.zero & page.size);
    // Hardly in sight.
    if (rect.width < 24 || rect.height < 24) return null;
    return (
      rect: rect,
      corner: cut ? FlumaelShape.xl : corner ?? artworkBorderRadius(rect.width),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(firstReadingProvider, (before, now) {
      if (now != null) {
        setState(_begin);
      } else if (ref.read(ownServerIdProvider) == before &&
          ref.read(activeRoomLibraryProvider) == null) {
        unawaited(_end());
      } else {
        setState(_drop);
      }
    });
    // The wall fills as the library is read.
    ref.listen(
      localIndexingProvider.select((s) => (s.progress * 100).floor()),
      (_, _) {
        if (_phase == _Phase.reading) _hang();
      },
    );
    final alone = _phase == _Phase.home;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Stack(
        key: _stackKey,
        fit: StackFit.expand,
        children: [
          if (_phase != _Phase.reading)
            IgnorePointer(
              key: _homeKey,
              ignoring: !alone,
              child: FadeTransition(opacity: _homeIn, child: widget.home),
            ),
          if (!alone)
            Material(
              key: const ValueKey('wall'),
              type: MaterialType.transparency,
              child: IgnorePointer(
                ignoring: _phase != _Phase.reading,
                child: PageBar.bareOf(context)
                    ? _wall()
                    : PageBar.over(context, child: _wall()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _wall() => LayoutBuilder(
    builder: (context, c) {
      final grid = WallGrid.whole(
        c.biggest,
        edge: context.isWide ? StageMetrics.edge : PageInset.of(context),
      );
      final (cell, down) = _ReadingCard.placeOn(context, grid);
      final taken = {
        for (var x = 0; x < _ReadingCard.across; x++)
          for (var y = 0; y < down; y++) (cell.$1 + x, cell.$2 + y),
      };
      if (grid != _grid || !setEquals(taken, _taken)) {
        // What hangs is hung again round the card.
        if (grid == _grid) _covers.rehang();
        _grid = grid;
        _taken = taken;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _phase != _Phase.home) _hang();
        });
      }
      return ClipRect(
        clipBehavior: _phase == _Phase.leaving ? Clip.none : Clip.hardEdge,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: FadeTransition(
                opacity: _wallOut,
                child: ListenableBuilder(
                  listenable: Listenable.merge([_covers, _leave]),
                  builder: (context, _) => WallView(
                    grid: grid,
                    covers: _covers,
                    stay: _places.keys.toSet(),
                    taken: _taken,
                    whole: true,
                    bare: false,
                    going:
                        _phase == _Phase.leaving &&
                            !FlumaelMotion.reduced(context)
                        ? _leave.value * 1.1
                        : null,
                    places: _onWall(context),
                    way: _way.value,
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: grid.rect(cell, across: _ReadingCard.across, down: down),
              child: FadeTransition(
                opacity: _cardOut,
                child: _ReadingCard(counts: _counts),
              ),
            ),
          ],
        ),
      );
    },
  );

  /// The places of the covers from where the wall starts: under a phone's bar.
  Map<WallCell, WallPlace> _onWall(BuildContext context) {
    if (_places.isEmpty) return _places;
    final page = _stackKey.currentContext?.findRenderObject();
    final wall = context.findRenderObject();
    if (page is! RenderBox || wall is! RenderBox || !wall.attached) {
      return _places;
    }
    final by = wall.localToGlobal(Offset.zero, ancestor: page);
    return _places.map(
      (cell, p) => MapEntry(cell, (rect: p.rect.shift(-by), corner: p.corner)),
    );
  }
}

/// The figures as they climb, and the one way to stop: a card on the squares
/// of the wall, four of them wide.
class _ReadingCard extends ConsumerWidget {
  final ({int albums, int artists, int songs}) counts;

  const _ReadingCard({required this.counts});

  /// How many squares wide.
  static const int across = 4;

  static const double _pad = FlumaelTokens.boxPad;

  static double _figureOf(BuildContext context) => context.isWide ? 48 : 38;

  /// The words stand further in, clear of the corner.
  static double _inOf(BuildContext context) => context.isWide ? 8 : 4;

  /// In the middle of what is seen of the wall, over the dock.
  static (WallCell, int) placeOn(BuildContext context, WallGrid grid) {
    final text = MediaQuery.textScalerOf(context);
    final height =
        2 * (_pad + _inOf(context)) +
        text.scale(16) * 1.4 +
        text.scale(_figureOf(context)) * 1.15 +
        FlumaelTokens.inlineGap +
        math.max(
          FlumaelTokens.controlM,
          // Large, the words of the last line take two.
          text.scale(16) * 1.4 * (text.scale(16) > 19 ? 2 : 1),
        );
    final down = math.max(2, grid.rowsFor(height));
    final seen = grid.window.height - MediaQuery.paddingOf(context).bottom;
    final rows = ((seen - grid.top + grid.gap) / grid.pitch).floor();
    return (
      ((grid.columns - across) ~/ 2, math.max(0, (rows - down) ~/ 2)),
      down,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inset = _inOf(context);
    final l10n = AppLocalizations.of(context);
    final nf = NumberFormat.decimalPattern(l10n.localeName);
    final looking = ref.watch(
      localIndexingProvider.select((s) => s.isIndexing && s.total == 0),
    );
    Widget climbing(int to, Widget Function(int now) builder) =>
        SpringTo.number(
          value: to.toDouble(),
          spring: FlumaelSprings.calm,
          builder: (context, v, _) => builder(v.round()),
        );
    // In the colour of what plays, as a page's header.
    return CoverScope.header(
      artwork: null,
      child: Builder(
        builder: (context) {
          final t = FlumaelTokens.of(context);
          final ink = t.ink;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: t.ground,
              borderRadius: BorderRadius.circular(FlumaelShape.pane),
            ),
            child: Padding(
              padding: const EdgeInsets.all(_pad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(inset, inset, inset, 0),
                    child: Text(
                      l10n.homeReadingTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FlumaelTokens.text(16, color: ink, height: 1.4),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: climbing(
                        counts.songs,
                        (n) => Text(
                          l10n.homeReadingSongs(n, nf.format(n)),
                          maxLines: 1,
                          style: FlumaelTokens.text(
                            _figureOf(context),
                            color: ink,
                            weight: FontWeight.w700,
                            height: 1.15,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: FlumaelTokens.controlGap,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: inset, bottom: inset),
                          child: looking
                              ? Text(
                                  l10n.settingsServersScanning,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: FlumaelTokens.text(
                                    16,
                                    color: ink,
                                    height: 1.4,
                                  ),
                                )
                              : climbing(
                                  counts.albums,
                                  (albums) => climbing(
                                    counts.artists,
                                    (artists) => Text(
                                      l10n.homeReadingRest(
                                        albums,
                                        nf.format(albums),
                                        artists,
                                        nf.format(artists),
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: FlumaelTokens.text(
                                        16,
                                        color: ink,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      FlumaelButton(
                        label: l10n.commonStop,
                        style: FlumaelButtonStyle.soft,
                        onTap: () => confirmStopIndexing(context, ref),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
