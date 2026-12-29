import 'dart:async';

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_volume_provider.dart';
import 'package:flumael/shared/widgets/flumael/dock_pill.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

IconData _volumeIcon(double v) => v <= 0.001
    ? AppIcons.volume_off
    : (v < 0.5 ? AppIcons.volume_down : AppIcons.volume_up);

/// Under the wheel [child] turns the volume, a notch at a time, and the page
/// behind it stays where it is.
class VolumeWheel extends ConsumerStatefulWidget {
  final Widget child;

  const VolumeWheel({super.key, required this.child});

  /// How far a touchpad goes for a notch: less than one of a wheel's.
  static const double travel = 30;

  @override
  ConsumerState<VolumeWheel> createState() => _VolumeWheelState();
}

class _VolumeWheelState extends ConsumerState<VolumeWheel> {
  double _turned = 0;

  void _onScroll(PointerSignalEvent event) {
    if (event is PointerScrollEvent) _go(event.scrollDelta.dy);
  }

  void _go(double dy) {
    if (dy == 0) return;
    if (dy.sign != _turned.sign) _turned = 0;
    _turned += dy;
    if (_turned.abs() < VolumeWheel.travel) return;
    _turned = 0;
    ref.read(playerVolumeProvider.notifier).turn(dy < 0 ? 1 : -1);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerSignal: (event) => GestureBinding.instance.pointerSignalResolver
        .register(event, _onScroll),
    // Two fingers on a touchpad: no wheel, and the other way round.
    onPointerPanZoomStart: (_) => _turned = 0,
    onPointerPanZoomUpdate: (event) => _go(-event.panDelta.dy),
    child: widget.child,
  );
}

/// The volume where it stands alone in a row: a circle that grows into its own
/// slider, and the row makes room for it.
class PlayerVolumeButton extends StatelessWidget {
  final double size;

  /// Filled as the buttons over a cover are.
  final bool overCover;

  /// No fill while closed: a glyph like those beside it.
  final bool bare;

  /// How wide it is once open.
  final double length;

  const PlayerVolumeButton({
    super.key,
    this.size = FlumaelTokens.controlM,
    this.overCover = false,
    this.bare = false,
    this.length = most,
  });

  static const double most = 200;

  @override
  Widget build(BuildContext context) => VolumeMorph(
    thickness: size,
    length: length,
    overCover: overCover,
    bare: bare,
    builder: (context, swell, volume) => SizedBox(
      width: swell.lengthOf(size, length),
      height: size,
      child: volume,
    ),
  );
}

/// How open the volume is, for what stands beside it.
@immutable
class VolumeSwell {
  /// 0 a circle, 1 the slider.
  final double open;

  /// Whether it is, or is on its way to be.
  final bool opened;
  final VoidCallback close;

  const VolumeSwell(this.open, {required this.opened, required this.close});

  /// How long it is, from a circle of [thickness] to a slider of [length].
  double lengthOf(double thickness, double length) =>
      thickness + (length - thickness) * open;
}

/// The speaker, a circle that grows into the slider itself: the part of it in
/// the primary colour is the level. It starts from the speaker's own circle and
/// ends round, so that closed it is that circle again and no edge ever cuts it.
///
/// Pressed it opens, and dragged it sets the level in the same gesture. Open,
/// its speaker mutes. It closes by itself after [rest], for a press elsewhere
/// and with Esc. From the keyboard it is one control: Enter opens it, the
/// arrows turn it.
///
/// [builder] lays it out, [length] long when it is open: with less than room
/// for a slider its speaker only mutes.
class VolumeMorph extends ConsumerStatefulWidget {
  final Axis axis;
  final double thickness;
  final double length;
  final bool overCover;
  final bool bare;
  final Widget Function(BuildContext context, VolumeSwell swell, Widget volume)
  builder;

