import 'dart:async';

import 'package:flumael/infrastructure/domain/lyrics.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/lyrics_settings_provider.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/lyrics/lyric_line.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class SyncedLyricsView extends ConsumerStatefulWidget {
  final LyricsDocument document;
  final double fontSize;

  /// Round the lines: little above the first, and under the last enough for
  /// it to reach the middle of the panel.
  final EdgeInsets padding;

  /// How much later than the file says the lines are sung. In here every
  /// position is the file's.
  final Duration shift;

  const SyncedLyricsView({
    super.key,
    required this.document,
    required this.fontSize,
    required this.padding,
    this.shift = Duration.zero,
  });

  @override
  ConsumerState<SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends ConsumerState<SyncedLyricsView>
    with TickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();

  /// Brings the line being sung to the middle. Sent to the next one on its
  /// way it keeps its speed: on a fast song it never stops between two.
  late final AnimationController _follower = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => _scrollController.position.jumpTo(_follower.value));
  final List<GlobalKey> _lineKeys = [];

  /// Whether each line is the one being sung: from one to the next only the
  /// two of them are built again.
  final List<ValueNotifier<bool>> _sung = [];

  // --- Position interpolation ---
  late final Ticker _ticker;
  // The last real position received from the engine stream.
  Duration _anchorPosition = Duration.zero;
  // Wall-clock instant corresponding to _anchorPosition.
  DateTime _anchorTime = DateTime.now();
  // Whether the player is currently playing (gating interpolation).
  bool _isPlaying = false;
  // The interpolated display position. Updated every frame by the ticker
  // WITHOUT setState — only the active syllable line listens (via a
  // ValueListenableBuilder), so per-frame fill updates repaint one line
  // instead of rebuilding the whole list.
  late final ValueNotifier<Duration> _positionNotifier;

  // --- UI state ---
  int _currentIndex = -1;
  bool _isUserScrolling = false;
  bool _isReady = false;
  Timer? _scrollResumeTimer;
  Timer? _nextLine;

  List<LyricsLine> get _lines => widget.document.lines;

  /// An unsynced file has no current line and must not be tracked. Every
  /// line sits at [Duration.zero], so "the last line at or before the
  /// position" is the *final* line for any position at all — the screen
  /// would scroll to the bottom on open and stay there.
  bool get _isSynced => widget.document.isSynced;

  @override
  void initState() {
    super.initState();
    _updateKeys();

    // Seed initial state synchronously so the first build is already correct.
    final initialPos =
        (ref.read(playerPositionProvider).value ?? Duration.zero) -
        widget.shift;
    final initialPlaying =
        ref.read(playerControllerProvider).value?.playing ?? false;

    _anchorPosition = initialPos;
    _anchorTime = DateTime.now();
    _isPlaying = initialPlaying;
    _positionNotifier = ValueNotifier(initialPos);
    _setCurrent(_calculateCurrentIndex(initialPos));

    // Smooth interpolation, only while a line timed word by word is being
    // sung (see [_follow]).
    _ticker = createTicker((_) {
      if (!mounted) return;
      _advanceTo(_anchorPosition + DateTime.now().difference(_anchorTime));
    });
    _follow();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_currentIndex != -1) _scrollToIndex(_currentIndex, animated: false);
      setState(() => _isReady = true);
    });
  }

  /// Keeps up with the song: frame by frame while the line being sung fills
  /// word by word, otherwise with one timer to the next line. Paused, or
  /// with an unsynced file, neither runs.
  void _follow() {
    _nextLine?.cancel();
    final sung = _currentIndex;
    final words = sung >= 0 && _lines[sung].syllables.isNotEmpty;
    final runs = _isPlaying && _isSynced;
    if (runs && words) {
      if (!_ticker.isActive) _ticker.start();
      return;
    }
    _ticker.stop();
    if (!runs || sung + 1 >= _lines.length) return;
    final next = _lines[sung + 1].startTime;
    final now = _anchorPosition + DateTime.now().difference(_anchorTime);
    final left = next - now;
    _nextLine = Timer(left.isNegative ? Duration.zero : left, () {
      if (mounted) _advanceTo(next);
    });
  }

  void _setCurrent(int index) {
    if (index == _currentIndex) return;
    if (_currentIndex != -1) _sung[_currentIndex].value = false;
    _currentIndex = index;
    if (index != -1) _sung[index].value = true;
  }

  /// Publishes a new display position, and the line it is in.
  void _advanceTo(Duration interpolated) {
    if (interpolated == _positionNotifier.value) return;
    _positionNotifier.value = interpolated;

    final newIndex = _calculateCurrentIndex(interpolated);
    if (newIndex == _currentIndex) return;
    _setCurrent(newIndex);
    _follow();
    if (!_isUserScrolling && newIndex != -1) {
      _scrollToIndex(newIndex);
    }
  }

  @override
  void didUpdateWidget(SyncedLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final moved = oldWidget.shift - widget.shift;
    if (moved != Duration.zero) _anchorPosition += moved;
    if (widget.document != oldWidget.document) {
      _updateKeys();
      _scrollResumeTimer?.cancel();
      _follower.stop();
      _isUserScrolling = false;
      _setCurrent(_calculateCurrentIndex(_positionNotifier.value));
      _follow();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
    } else if (moved != Duration.zero) {
      _advanceTo(_positionNotifier.value + moved);
      _follow();
    }
  }

  void _updateKeys() {
    _lineKeys.clear();
    _disposeSung();
    _currentIndex = -1;
    for (int i = 0; i < _lines.length; i++) {
      _lineKeys.add(GlobalKey());
      _sung.add(ValueNotifier(false));
    }
  }

  void _disposeSung() {
    for (final line in _sung) {
      line.dispose();
    }
    _sung.clear();
  }

  int _calculateCurrentIndex(Duration position) {
    if (!_isSynced) return -1;
    for (int i = _lines.length - 1; i >= 0; i--) {
      if (position >= _lines[i].startTime) return i;
    }
    return -1;
  }

  void _scrollToIndex(int index, {bool animated = true}) {
    if (index < 0 || index >= _lineKeys.length) return;
    final line = _lineKeys[index].currentContext?.findRenderObject();
    if (line == null || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    final to = RenderAbstractViewport.of(line)
        .getOffsetToReveal(line, 0.5)
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    final velocity = _follower.isAnimating ? _follower.velocity : 0.0;
    _follower.stop();
    if (!animated || FlumaelMotion.reduced(context)) {
      position.jumpTo(to);
      return;
    }
    if (position.pixels == to && velocity == 0) return;
    unawaited(
      _follower.animateWith(
        ArrivingSpring(
          FlumaelSprings.follow,
          from: position.pixels,
          to: to,
          velocity: velocity,
        ),
      ),
    );
  }

  /// Left alone after a scroll by hand, it goes back to the line being sung,
  /// also when the next is far: not while paused, when it is being read.
  void _resume() {
    _isUserScrolling = false;
    if (_isPlaying) _scrollToIndex(_currentIndex);
  }

  void _onLineTap(int index) {
    final line = _lines[index];
    _scrollResumeTimer?.cancel();

    // Update the anchor at once so the ticker shows the seeked position on the
    // very next frame, whenever the stream emits.
    _anchorPosition = line.startTime;
    _anchorTime = DateTime.now();
    _positionNotifier.value = line.startTime;

    _setCurrent(index);
    _isUserScrolling = false;
    _follow();
    _scrollToIndex(index);

    final controller = ref.read(playerControllerProvider.notifier);
    final at = line.startTime + widget.shift;
    controller.seek(at.isNegative ? Duration.zero : at);
    if (!_isPlaying) controller.play();
  }

  @override
  Widget build(BuildContext context) {
    // Re-anchor position whenever the engine emits a real update. While
    // paused the ticker is stopped, so external seeks (progress bar) are
    // reflected here directly.
    ref.listen<AsyncValue<Duration>>(playerPositionProvider, (_, next) {
      final position = next.value;
      if (position == null) return;
      final p = position - widget.shift;
      _anchorPosition = p;
      _anchorTime = DateTime.now();
      if (_ticker.isActive) return;
      _advanceTo(p);
      _follow();
    });

    // Start and stop the interpolation ticker with the playback, so a paused
    // player burns zero frames.
    ref.listen<AsyncValue<PlaybackSnapshot>>(playerControllerProvider, (
      prev,
      next,
    ) {
      final prevPlaying = prev?.value?.playing;
      final nowPlaying = next.value?.playing;
      if (nowPlaying == null || nowPlaying == prevPlaying) return;

      if (!nowPlaying) {
        // Player just paused: anchor at current interpolated position so the
        // display holds where it is.
        _anchorPosition = _positionNotifier.value;
        _anchorTime = DateTime.now();
      } else {
        // Player just resumed: reset clock anchor so we don't jump forward.
        _anchorTime = DateTime.now();
      }
      _isPlaying = nowPlaying;
      _follow();
    });

    final translationMode = ref.watch(lyricsSettingsProvider);
    // A guest without the controls goes nowhere from here, as in the bar.
    final seeks =
        _isSynced &&
        ref.watch(roomControlsProvider.select((c) => c.canControl));

    // Its own layer: a syllable filling repaints the lyrics every frame.
    return RepaintBoundary(
      child: AnimatedOpacity(
        duration: FlumaelMotion.swap(context, FlumaelMotion.surfaceIn),
        opacity: _isReady ? 1.0 : 0.0,
        child: NotificationListener<UserScrollNotification>(
          onNotification: (notification) {
            if (notification.direction != ScrollDirection.idle) {
              _isUserScrolling = true;
              _follower.stop();
              _scrollResumeTimer?.cancel();
            } else {
              _scrollResumeTimer?.cancel();
              _scrollResumeTimer = Timer(const Duration(seconds: 3), _resume);
            }
            return false;
          },
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: widget.padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(_lines.length, (index) {
                  final line = _lines[index];
                  return GestureDetector(
                    onTap: seeks ? () => _onLineTap(index) : null,
                    child: Padding(
                      key: _lineKeys[index],
                      padding: EdgeInsets.symmetric(
                        vertical: lyricLinePadding(widget.fontSize),
                      ),
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _sung[index],
                        builder: (context, sung, _) => SpringTo.number(
                          value: sung ? lyricSungScale : 1,
                          spring: FlumaelSprings.spatial,
                          builder: (context, scale, line) => Transform.scale(
                            scale: scale,
                            alignment: Alignment.centerLeft,
                            child: line,
                          ),
                          child: LyricLine(
                            line: line,
                            // An unsynced file has no line being sung, so
                            // every line renders at full strength — dimming
                            // all of them would just make the whole screen
                            // unreadable.
                            isActive: sung || !_isSynced,
                            fontSize: widget.fontSize,
                            translationMode: translationMode,
                            positionNotifier: _positionNotifier,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _nextLine?.cancel();
    _scrollResumeTimer?.cancel();
    _follower.dispose();
    _scrollController.dispose();
    _positionNotifier.dispose();
    _disposeSung();
    super.dispose();
  }
}
