import 'dart:math' as math;

/// The chance of one day: the same for the same day, server and mix, another
/// one tomorrow.
///
/// Every draw comes from a hash of its own id, not from a shared sequence, so
/// one track more in the library does not reshuffle the others. The hash is
/// our own because `Object.hash` changes with every launch.
class DayDraw {
  final String _salt;

  DayDraw(String serverId, int day, [String mix = ''])
    : _salt = '$serverId|$day|$mix|';

  /// Multiplies a score: usually near 1, sometimes well above. Ordering by
  /// `score * factor(id, 1)` draws in proportion to the scores; a smaller
  /// [spread] stays closer to their order, and 0 is their order.
  double factor(String id, double spread) {
    final u = (_hash('$_salt$id') + 0.5) / 0x100000000;
    return math.pow(-math.log(u), -spread).toDouble();
  }

  /// FNV-1a, with a last mix so that ids that differ in one digit land far
  /// apart. Products are split to stay exact within 53 bits.
  static int _hash(String text) {
    var h = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      h = _multiply(h ^ unit, 0x01000193);
    }
    h = _multiply(h ^ (h >>> 16), 0x85ebca6b);
    h = _multiply(h ^ (h >>> 13), 0xc2b2ae35);
    return h ^ (h >>> 16);
  }

  static int _multiply(int a, int b) =>
      ((a & 0xffff) * b + ((((a >>> 16) * b) & 0xffff) << 16)) & 0xffffffff;
}
