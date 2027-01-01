// What a quality says of itself: the most it uses in an hour.
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  String use(
    AudioQuality q, [
    TranscodingBitrate ceiling = TranscodingBitrate.auto,
  ]) => qualityUse(l10n, q, ceiling);

  test('it is the most of an hour, in round figures', () {
    expect(use(AudioQuality.kb128), '128 kbps, up to 60 MB an hour');
    expect(use(AudioQuality.kb320), '320 kbps, up to 145 MB an hour');
  });

  test('a ceiling makes it less', () {
    expect(
      use(AudioQuality.kb320, TranscodingBitrate.kb128),
      '320 kbps, up to 60 MB an hour',
    );
  });

  test('Max uses what the file does', () {
    expect(use(AudioQuality.max), l10n.settingsQualityAsIs);
  });
}
