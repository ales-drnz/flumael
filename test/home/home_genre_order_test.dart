// Home's genres come in the order of the user's listening (the For
// You taste profile): the genres played first, strongest first,
// the rest in the server's order. No history, no change.
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flumael/shared/utils/library_lists.dart';
import 'package:flutter_test/flutter_test.dart';

/// A log with this many listens to each genre now, and [before] a while ago.
/// A negative count is skips.
TasteProfile _profile(Map<String, int> now, [Map<String, int>? before]) {
  final clock = DateTime(2026, 8, 24);
  return TasteProfile.fromEvents([
    for (final (days, log) in [(0, now), (200, before ?? const {})])
      for (final MapEntry(key: genre, value: n) in log.entries)
        for (var i = 0; i < n.abs(); i++)
          PlayEvent(
            trackId: '$genre$i',
            genres: [genre],
            startedAt: clock.subtract(Duration(days: days)),
            completed: n > 0,
            skipped: n < 0,
          ),
  ], now: clock);
}

final _genres = [
  for (final (i, name) in ['Blues', 'Jazz', 'Rock', 'Pop', 'Folk'].indexed)
    MediaEntity(id: 'g$i', name: name, type: MediaItemType.genre),
];

List<String> _names(List<MediaEntity> list) => [for (final g in list) g.name];

void main() {
  test('no profile or no history keeps the server order', () {
    expect(_names(orderGenresByTaste(_genres, null)), _names(_genres));
    expect(
      _names(orderGenresByTaste(_genres, TasteProfile.empty)),
      _names(_genres),
    );
  });

  test('listened genres come first, strongest first, the rest as listed', () {
    final profile = _profile({'rock': 3, 'folk': 1, 'unlisted': 9});
    expect(_names(orderGenresByTaste(_genres, profile)), [
      'Rock',
      'Folk',
      'Blues',
      'Jazz',
      'Pop',
    ]);
  });

  test('matched by name, whatever the case', () {
    final profile = _profile({'pop': 1});
    expect(orderGenresByTaste(_genres, profile).first.name, 'Pop');
  });

  test('a skipped genre is not promoted', () {
    final profile = _profile({'jazz': -2, 'pop': 1});
    expect(_names(orderGenresByTaste(_genres, profile)), [
      'Pop',
      'Blues',
      'Jazz',
      'Rock',
      'Folk',
    ]);
  });

  test('ties fall to the long horizon, then to the server order', () {
    final profile = _profile({'jazz': 1, 'folk': 1, 'blues': 1}, {'folk': 5});
    expect(_names(orderGenresByTaste(_genres, profile)), [
      'Folk',
      'Blues',
      'Jazz',
      'Rock',
      'Pop',
    ]);
  });
}