  const VolumeMorph({
    super.key,
    this.axis = Axis.horizontal,
    this.thickness = DockPill.height,
    required this.length,
    this.overCover = false,
    this.bare = false,
    required this.builder,
  });

  /// How long it stays open untouched.
  static const Duration rest = Duration(seconds: 2);

  @override
  ConsumerState<VolumeMorph> createState() => _VolumeMorphState();
}

class _VolumeMorphState extends ConsumerState<VolumeMorph> {
  final _node = FocusNode(debugLabel: 'volume');
  final _box = GlobalKey(debugLabel: 'volume');

  bool _open = false;
  bool _dragging = false;
  bool _hovered = false;
  bool _focused = false;
  Timer? _idle;

  /// Where a drag began, and how far it has gone.
  double _from = 0;
  double _gone = 0;

  /// While it counts, the level stands in the speaker's place.
  Timer? _told;

  bool get _lying => widget.axis == Axis.horizontal;
  bool get _opens => widget.length >= widget.thickness * 1.5;
  PlayerVolume get _volume => ref.read(playerVolumeProvider.notifier);

  @override
  void dispose() {
    _idle?.cancel();
    _told?.cancel();
    _node.dispose();
    super.dispose();
  }

  void _show() {
    if (!_open) {
      _told?.cancel();
      setState(() {
        _told = null;
        _open = true;
      });
    }
    _wait();
  }

  void _close() {
    _idle?.cancel();
    if (_open) setState(() => _open = false);
  }

  /// Counts [VolumeMorph.rest] again. Never under a finger, nor for who gets
  /// there with a keyboard or a screen reader.
  void _wait() {
    _idle?.cancel();
    if (!_open ||
        _dragging ||
        _focused ||
        MediaQuery.accessibleNavigationOf(context)) {
      return;
    }
    _idle = Timer(VolumeMorph.rest, _close);
  }

  /// Says the level a key or the wheel has just set, where no slider does.
  void _tell() {
    if (_open) return _wait();
    _told?.cancel();
    setState(() {
      _told = Timer(const Duration(milliseconds: 1200), () {
        setState(() => _told = null);
      });
    });
  }

  void _set(double level) => _volume.setVolume(level.clamp(0.0, 1.0));

  /// How far along itself a place in it is, and the whole of it.
  (double, double) _along(Offset at) {
    final size = _box.currentContext!.size!;
    return _lying ? (at.dx, size.width) : (size.height - at.dy, size.height);
  }

  /// The level a place stands for: they begin where the speaker ends.
  double _levelAt(double at, double whole) {
    final way = whole - widget.thickness;
    return way <= 0 ? 0 : ((at - widget.thickness) / way).clamp(0.0, 1.0);
  }

  void _onTapUp(TapUpDetails d) {
    final (at, whole) = _along(d.localPosition);
    if (!_open && _opens) return _show();
    if (!_open || at < widget.thickness) {
      _volume.toggleMute();
      if (!_open) _tell();
    } else {
      _set(_levelAt(at, whole));
    }
    _wait();
  }

  void _onDragStart(DragStartDetails d) {
    final (at, whole) = _along(d.localPosition);
    _from = ref.read(playerVolumeProvider);
    _gone = 0;
    if (_open && at >= widget.thickness) {
      _from = _levelAt(at, whole);
      _set(_from);
    }
    setState(() => _dragging = true);
    _opens ? _show() : _tell();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    _gone += _lying ? d.delta.dx : -d.delta.dy;
    final way = _opens
        ? widget.length - widget.thickness
        : widget.thickness * 3;
    _set(_from + _gone / way);
    if (!_opens) _tell();
  }

