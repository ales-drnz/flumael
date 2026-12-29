import 'package:flumael/infrastructure/models/listening_stats.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:intl/intl.dart';

/// "12 hours and 40 minutes": to the minute, and never "0 minutes" for
/// something that was listened to.
String listeningTime(AppLocalizations l10n, Duration d) {
  if (d <= Duration.zero) return l10n.profileNoListens;
  final total = _minutes(d).clamp(1, 1 << 40);
  final hours = total ~/ 60;
  final minutes = total % 60;
  if (hours == 0) return l10n.profileMinutes(minutes);
  if (minutes == 0) return l10n.profileHours(hours);
  return l10n.profileHoursAndMinutes(
    l10n.profileHours(hours),
    l10n.profileMinutes(minutes),
  );
}

int _minutes(Duration d) => (d.inSeconds / 60).round();

/// The period's time against the same stretch just before, or, when the log
/// has nothing to say of that one, the period itself.
String listeningCompared(AppLocalizations l10n, ListeningStats s) {
  final days = s.period.days;
  if (days == null) return l10n.profileInYear;
  final before = s.before;
  if (before == null || before == Duration.zero || s.plays == 0) {
    return l10n.profileInDays(days);
  }
  final now = _minutes(s.time);
  final then = _minutes(before);
  if (now == then) return l10n.profileSameAsBefore(days);
  final by = listeningTime(l10n, Duration(minutes: (now - then).abs()));
  return now > then
      ? l10n.profileMoreThanBefore(by, days)
      : l10n.profileLessThanBefore(by, days);
}

/// A bar's day or month, by as much as tells it from the others: "Saturday",
/// "Saturday, December 13", "November".
String listeningWhen(ListeningPeriod period, DateTime start, String locale) =>
    switch (period) {
      ListeningPeriod.week => DateFormat.EEEE(locale),
      ListeningPeriod.month => DateFormat.MMMMEEEEd(locale),
      ListeningPeriod.year => DateFormat.MMMM(locale),
    }.format(start);
