import 'dart:convert';
import 'dart:typed_data';

/// The squares of a QR code (ISO/IEC 18004) that holds a text as bytes, with
/// the medium correction: a fifteenth of it may be covered or out of focus.
class QrCode {
  /// How many squares a side has.
  final int side;
  final List<bool> _dark;

  /// The squares that say how to read the others, and are never masked.
  final List<bool> _fixed;

  bool isDark(int x, int y) => _dark[y * side + x];

  QrCode._(int version)
    : side = version * 4 + 17,
      _dark = List.filled(_area(version), false),
      _fixed = List.filled(_area(version), false);

  static int _area(int version) => (version * 4 + 17) * (version * 4 + 17);

  /// The bytes of correction in each block, and how many blocks there are, of
  /// each version from the first.
  static const _correction = [
    10, 16, 26, 18, 24, 16, 18, 22, 22, 26, //
    30, 22, 22, 24, 24, 28, 28, 26, 26, 26,
  ];
  static const _blocks = [
    1, 1, 1, 2, 2, 4, 4, 4, 5, 5, //
    5, 8, 9, 9, 10, 10, 11, 13, 14, 16,
  ];

  /// Null for a text too long: over some 600 letters.
  static QrCode? of(String text) {
    final bytes = utf8.encode(text);
    for (var version = 1; version <= _blocks.length; version++) {
      final room =
          _allBytes(version) - _correction[version - 1] * _blocks[version - 1];
      final lengthBits = version < 10 ? 8 : 16;
      if (4 + lengthBits + bytes.length * 8 > room * 8) continue;
      final code = QrCode._(version)
        .._drawFixed(version)
        .._drawData(_withCorrection(version, _dataOf(bytes, lengthBits, room)));
      code._chooseMask();
      return code;
    }
    return null;
  }

  static Uint8List _dataOf(List<int> bytes, int lengthBits, int room) {
    final bits = <int>[];
    void add(int value, int count) {
      for (var i = count - 1; i >= 0; i--) {
        bits.add(value >> i & 1);
      }
    }

    // As bytes, how many, and the bytes.
    add(4, 4);
    add(bytes.length, lengthBits);
    for (final b in bytes) {
      add(b, 8);
    }
    add(0, (room * 8 - bits.length).clamp(0, 4));
    add(0, -bits.length % 8);
    for (var pad = 0xEC; bits.length < room * 8; pad ^= 0xEC ^ 0x11) {
      add(pad, 8);
    }
    final data = Uint8List(room);
    for (final (i, bit) in bits.indexed) {
      data[i >> 3] |= bit << (7 - (i & 7));
    }
    return data;
  }

  /// How many bytes a version holds, the correction's among them.
  static int _allBytes(int version) {
    var squares = (16 * version + 128) * version + 64;
    if (version >= 2) {
      final marks = version ~/ 7 + 2;
      squares -= (25 * marks - 10) * marks - 55;
      if (version >= 7) squares -= 36;
    }
    return squares ~/ 8;
  }

  /// The data in blocks, each with its correction, one byte of each in turn.
  static Uint8List _withCorrection(int version, Uint8List data) {
    final count = _blocks[version - 1];
    final extra = _correction[version - 1];
    final all = _allBytes(version);
    final short = count - all % count;
    final shortData = all ~/ count - extra;
    final divisor = _divisor(extra);
    final blocks = <Uint8List>[];
    final corrections = <Uint8List>[];
    var at = 0;
    for (var i = 0; i < count; i++) {
      final length = shortData + (i < short ? 0 : 1);
      final block = Uint8List.sublistView(data, at, at += length);
      blocks.add(block);
      corrections.add(_remainder(block, divisor));
    }
    return Uint8List.fromList([
      for (var i = 0; i <= shortData; i++)
        for (final b in blocks)
          if (i < b.length) b[i],
      for (var i = 0; i < extra; i++)
        for (final c in corrections) c[i],
    ]);
  }

  /// A product in the field that the correction counts in.
  static int _times(int a, int b) {
    var z = 0;
    for (var i = 7; i >= 0; i--) {
      z = (z << 1) ^ ((z >> 7) * 0x11D);
      z ^= (b >> i & 1) * a;
    }
    return z;
  }

  static Uint8List _divisor(int degree) {
    final result = Uint8List(degree)..[degree - 1] = 1;
    var root = 1;
    for (var i = 0; i < degree; i++) {
      for (var j = 0; j < degree; j++) {
        result[j] = _times(result[j], root);
        if (j + 1 < degree) result[j] ^= result[j + 1];
      }
      root = _times(root, 2);
    }
    return result;
  }

  static Uint8List _remainder(Uint8List data, Uint8List divisor) {
    final result = Uint8List(divisor.length);
    for (final b in data) {
      final factor = b ^ result[0];
      result
        ..setRange(0, result.length - 1, result, 1)
        ..[result.length - 1] = 0;
      for (var i = 0; i < result.length; i++) {
        result[i] ^= _times(divisor[i], factor);
      }
    }
    return result;
  }

  void _set(int x, int y, bool dark) {
    _dark[y * side + x] = dark;
    _fixed[y * side + x] = true;
  }