  void _onDragEnd() {
    setState(() => _dragging = false);
    _wait();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        keys.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      if (_open) {
        _close();
      } else if (_opens) {
        _show();
      } else {
        _volume.toggleMute();
        _tell();
      }
      return KeyEventResult.handled;
    }
    if (!_open) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.escape) {
      _close();
    } else if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowRight) {
      _volume.turn(1);
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowLeft) {
      _volume.turn(-1);
    } else if (key == LogicalKeyboardKey.home) {
      _set(0);
    } else if (key == LogicalKeyboardKey.end) {
      _set(1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final level = ref.watch(playerVolumeProvider).clamp(0.0, 1.0);
    ref.listen(volumeTurnsProvider, (_, _) => _tell());
    String said(double level) => '${(level * 100).round()}%';
    return SpringTo.number(
      value: _open ? 1 : 0,
      spring: FlumaelSprings.calm,
      builder: (context, at, _) {
        final open = at.clamp(0.0, 1.0);
        final volume = TapRegion(
          onTapOutside: _open ? (_) => _close() : null,
          child: Semantics(
            container: true,
            slider: true,
            label: l10n.playerVolume,
            value: said(level),
            increasedValue: said((level + PlayerVolume.notch).clamp(0.0, 1.0)),
            decreasedValue: said((level - PlayerVolume.notch).clamp(0.0, 1.0)),
            onIncrease: () => _volume.turn(1),
            onDecrease: () => _volume.turn(-1),
            onTap: _opens && !_open ? _show : _volume.toggleMute,
            excludeSemantics: true,
            child: Focus(
              focusNode: _node,
              onKeyEvent: _onKey,
              onFocusChange: (has) {
                setState(() => _focused = has);
                _wait();
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _hovered = true),
                onExit: (_) => setState(() => _hovered = false),
                child: VolumeWheel(
                  child: GestureDetector(
                    key: const ValueKey('player_volume_button'),
                    behavior: HitTestBehavior.opaque,
                    dragStartBehavior: DragStartBehavior.down,
                    onTapUp: _onTapUp,
                    onHorizontalDragStart: _lying ? _onDragStart : null,
                    onHorizontalDragUpdate: _lying ? _onDragUpdate : null,
                    onHorizontalDragEnd: _lying ? (_) => _onDragEnd() : null,
                    onHorizontalDragCancel: _lying && _dragging
                        ? _onDragEnd
                        : null,
                    onVerticalDragStart: _lying ? null : _onDragStart,
                    onVerticalDragUpdate: _lying ? null : _onDragUpdate,
                    onVerticalDragEnd: _lying ? null : (_) => _onDragEnd(),
                    onVerticalDragCancel: !_lying && _dragging
                        ? _onDragEnd
                        : null,
                    child: Tooltip(
                      message: _open ? '' : l10n.playerVolume,
                      child: _VolumeShape(
                        key: _box,
                        axis: widget.axis,
                        thickness: widget.thickness,
                        overCover: widget.overCover,
                        bare: widget.bare,
                        level: level,
                        open: open,
                        glides: !_dragging,
                        told: _told != null,
                        hovered: _hovered && !_open,
                        focused: _focused,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        return widget.builder(
          context,
          VolumeSwell(open, opened: _open, close: _close),
          volume,
        );
      },
    );
  }
}

/// What the volume looks like, as large as it is given.
class _VolumeShape extends StatelessWidget {
  final Axis axis;
  final double thickness;
  final bool overCover;
  final bool bare;
  final double level;
  final double open;

  /// The level goes to a new place; under a finger it is there.
  final bool glides;
  final bool told;
  final bool hovered;
  final bool focused;

  const _VolumeShape({
    super.key,
    required this.axis,
    required this.thickness,
    required this.overCover,
    required this.bare,
    required this.level,
    required this.open,
    required this.glides,
    required this.told,
    required this.hovered,
    required this.focused,
  });

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final lying = axis == Axis.horizontal;
    final ground = overCover ? t.secondaryContainer : t.surfaceContainerHigh;
    final ink = overCover
        ? t.onSecondaryContainer
        : bare && open == 0
        ? t.onSurfaceVariant
        : t.onSurface;
    final glyph = thickness == DockPill.height
        ? 24.0
        : FlumaelIconButton.glyphFor(thickness);
    final figures = '${(level * 100).round()}';
    // The figures come at the end of the way, once there is room for them.
    final written = ((open - 0.75) * 4).clamp(0.0, 1.0);
    // Almost closed the fill turns into the ground under it. The ink changes
    // halfway, all at once: two inks crossing would hide the glyph.
    final filled = (open * 3).clamp(0.0, 1.0);
    final rest = bare ? ground.withValues(alpha: ground.a * filled) : ground;

    Widget text(String text, double size, Color ink) => Text(
      text,
      maxLines: 1,
      textScaler: TextScaler.noScaling,
      style: FlumaelTokens.figures(
        size: size,
        color: ink,
      ).copyWith(fontWeight: FontWeight.w600),
    );

    Widget layer(Color ink, double told) => Stack(
      children: [
        Positioned(
          left: 0,
          bottom: 0,
          width: thickness,
          height: thickness,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                _volumeIcon(level),
                size: glyph,
                color: ink.withValues(alpha: ink.a * (1 - told)),
              ),
              if (told > 0)
                text('$figures%', 13, ink.withValues(alpha: ink.a * told)),
            ],
          ),
        ),
        if (written > 0)
          Positioned(
            left: lying ? null : 0,
            right: lying ? thickness * 0.36 : 0,
            top: lying ? 0 : thickness * 0.32,
            bottom: lying ? 0 : null,
            child: Center(
              child: text(figures, 14, ink.withValues(alpha: ink.a * written)),
            ),
          ),
      ],
    );

    return CustomPaint(
      foregroundPainter: focused
          ? _Ring(t.secondary, corner: thickness / 2)
          : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(thickness / 2),
        child: ColoredBox(
          color: hovered
              ? Color.alphaBlend(
                  ink.withValues(alpha: FlumaelTokens.hoverAlpha),
                  rest,
                )
              : rest,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: told ? 1 : 0),
            duration: FlumaelMotion.micro,
            builder: (context, told, _) => Stack(
              fit: StackFit.expand,
              children: [
                layer(ink, told),
                if (open > 0)
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: level),
                    duration: glides
                        ? FlumaelMotion.move(context, FlumaelMotion.state)
                        : Duration.zero,
                    curve: FlumaelMotion.curve,
                    builder: (context, level, child) => ClipRRect(
                      clipper: _Filled(axis, thickness, level),
                      child: child,
                    ),
                    child: ColoredBox(
                      color: Color.lerp(
                        bare ? ground.withValues(alpha: 0) : ground,
                        t.primary,
                        filled,
                      )!,
                      child: layer(filled < 0.5 ? ink : t.onPrimary, told),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The part up to the level, from the left or from the bottom: a pill that is
/// the speaker's circle at none and the whole slider at full.
class _Filled extends CustomClipper<RRect> {
  final Axis axis;
  final double thickness;
  final double level;

  const _Filled(this.axis, this.thickness, this.level);

  @override
  RRect getClip(Size size) {
    double upTo(double whole) => thickness + (whole - thickness) * level;
    return RRect.fromRectAndRadius(
      axis == Axis.horizontal
          ? Rect.fromLTWH(0, 0, upTo(size.width), size.height)
          : Rect.fromLTRB(
              0,
              size.height - upTo(size.height),
              size.width,
              size.height,
            ),
      Radius.circular(thickness / 2),
    );
  }

  @override
  bool shouldReclip(_Filled old) =>
      old.level != level || old.axis != axis || old.thickness != thickness;
}

class _Ring extends CustomPainter {
  final Color color;
  final double corner;

  const _Ring(this.color, {required this.corner});

  @override
  void paint(Canvas canvas, Size size) {
    const out = FlumaelTokens.focusRingGap + FlumaelTokens.focusRingWidth / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(corner),
      ).inflate(out),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = FlumaelTokens.focusRingWidth,
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.color != color || old.corner != corner;
}
