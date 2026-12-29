import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Library's sections in their order, by the id a link and the
/// preferences name them with.
const libraryTabs = <(String id, LibrarySortCategory category)>[
  ('albums', LibrarySortCategory.albums),
  ('artists', LibrarySortCategory.artists),
  ('songs', LibrarySortCategory.songs),
  ('genres', LibrarySortCategory.genres),
  ('playlists', LibrarySortCategory.playlists),
];

/// The same as they are called, with their glyphs. The [playlists], which are
/// the last, may not be a room's to show.
List<(String label, IconData icon)> librarySections(
  AppLocalizations l10n, {
  required bool playlists,
}) => [
  (l10n.commonAlbums, AppIcons.album),
  (l10n.commonArtists, AppIcons.person),
  (l10n.commonSongs, AppIcons.music_note),
  (l10n.commonGenres, AppIcons.sell),
  if (playlists) (l10n.commonPlaylists, AppIcons.queue_music),
];

int? libraryTabIndex(String? id) {
  final i = libraryTabs.indexWhere((t) => t.$1 == id);
  return i < 0 ? null : i;
}

/// The Library's section on screen, the last one used on a new launch: read
/// by the Library, and by the sidebar for what it marks.
final libraryTabProvider = NotifierProvider<LibraryTab, int>(LibraryTab.new);

class LibraryTab extends Notifier<int> {
  /// Where the last used section is kept.
  static const prefsKey = 'library_last_tab';

  @override
  int build() =>
      libraryTabIndex(
        ref.read(sharedPreferencesProvider).getString(prefsKey),
      ) ??
      0;

  void select(int i) {
    state = i;
    ref.read(sharedPreferencesProvider).setString(prefsKey, libraryTabs[i].$1);
  }

  /// Section [i] with only [filters] on it.
  void show(int i, {Set<LibraryFilter> filters = const {}}) {
    ref.read(libraryFiltersProvider(libraryTabs[i].$2).notifier).set(filters);
    select(i);
  }
}
