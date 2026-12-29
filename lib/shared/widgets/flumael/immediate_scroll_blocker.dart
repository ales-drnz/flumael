import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

/// Directional drag recognizer of the slider, so that a parent [Scrollable] can
/// still scroll vertically when the gesture starts on top of it.
///
/// Behavior:
/// - On pointer-down, tracking starts but the arena is NOT claimed yet.
/// - If horizontal movement exceeds [_slop] and dominates vertical movement →
///   accept (widget wins, scrolling is blocked).
/// - If vertical movement exceeds [_slop] and dominates horizontal movement →
///   reject (scroll view wins).
/// - On pointer-up before either threshold is crossed → accept (tap).
///
/// Host widgets subscribe via [onAccepted] / [onRejected] callbacks and
/// gate their own pointer handlers on the accepted state so they don't
/// mutate user state while the arena is still undecided.
class ImmediateScrollBlocker extends OneSequenceGestureRecognizer {
  ImmediateScrollBlocker({this.onAccepted, this.onRejected});

  final VoidCallback? onAccepted;
  final VoidCallback? onRejected;

  /// Horizontal/vertical dominance threshold. Kept well below
  /// [kTouchSlop] so the widget wins the arena before a typical parent
  /// [Scrollable] (which uses `kTouchSlop`), making the thumb react
  /// almost instantly to a horizontal drag.
  static const double _slop = 4.0;

  Offset? _downPosition;
  bool _resolved = false;

  @override
  String get debugDescription => 'directional scroll blocker';

  @override
  void addAllowedPointer(PointerDownEvent event) {
    startTrackingPointer(event.pointer, event.transform);
    _downPosition = event.position;
    _resolved = false;
  }

  @override
  void handleEvent(PointerEvent event) {
    if (_resolved) {
      if (!event.down) stopTrackingIfPointerNoLongerDown(event);
      return;
    }
    final down = _downPosition;
    if (event is PointerMoveEvent && down != null) {
      final delta = event.position - down;
      final ax = delta.dx.abs();
      final ay = delta.dy.abs();
      if (ax > _slop && ax >= ay) {
        _resolve(GestureDisposition.accepted);
      } else if (ay > _slop && ay > ax) {
        _resolve(GestureDisposition.rejected);
        stopTrackingPointer(event.pointer);
      }
    } else if (event is PointerUpEvent) {
      // Tap with negligible movement → claim so taps still register.
      _resolve(GestureDisposition.accepted);
      stopTrackingIfPointerNoLongerDown(event);
    } else if (event is PointerCancelEvent) {
      _resolve(GestureDisposition.rejected);
      stopTrackingIfPointerNoLongerDown(event);
    }
  }

  void _resolve(GestureDisposition disposition) {
    if (_resolved) return;
    _resolved = true;
    resolve(disposition);
  }

  @override
  void acceptGesture(int pointer) {
    onAccepted?.call();
  }

  @override
  void rejectGesture(int pointer) {
    onRejected?.call();
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}
}
