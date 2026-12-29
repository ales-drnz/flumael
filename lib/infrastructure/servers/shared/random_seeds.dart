import 'dart:math';

/// Seeds for [SortField.random], one per list.
///
/// A shuffled list is read a page at a time, so every page must come from
/// the same order: a fresh draw per page repeats some items and never
/// shows others. A list is named by a key built from what narrows it
/// (kind, filters, search) — two lists open at once (a Home row and the
/// Songs tab) have their own seeds, or either one's first page would
/// reshuffle the other's later ones. A new seed is drawn when a list starts
/// again (`startIndex` 0), so a reload is a new shuffle.
///
/// `SortField` lives in `lib/infrastructure/domain/sort_field.dart`.
class RandomSeeds {
  RandomSeeds({Random? random, this.capacity = 32})
    : _random = random ?? Random();

  final Random _random;

  /// Lists remembered at most; the least recently read is forgotten.
  final int capacity;

  final Map<String, int> _seeds = {};

  /// The seed for [list] at [startIndex]: a new one at 0 (or for a list
  /// not seen yet), else the one its first page used.
  int seedFor(String list, int startIndex) {
    var seed = _seeds.remove(list);
    if (startIndex == 0 || seed == null) {
      seed = 1 + _random.nextInt(0x7ffffffe);
    }
    _seeds[list] = seed;
    while (_seeds.length > capacity) {
      _seeds.remove(_seeds.keys.first);
    }
    return seed;
  }

  void clear() => _seeds.clear();
}
