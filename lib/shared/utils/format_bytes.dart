import 'package:intl/intl.dart';

/// The one formatter for an amount of storage, in the user's locale —
/// "1.20 GB" in English, "1,20 GB" in Italian. Pure Dart (`intl` only), so
/// `TrackInfoData` can use it: callers with a `BuildContext` pass
/// `Localizations.localeOf(context).toString()` as [locale].
///
/// Tiers, for the storage views' mix of track (~5–10 MB), album
/// (~50–500 MB) and cache (multi-GB) sizes:
///
/// - `>= 1000 MB` → GB, two decimals ("1.20 GB", not "1024.0 MB" right at
///   the rollover)
/// - `>= 1 MB`    → MB, one decimal
/// - `> 0`        → KB, no decimals
/// - `0`          → "0 MB"
String formatBytes(num bytes, {String? locale}) =>
    formatMegabytes(bytes / (1024 * 1024), locale: locale);

/// [formatBytes] for a size already in megabytes (1 MB = 1024² bytes).
///
/// [trimZeros] drops trailing zero decimals, for round values such as a limit's
/// steps ("1 GB", "512 MB").
String formatMegabytes(double mb, {String? locale, bool trimZeros = false}) {
  String number(double v, int decimals) {
    final pattern = decimals == 0
        ? '#,##0'
        : '#,##0.${(trimZeros ? '#' : '0') * decimals}';
    return NumberFormat(pattern, locale).format(v);
  }

  if (mb >= 1000) return '${number(mb / 1024, 2)} GB';
  if (mb >= 1) return '${number(mb, 1)} MB';
  if (mb > 0) return '${number(mb * 1024, 0)} KB';
  return '0 MB';
}
