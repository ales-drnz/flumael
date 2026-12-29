import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/widgets/track_info/track_info_data.dart';
import 'package:flutter_test/flutter_test.dart';

// One formatter for every size on screen: the same tiers everywhere, and the
// decimal mark of the language.
void main() {
  const mb = 1024 * 1024;

  test('tiers: KB, MB with one decimal, GB with two from 1000 MB', () {
    expect(formatBytes(0, locale: 'en'), '0 MB');
    expect(formatBytes(300 * 1024, locale: 'en'), '300 KB');
    expect(formatBytes(12.4 * mb, locale: 'en'), '12.4 MB');
    expect(formatBytes(999 * mb, locale: 'en'), '999.0 MB');
    expect(formatBytes(1229 * mb, locale: 'en'), '1.20 GB');
  });

  test('the decimal separator is the locale\'s', () {
    expect(formatBytes(12.4 * mb, locale: 'it'), '12,4 MB');
    expect(formatBytes(1229 * mb, locale: 'it'), '1,20 GB');
    expect(formatMegabytes(1229, locale: 'it'), '1,20 GB');
  });

  test('round values can drop their zeros', () {
    expect(formatMegabytes(512, locale: 'it', trimZeros: true), '512 MB');
    expect(formatMegabytes(1024, locale: 'it', trimZeros: true), '1 GB');
    expect(formatMegabytes(1536, locale: 'it', trimZeros: true), '1,5 GB');
  });

  test('the track sheet uses it too, and stays quiet when unknown', () {
    expect(TrackInfoData.formatSize(12.4 * mb ~/ 1, locale: 'it'), '12,4 MB');
    expect(TrackInfoData.formatSize(3000 * mb, locale: 'en'), '2.93 GB');
    expect(TrackInfoData.formatSize(null), isNull);
    expect(TrackInfoData.formatSize(0), isNull);
  });
}
