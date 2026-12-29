/// Tells a tap from a drag on a small control: [moved] turns true once the
/// pointer has gone further than the slop.
class PillInteractionTracker {
  double? _startDx;
  bool _moved = false;

  bool get moved => _moved;

  void beginPress({double? startDx}) {
    _startDx = startDx;
    _moved = false;
  }

  bool updateMove({required double dx, required double slop}) {
    final start = _startDx;
    if (start != null && (dx - start).abs() >= slop) _moved = true;
    return _moved;
  }

  void clearMovement() {
    _startDx = null;
    _moved = false;
  }
}
