import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The last searches, newest first, kept on this device only
/// (SharedPreferences, `search_recent`) — the first row of the
/// suggestions that drop from the search field. A search is
/// remembered when it closes with a query of two characters or more, or
/// when Enter is pressed; the same words in another case replace the older
/// entry. At most [max].
class RecentSearches extends Notifier<List<String>> {
  static const String prefsKey = 'search_recent';
  static const int max = 8;

  @override
  List<String> build() =>
      ref.read(sharedPreferencesProvider).getStringList(prefsKey) ?? const [];

  /// Remembers [query] at the front.
  void add(String query) {
    final q = query.trim();
    if (q.length < 2) return;
    final lower = q.toLowerCase();
    _set([q, ...state.where((s) => s.toLowerCase() != lower)].take(max));
  }

  /// Forgets one search.
  void remove(String query) => _set(state.where((s) => s != query));

  /// Forgets them all.
  void clear() => _set(const []);

  void _set(Iterable<String> next) {
    state = List.unmodifiable(next);
    ref.read(sharedPreferencesProvider).setStringList(prefsKey, state);
  }
}

final recentSearchesProvider = NotifierProvider<RecentSearches, List<String>>(
  RecentSearches.new,
);
