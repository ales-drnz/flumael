import 'dart:ui' show PointerDeviceKind;

import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One value out of many on a wheel: turned by a finger or a mouse, pressed,
/// or moved with the arrows. It starts on its [name], which is no value: what
/// is chosen is only what the user chose.
class WheelPicker extends StatefulWidget {
  /// What is chosen, "Month": the first line of the wheel.
  final String name;
  final List<String> values;

  /// The place in [values], null back on the name.
  final ValueChanged<int?> onChanged;

  const WheelPicker({
    super.key,
    required this.name,
    required this.values,
    required this.onChanged,
  });

  /// A line, at the usual text size.
  static const double line = 44;

  /// Five lines are in sight, or three where they would take more than this
  /// share of the window: a low one, or a large text.
  static const double _share = 0.32;

  @override
  State<WheelPicker> createState() => _WheelPickerState();
}

class _WheelPickerState extends State<WheelPicker> {
  final _wheel = FixedExtentScrollController();
  final _focus = FocusNode();

  /// The line in the middle: 0 is the name.
  int _at = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _wheel.dispose();
    super.dispose();
  }

  String _said(int line) => line == 0 ? widget.name : widget.values[line - 1];

  /// To a screen reader, which has the name already.
  String _heard(int line) => line == 0
      ? AppLocalizations.of(context).wheelNotChosen
      : widget.values[line - 1];

  void _turned(int line) {
    HapticFeedback.selectionClick();
    setState(() => _at = line);
    widget.onChanged(line == 0 ? null : line - 1);
  }

  void _by(int lines) {
    final to = (_at + lines).clamp(0, widget.values.length);
    if (to == _at) return;
    final time = FlumaelMotion.move(context, FlumaelMotion.state);
    if (time == Duration.zero) return _wheel.jumpToItem(to);
    _wheel.animateToItem(to, duration: time, curve: FlumaelMotion.curve);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final lines = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.pageDown => 10,
      LogicalKeyboardKey.pageUp => -10,
      _ => 0,
    };
    if (lines == 0) return KeyEventResult.ignored;
    _by(lines);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final line = MediaQuery.textScalerOf(context).scale(WheelPicker.line);
    final last = widget.values.length;
    final inSight =
        5 * line > MediaQuery.sizeOf(context).height * WheelPicker._share
        ? 3
        : 5;
    return Semantics(
      container: true,
      label: widget.name,
      value: _heard(_at),
      increasedValue: _at < last ? _heard(_at + 1) : null,
      decreasedValue: _at > 0 ? _heard(_at - 1) : null,
      onIncrease: _at < last ? () => _by(1) : null,
      onDecrease: _at > 0 ? () => _by(-1) : null,
      child: ExcludeSemantics(
        child: Focus(
          focusNode: _focus,
          onKeyEvent: _onKey,
          child: SizedBox(
            height: line * inSight,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: line,
                  decoration: ShapeDecoration(
                    color: FillLevel.control(context),
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: _focus.hasFocus ? t.primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  onTapUp: (tap) {
                    _focus.requestFocus();
                    final middle = line * inSight / 2;
                    _by(((tap.localPosition.dy - middle) / line).round());
                  },
                  child: ScrollConfiguration(
                    // A mouse turns it too, and it has no bar.
                    behavior: ScrollConfiguration.of(context).copyWith(
                      scrollbars: false,
                      dragDevices: PointerDeviceKind.values.toSet(),
                    ),
                    child: ListWheelScrollView.useDelegate(
                      controller: _wheel,
                      itemExtent: line,
                      physics: const FixedExtentScrollPhysics(),
                      onSelectedItemChanged: _turned,
                      childDelegate: ListWheelChildBuilderDelegate(
                        childCount: last + 1,
                        builder: (context, i) => Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: FlumaelTokens.controlGap,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _said(i),
                                maxLines: 1,
                                style: FlumaelTokens.titleM(
                                  color: i == _at && i > 0 ? t.ink : t.inkMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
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
