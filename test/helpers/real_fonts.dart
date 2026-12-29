import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the app's own font into the test engine. The default test font
/// draws every glyph as a square, so a layout that depends on how wide a
/// word is cannot be checked without it. Paths are relative to the package
/// root, where `flutter test` runs.
Future<void> loadRealFonts() async {
  const cuts = {
    'GoogleSansFlex': ['Regular', 'Medium', 'SemiBold', 'Bold'],
    'GoogleSansFlexDisplay': ['SemiBold', 'Bold'],
  };
  for (final MapEntry(key: family, value: weights) in cuts.entries) {
    final loader = FontLoader(family);
    for (final w in weights) {
      final file = File('assets/fonts/$family-$w.ttf');
      loader.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
    await loader.load();
  }
}