  void _drawFixed(int version) {
    for (var i = 0; i < side; i++) {
      _set(6, i, i.isEven);
      _set(i, 6, i.isEven);
    }
    for (final (cx, cy) in [(3, 3), (side - 4, 3), (3, side - 4)]) {
      for (var dy = -4; dy <= 4; dy++) {
        for (var dx = -4; dx <= 4; dx++) {
          final x = cx + dx, y = cy + dy;
          if (x < 0 || x >= side || y < 0 || y >= side) continue;
          final far = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
          _set(x, y, far != 2 && far != 4);
        }
      }
    }
    final marks = _markPlaces(version);
    for (final (i, cy) in marks.indexed) {
      for (final (j, cx) in marks.indexed) {
        // Where the corners' large squares are.
        if (i == 0 && j == 0 ||
            i == 0 && j == marks.length - 1 ||
            i == marks.length - 1 && j == 0) {
          continue;
        }
        for (var dy = -2; dy <= 2; dy++) {
          for (var dx = -2; dx <= 2; dx++) {
            final far = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
            _set(cx + dx, cy + dy, far != 1);
          }
        }
      }
    }
    _drawFormat(0);
    if (version < 7) return;
    var rest = version;
    for (var i = 0; i < 12; i++) {
      rest = (rest << 1) ^ ((rest >> 11) * 0x1F25);
    }
    final bits = version << 12 | rest;
    for (var i = 0; i < 18; i++) {
      final dark = bits >> i & 1 == 1;
      final a = side - 11 + i % 3, b = i ~/ 3;
      _set(a, b, dark);
      _set(b, a, dark);
    }
  }

  List<int> _markPlaces(int version) {
    if (version == 1) return const [];
    final count = version ~/ 7 + 2;
    final step = (version * 8 + count * 3 + 5) ~/ (count * 4 - 4) * 2;
    return [6, for (var i = count - 2; i >= 0; i--) side - 7 - i * step];
  }

  /// The correction and the [mask], written twice.
  void _drawFormat(int mask) {
    // Medium is 0.
    var rest = mask;
    for (var i = 0; i < 10; i++) {
      rest = (rest << 1) ^ ((rest >> 9) * 0x537);
    }
    final bits = (mask << 10 | rest) ^ 0x5412;
    bool bit(int i) => bits >> i & 1 == 1;
    for (var i = 0; i <= 5; i++) {
      _set(8, i, bit(i));
    }
    _set(8, 7, bit(6));
    _set(8, 8, bit(7));
    _set(7, 8, bit(8));
    for (var i = 9; i < 15; i++) {
      _set(14 - i, 8, bit(i));
    }
    for (var i = 0; i < 8; i++) {
      _set(side - 1 - i, 8, bit(i));
    }
    for (var i = 8; i < 15; i++) {
      _set(8, side - 15 + i, bit(i));
    }
    _set(8, side - 8, true);
  }

  /// Up and down in columns of two, from the end.
  void _drawData(Uint8List data) {
    var i = 0;
    for (var right = side - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (var v = 0; v < side; v++) {
        for (var j = 0; j < 2; j++) {
          final x = right - j;
          final up = (right + 1) & 2 == 0;
          final at = (up ? side - 1 - v : v) * side + x;
          if (_fixed[at] || i >= data.length * 8) continue;
          _dark[at] = data[i >> 3] >> (7 - (i & 7)) & 1 == 1;
          i++;
        }
      }
    }
  }

  void _mask(int mask) {
    for (var y = 0; y < side; y++) {
      for (var x = 0; x < side; x++) {
        if (_fixed[y * side + x]) continue;
        final turns = switch (mask) {
          0 => (x + y) % 2 == 0,
          1 => y.isEven,
          2 => x % 3 == 0,
          3 => (x + y) % 3 == 0,
          4 => (x ~/ 3 + y ~/ 2).isEven,
          5 => x * y % 2 + x * y % 3 == 0,
          6 => (x * y % 2 + x * y % 3).isEven,
          _ => ((x + y) % 2 + x * y % 3).isEven,
        };
        if (turns) _dark[y * side + x] ^= true;
      }
    }
  }

  /// The mask that leaves the fewest shapes a camera could take for others.
  void _chooseMask() {
    var best = 0, least = 1 << 30;
    for (var mask = 0; mask < 8; mask++) {
      _mask(mask);
      _drawFormat(mask);
      final cost = _cost();
      if (cost < least) (best, least) = (mask, cost);
      // Again, it takes itself away.
      _mask(mask);
    }
    _mask(best);
    _drawFormat(best);
  }

  int _cost() {
    var cost = 0, dark = 0;
    for (final across in [true, false]) {
      bool at(int line, int i) => across ? isDark(i, line) : isDark(line, i);
      for (var line = 0; line < side; line++) {
        var run = 0;
        // The last eleven, where a corner's square would show.
        var last = 0;
        for (var i = 0; i < side; i++) {
          run = i > 0 && at(line, i) == at(line, i - 1) ? run + 1 : 1;
          if (run == 5) cost += 3;
          if (run > 5) cost++;
          last = (last << 1 | (at(line, i) ? 1 : 0)) & 0x7FF;
          if (i >= 10 && (last == 0x5D0 || last == 0x05D)) cost += 40;
        }
      }
    }
    for (var y = 0; y < side; y++) {
      for (var x = 0; x < side; x++) {
        final d = isDark(x, y);
        if (d) dark++;
        if (x > 0 &&
            y > 0 &&
            d == isDark(x - 1, y) &&
            d == isDark(x, y - 1) &&
            d == isDark(x - 1, y - 1)) {
          cost += 3;
        }
      }
    }
    final share = dark * 20 - side * side * 10;
    return cost + share.abs() ~/ (side * side) * 10;
  }
}
