import 'package:flumael/shared/services/app_licenses.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every licence asset is in the bundle', () async {
    for (final (_, assets) in AppLicenses.entries) {
      for (final asset in assets) {
        expect(
          (await rootBundle.loadString(asset)).trim(),
          isNotEmpty,
          reason: asset,
        );
      }
    }
  });

  // libmpv's own entries are mpv_audio_kit's, and its tests check them.
  test('the licences page lists libsmb2, OpenSSL and the font', () async {
    AppLicenses.register();
    final texts = <String, String>{};
    await for (final entry in LicenseRegistry.licenses) {
      for (final p in entry.packages) {
        texts[p] =
            (texts[p] ?? '') + entry.paragraphs.map((e) => e.text).join();
      }
    }
    expect(texts['libsmb2'], contains('GNU LESSER GENERAL PUBLIC LICENSE'));
    expect(texts['libsmb2'], contains('version 2.1'));
    expect(texts['OpenSSL'], contains('Apache License'));
    expect(texts['Google Sans Flex'], contains('SIL Open Font License'));
  });
}
