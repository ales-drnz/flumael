// The QR code of a room's invite. That a camera reads what is written here was
// checked once with the system's own reader, for every version; these hold the
// squares as they were then.

import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/utils/qr_code.dart';
import 'package:flutter_test/flutter_test.dart';

/// The squares in one figure.
int _print(QrCode code) {
  var hash = 17;
  for (var y = 0; y < code.side; y++) {
    for (var x = 0; x < code.side; x++) {
      hash = (hash * 31 + (code.isDark(x, y) ? 1 : 2)) & 0x3FFFFFFF;
    }
  }
  return hash;
}

void main() {
  test('the size follows the text, and one too long has none', () {
    expect(QrCode.of('ciao')!.side, 21);
    expect(QrCode.of('x' * 200)!.side, 57);
    expect(QrCode.of('x' * 666)!.side, 97);
    expect(QrCode.of('x' * 667), isNull);
  });

  test('the longest friend link has a code, with every address it is read '
      'for', () {
    final link = friendLinkOf(
      [for (var i = 0; i < 40; i++) '192.168.100.${100 + i}'],
      65535,
      'f' * 16,
    );
    expect(parseFriendAddress(link), hasLength(16));
    expect(friendLinkId(link), 'f' * 16);
    expect(QrCode.of(link), isNotNull);
  });

  test('its three corners are there, and nothing is beside them', () {
    final code = QrCode.of('flumael://join?h=192.168.1.20&p=47321')!;
    final n = code.side;
    for (final (x, y) in [(0, 0), (n - 7, 0), (0, n - 7)]) {
      expect(code.isDark(x, y), isTrue);
      expect(code.isDark(x + 3, y + 3), isTrue);
      expect(code.isDark(x + 1, y + 1), isFalse);
    }
    expect(code.isDark(7, 7), isFalse);
  });

  test('the squares are those a camera read', () {
    expect(
      [
        for (final n in [1, 9, 25, 60]) _print(QrCode.of('Flumael è ' * n)!),
      ],
      const [346331657, 393327685, 306896140, 430207384],
    );
  });
}
