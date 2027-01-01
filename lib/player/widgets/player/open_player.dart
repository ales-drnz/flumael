import 'dart:io';
import 'dart:math' as math;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/back_follow.dart';
import 'package:flumael/player/audio/providers/air_play_provider.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/widgets/player/air_play_button.dart';
import 'package:flumael/player/widgets/player/phone_player.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_pages.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/player_volume.dart';
import 'package:flumael/player/widgets/player/playing_choices.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_slider.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The player over the whole window: on a phone the cover, with its pages in
/// a sheet pulled up over it ([PhonePlayer]); on a wide window the cover
/// alone, or beside one of them.
class OpenPlayer extends StatelessWidget {
  final PlayerView view;
  final ValueChanged<PlayerView> onView;
  final VoidCallback onClose;
  final bool wide;

  /// Where a phone's sheet answers the way back.
  final PlayerBack? back;

  /// Whether a narrow window has the volume: a phone's own keys are the
  /// volume, a desktop window has none.
  /// Mutable only for tests, which show a phone on a desktop.
  @visibleForTesting
  static bool showsVolume = !(Platform.isAndroid || Platform.isIOS);

  const OpenPlayer({
    super.key,
    required this.view,
    required this.onView,
    required this.onClose,
    required this.wide,
    this.back,
  });

  /// From the window's bottom to a message over a wide player: inside the
  /// cover's lower edge, clear of the controls under it.
  static double wideFoot(BuildContext context) =>
      math.max(
        FlumaelTokens.paneGap,
        MediaQuery.viewPaddingOf(context).bottom,
      ) +
      (_Wide._low(context) ? _Wide._lowFoot : _Wide._footOf(context)) +
      FlumaelTokens.itemGap;

  @override
  Widget build(BuildContext context) => wide
      ? _Wide(view: view, onView: onView, onClose: onClose)
      : PhonePlayer(
          view: view,
          onView: onView,
          onClose: onClose,
          volume: showsVolume,
          back: back,
        );
}

class _Wide extends StatelessWidget {
  final PlayerView view;
  final ValueChanged<PlayerView> onView;
  final VoidCallback onClose;

  const _Wide({
    required this.view,
    required this.onView,
    required this.onClose,
  });

  static const double _inset = 32;

  /// The transport's height, and of the names and the tools at its sides.
  static const double _row = 64;

  /// From the window's gap to the pages above and to the controls below.
  static const double _edge = 24;

  /// From the pages to the cover.
  static const double _top = 20;

  /// The controls are as far from the cover as from the window's edge.
  static const double _over = _edge + FlumaelTokens.paneGap;

  /// The last glyph ends on the line of the pages above it.
  static const double _glyph = 20;
  static const double _end = _inset - (FlumaelTokens.controlL - _glyph) / 2;

  /// A lower window has the names, the controls, the bar and the tools in one
  /// row.
  static const double _tall = 640;
  static bool _low(BuildContext context) =>
      MediaQuery.sizeOf(context).height < _tall;
  static const double _lowFoot = _over + _row + _edge;

  /// The bar with its times.
  static double _barOf(BuildContext context) =>
      WavySeekBar.height + MediaQuery.textScalerOf(context).scale(20);

  /// It is the bar's line that is as far from the cover as the rest: the room
  /// round it only takes the finger.
  static const double _overBar = _over - WavySeekBar.height / 2;

  /// What stands under the cover: the bar, the transport, the window's gap.
  static double _footOf(BuildContext context) =>
      _overBar + _barOf(context) + FlumaelTokens.controlGap + _row + _edge;

  /// The least that is left at the two sides of the transport.
  static const double _sideGap = 24;

  /// How wide the transport is at most, for the tools to have their room and
  /// the names as much.
  static double _middleRoom(double width) =>
      width - 2 * (_sideGap + _toolsWidth + _end);

  /// The least the transport is wide, under a small cover.
  static const double _leastMiddle = 360;

