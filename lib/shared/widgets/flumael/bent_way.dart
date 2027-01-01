import 'dart:ui';

/// The way of a picture whose place may move while it goes there, as when the
/// list it belongs to changes: from where it is seen it bends to the new one,
/// and never jumps.
class BentWay {
  Rect? _end;
  Rect? _seen;
  Rect _off = Rect.zero;
  double _from = 1;
  bool? _back;

  /// Less than this is its place going along with what it stands on.
  static const double _jump = 4;

  /// Where it is seen: [straight] is where it would be had [end] always been
  /// its place, [left] how much of the way is left, and [back] which way.
  Rect at(
    Rect straight, {
    required Rect end,
    required double left,
    bool back = false,
  }) {
    if ((_end, _seen) case (
      final before?,
      final seen?,
    ) when (before.center - end.center).distance > _jump || _back != back) {
      _off = Rect.fromLTRB(
        seen.left - straight.left,
        seen.top - straight.top,
        seen.right - straight.right,
        seen.bottom - straight.bottom,
      );
      _from = left;
    }
    _end = end;
    _back = back;
    final much = _from <= 0 ? 0.0 : (left / _from).clamp(0.0, 1.0);
    return _seen = Rect.fromLTRB(
      straight.left + _off.left * much,
      straight.top + _off.top * much,
      straight.right + _off.right * much,
      straight.bottom + _off.bottom * much,
    );
  }
}