  /// How large the cover is alone. Past [_StageState._beside] it grows only as
  /// far as the transport under it does.
  static double _coverFor(Size room) => math.min(
    math.max(
      _StageState._beside,
      math.min(_StageState._most, _middleRoom(room.width)),
    ),
    math.min(room.height, room.width - 2 * _inset),
  );

  /// What the open volume leaves of the bar.
  static const double _leastBar = 120;

  /// What the name of another output leaves of it: a shorter bar has no name.
  static const double _barBesideName = 200;

  static const double _toolGap = 4;

  /// The heart, the volume, AirPlay where the system has it, the menu and the
  /// way back, at rest.
  static double get _toolsWidth {
    final tools = AirPlayOutput.isSupported ? 5 : 4;
    return tools * FlumaelTokens.controlL + (tools - 1) * _toolGap;
  }

  @override
  Widget build(BuildContext context) {
    final low = _low(context);
    return SafeArea(
      minimum: const EdgeInsets.all(FlumaelTokens.paneGap),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(_inset, _edge, _inset, _top),
            child: Align(
              alignment: Alignment.centerRight,
              child: PlayerPages(view: view, onView: onView),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final foot = low ? _lowFoot : _footOf(context);
                final stage = Size(c.maxWidth, math.max(0, c.maxHeight - foot));
                final cover = _coverFor(stage);
                return Column(
                  children: [
                    SizedBox.fromSize(
                      size: stage,
                      child: _Stage(view: view, alone: cover),
                    ),
                    Expanded(
                      child: low
                          ? _lowRow()
                          : _controls(context, c.maxWidth, cover),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// The bar and the transport in the middle of the window, as wide as the
  /// [cover] over them; the names and the tools at their sides, level with
  /// Play.
  Widget _controls(BuildContext context, double width, double cover) {
    final room = _middleRoom(width);
    final middle = math.min(math.max(cover, _leastMiddle), room);
    final side = (width - middle) / 2;
    final controls = Padding(
      padding: const EdgeInsets.only(top: _overBar, bottom: _edge),
      child: Column(
        children: [
          SizedBox(
            width: middle,
            height: _barOf(context),
            child: const OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 0,
              maxHeight: double.infinity,
              child: PlayerProgress(),
            ),
          ),
          const SizedBox(height: FlumaelTokens.controlGap),
          SizedBox(
            height: _row,
            child: Row(
              children: [
                SizedBox(width: side),
                SizedBox(width: middle, child: const PlayerTransport.wide()),
                SizedBox(
                  width: side,
                  child: Padding(
                    padding: const EdgeInsets.only(left: _sideGap, right: _end),
                    child: _SideTools(
                      nameRoom: side - _sideGap - _end - _toolsWidth,
                      onClose: onClose,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Stack(
      children: [
        controls,
        Positioned(
          left: _inset,
          bottom: 0,
          width: side - _inset - _sideGap,
          child: const _Names(size: 24),
        ),
      ],
    );
  }

  /// All of it in one row, under a low window's cover.
  Widget _lowRow() => Padding(
    // The names have the room above and below the row too.
    padding: const EdgeInsets.fromLTRB(_inset, _over - _edge, _end, 0),
    child: LayoutBuilder(
      builder: (context, c) {
        final gap = c.maxWidth < 1120 ? FlumaelTokens.itemGap : _inset;
        // The bar has a third of the row at least: Play gives it the
        // room first, then the names, each down to its least.
        final room =
            c.maxWidth - 3 * gap - _toolsWidth - PlayerTransport.modesWidth;
        final free = room - c.maxWidth / 3;
        final most = (c.maxWidth * 0.2).clamp(170.0, 300.0);
        final transport = math.min(
          (c.maxWidth * 0.29).clamp(220.0, 400.0),
          math.max(220.0, free - most),
        );
        final names = (free - transport).clamp(170.0, most);
        final bar = room - transport - names;
        return Row(
          children: [
            SizedBox(width: names, child: const _Names()),
            SizedBox(width: gap),
            SizedBox(
              width: transport + PlayerTransport.modesWidth,
              child: const PlayerTransport.wide(),
            ),
            SizedBox(width: gap),
            const Expanded(
              child: SizedBox(
                height: _row,
                child: OverflowBox(
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: PlayerProgress(level: true),
                ),
              ),
            ),
            SizedBox(width: gap),
            _tools(context, bar),
          ],
        );
      },
    ),
  );

  /// What stands at the end of the one row, beside a bar [bar] wide.
  Widget _tools(BuildContext context, double bar) => Consumer(
    builder: (context, ref, _) {
      final airPlay = AirPlayOutput.isSupported;
      final room = math.min(AirPlayButton.mostName, bar - _barBesideName);
      final named =
          airPlay &&
          room >= AirPlayButton.leastName &&
          ref.watch(airPlayOutputProvider) != null;
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _toolGap,
        children: [
          const PlayingHeart(),
          PlayerVolumeButton(
            size: FlumaelTokens.controlL,
            bare: true,
            length: math.min(
              PlayerVolumeButton.most,
              FlumaelTokens.controlL + bar - (named ? room : 0) - _leastBar,
            ),
          ),
          if (airPlay) AirPlayButton(nameRoom: math.max(0, room)),
          const PlayingMenu(),
          _Close(onClose),
        ],
      );
    },
  );
}

/// The names beside the transport, level with its middle: taller than it with
/// larger text, or in a room.
class _Names extends StatelessWidget {
  final double size;

  const _Names({this.size = 22});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _Wide._row + 2 * _Wide._edge,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(child: PlayingTitle(size: size, album: true, centred: true)),
        const UnderNames(),
      ],
    ),
  );
}

class _Close extends StatelessWidget {
  final VoidCallback onClose;

  const _Close(this.onClose);

  @override
  Widget build(BuildContext context) => FlumaelIconButton(
    icon: AppIcons.close_fullscreen,
    size: FlumaelTokens.controlL,
    iconSize: _Wide._glyph,
    tooltip: AppLocalizations.of(context).playerClose,
    onTap: onClose,
  );
}

/// The tools at the end of the controls: glyphs alone. The volume opens
/// towards the names and over the heart, and moves nothing.
class _SideTools extends StatelessWidget {
  /// What is left for the name of another output.
  final double nameRoom;
  final VoidCallback onClose;

  const _SideTools({required this.nameRoom, required this.onClose});

  @override
  Widget build(BuildContext context) => Row(
    spacing: _Wide._toolGap,
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, c) => VolumeMorph(
            thickness: FlumaelTokens.controlL,
            length: math.min(PlayerVolumeButton.most, c.maxWidth),
            bare: true,
            builder: (context, swell, volume) => Stack(
              alignment: Alignment.centerRight,
              children: [
                Padding(
                  padding: const EdgeInsets.only(
                    right: FlumaelTokens.controlL + _Wide._toolGap,
                  ),
                  child: IgnorePointer(
                    ignoring: swell.opened,
                    child: Opacity(
                      opacity: (1 - swell.open * 3).clamp(0.0, 1.0),
                      child: const PlayingHeart(),
                    ),
                  ),
                ),
                SizedBox(
                  width: swell.lengthOf(
                    FlumaelTokens.controlL,
                    math.min(PlayerVolumeButton.most, c.maxWidth),
                  ),
                  height: FlumaelTokens.controlL,
                  child: volume,
                ),
              ],
            ),
          ),
        ),
      ),
      if (AirPlayOutput.isSupported)
        AirPlayButton(nameRoom: math.max(0, nameRoom)),
      const PlayingMenu(),
      _Close(onClose),
    ],
  );
}

/// The cover of a wide window: alone in the middle, or smaller at the left
/// with a page beside it.
///
/// It goes from one place to the other in one movement, painted over the
/// page, which only fades: the page stands where it ends up, at its final
/// width, from its first frame, and is gone once the cover is alone.
class _Stage extends StatefulWidget {
  final PlayerView view;

  /// How large the cover is alone.
  final double alone;

  const _Stage({required this.view, required this.alone});

  @override
  State<_Stage> createState() => _StageState();
}

class _StageState extends State<_Stage> with SingleTickerProviderStateMixin {
  /// The most the cover is alone.
  static const double _most = 1080;

  /// The most the cover and the page's words are wide side by side: the
  /// same, so the two are a pair in the middle of a very wide window.
  static const double _beside = 720;

  /// The page's own rows hang their fill outside their text: the panel
  /// brings that room as its inset.
  static const double _hang = 24;
  static const double _gap = 64 - _hang;

  /// 0 = the cover alone, 1 = beside the page.
  late final AnimationController _place = AnimationController(
    vsync: this,
    value: _target,
  )..addStatusListener(_onStatus);

  /// The page is out for the first part of the way and the last one back,
  /// while the cover is still over most of its place.
  late final Animation<double> _pageFade = _place.drive(
    CurveTween(curve: const Interval(0.3, 1)),
  );

  /// The last page asked for: the one that fades out behind the cover.
  late PlayerView _page = widget.view;

  bool get _coverAlone => widget.view == PlayerView.cover;
  double get _target => _coverAlone ? 0 : 1;

  @override
  void didUpdateWidget(_Stage old) {
    super.didUpdateWidget(old);
    if (!_coverAlone) _page = widget.view;
    if (_coverAlone == (old.view == PlayerView.cover)) return;
    if (FlumaelMotion.reduced(context)) {
      // Only the page fades.
      _coverAlone
          ? _place.animateBack(0, duration: FlumaelMotion.micro)
          : _place.animateTo(1, duration: FlumaelMotion.micro);
      return;
    }
    // From wherever it is, so a change of mind half way turns it round.
    final spring = ArrivingSpring(
      FlumaelSprings.surface,
      from: _place.value,
      to: _target,
      velocity: _place.velocity,
    );
    _coverAlone ? _place.animateBackWith(spring) : _place.animateWith(spring);
  }

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed) setState(() {});
  }

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = FlumaelMotion.reduced(context);
    return LayoutBuilder(
      builder: (context, c) {
        const inset = _Wide._inset;
        final width = c.maxWidth - inset * 2;
        Rect square(double left, double size) =>
            Rect.fromLTWH(left, (c.maxHeight - size) / 2, size, size);
        final large = widget.alone;
        final small = math.min(_beside, math.min(c.maxHeight, width * 0.44));
        final alone = square((c.maxWidth - large) / 2, large);
        final page = math.min(_beside, width - small - _gap - _hang);
        final free = width - small - _gap - _hang - page;
        final beside = square(inset + free / 2, small);
        final pageLeft = beside.right + _gap;
        return Stack(
          children: [
            if (!_place.isDismissed)
              Positioned(
                key: const ValueKey('page'),
                left: pageLeft,
                top: 0,
                bottom: 0,
                width: page + _hang * 2,
                child: IgnorePointer(
                  ignoring: _coverAlone,
                  child: ExcludeFocus(
                    excluding: _coverAlone,
                    child: ExcludeSemantics(
                      excluding: _coverAlone,
                      child: FadeTransition(
                        opacity: _pageFade,
                        alwaysIncludeSemantics: true,
                        child: PlayerPanel(
                          view: _page,
                          inset: _hang,
                          top: beside.top,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            AnimatedBuilder(
              key: const ValueKey('cover'),
              animation: _place,
              builder: (context, _) {
                final rect = Rect.lerp(
                  alone,
                  beside,
                  reduced ? _target : _place.value,
                )!;
                return Positioned.fromRect(
                  rect: rect,
                  // It decodes as stored at any size, so growing costs a
                  // layout and no new bitmap.
                  child: PlayingCover(
                    size: rect.width,
                    radius: FlumaelShape.cover,
                    flies: true,
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
