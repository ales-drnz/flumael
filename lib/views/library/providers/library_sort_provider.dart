import 'package:flumael/infrastructure/domain/service_capabilities.dart';
import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'library_sort_provider.g.dart';

/// The orders a library list offers. Its `name` is what is persisted
/// (`library_sort_by_<category>`) and what a Library link carries
/// (`sort=<name>`); [field] is what the backend is asked for.
enum LibrarySortBy {
  name(SortField.name, AppIcons.sort_by_alpha),
  year(SortField.year, AppIcons.calendar_today),
  dateAdded(SortField.dateAdded, AppIcons.history),
  mostPlayed(SortField.playCount, AppIcons.bar_chart),
  recentlyPlayed(SortField.lastPlayed, AppIcons.schedule),
  random(SortField.random, AppIcons.shuffle);

  final SortField field;
  final IconData icon;
  const LibrarySortBy(this.field, this.icon);

  /// The way it starts from: names from A, all the rest from the most or the
  /// latest.
  LibrarySortOrder get start => switch (this) {
    name || random => LibrarySortOrder.ascending,
    _ => LibrarySortOrder.descending,
  };
}

enum LibrarySortOrder {
  ascending(false),
  descending(true);

  final bool value; // true for descending
  const LibrarySortOrder(this.value);
}

enum LibraryViewMode {
  grid(AppIcons.grid_view),
  list(AppIcons.view_list);

  final IconData icon;
  const LibraryViewMode(this.icon);
}

enum LibrarySortCategory {
  songs,
  albums,
  artists,
  artistDetail,
  playlists,
  genres,
  genreDetail,
  other;

  /// The orders that mean something for this list. `other` is the Downloads
  /// page, sorted on the device, which knows names and years only.
  List<LibrarySortBy> get sortOptions => switch (this) {
    artists => const [
      LibrarySortBy.name,
      LibrarySortBy.dateAdded,
      LibrarySortBy.mostPlayed,
      LibrarySortBy.recentlyPlayed,
      LibrarySortBy.random,
    ],
    playlists => const [
      LibrarySortBy.name,
      LibrarySortBy.dateAdded,
      LibrarySortBy.recentlyPlayed,
      LibrarySortBy.random,
    ],
    other => const [LibrarySortBy.name, LibrarySortBy.year],
    _ => LibrarySortBy.values,
  };

  /// Shown as covers or as rows; the rest are always rows.
  bool get hasViews => this != songs && this != genres;

  /// The backend list this tab is ordered by, or null for the ones the
  /// device sorts (Downloads) or that take no order (genres).
  SortScope? get sortScope => switch (this) {
    songs => SortScope.songs,
    albums => SortScope.albums,
    artists => SortScope.artists,
    artistDetail => SortScope.artistAlbums,
    playlists => SortScope.playlists,
    genreDetail => SortScope.genreAlbums,
    genres || other => null,
  };

  /// [sortOptions] that the library [caps] describes can honour.
  List<LibrarySortBy> sortOptionsFor(ServiceCapabilities caps) {
    final scope = sortScope;
    if (scope == null) return sortOptions;
    return [
      for (final option in sortOptions)
        if (caps.sortsBy(scope, option.field)) option,
    ];
  }
}

class LibrarySortSettings {
  final LibrarySortBy sortBy;
  final LibrarySortOrder sortOrder;
  final LibraryViewMode viewMode;

  LibrarySortSettings({
    required this.sortBy,
    required this.sortOrder,
    required this.viewMode,
  });

  /// The order this list is shown in with [caps]: the chosen one, or the
  /// name when the library cannot honour it (the choice is kept, and comes
  /// back with a library that can).
  LibrarySortBy effectiveFor(
    LibrarySortCategory category,
    ServiceCapabilities caps,
  ) => category.sortOptionsFor(caps).contains(sortBy)
      ? sortBy
      : LibrarySortBy.name;

  /// The field to ask the backend for — see [effectiveFor].
  SortField fieldFor(LibrarySortCategory category, ServiceCapabilities caps) =>
      effectiveFor(category, caps).field;

  LibrarySortSettings copyWith({
    LibrarySortBy? sortBy,
    LibrarySortOrder? sortOrder,
    LibraryViewMode? viewMode,
  }) {
    return LibrarySortSettings(
      sortBy: sortBy ?? this.sortBy,
      sortOrder: sortOrder ?? this.sortOrder,
      viewMode: viewMode ?? this.viewMode,
    );
  }
}

@Riverpod(keepAlive: true)
class LibrarySortController extends _$LibrarySortController {
  String get _sortByKey => 'library_sort_by_${category.name}';
  String get _sortOrderKey => 'library_sort_order_${category.name}';
  String get _viewModeKey => 'library_view_mode_${category.name}';

  @override
  LibrarySortSettings build(LibrarySortCategory category) {
    final prefs = ref.read(sharedPreferencesProvider);

    // A stored order this list no longer offers (a year on artists)
    // reads back as the name.
    final sortBy = category.sortOptions.firstWhere(
      (e) => e.name == prefs.getString(_sortByKey),
      orElse: () => LibrarySortBy.name,
    );

    final sortOrder = LibrarySortOrder.values.firstWhere(
      (e) => e.name == prefs.getString(_sortOrderKey),
      orElse: () => LibrarySortOrder.ascending,
    );

    final viewMode = LibraryViewMode.values.firstWhere(
      (e) => e.name == prefs.getString(_viewModeKey),
      orElse: () => LibraryViewMode.grid,
    );

    return LibrarySortSettings(
      sortBy: sortBy,
      sortOrder: sortOrder,
      viewMode: viewMode,
    );
  }

  Future<void> setSortBy(LibrarySortBy sortBy) async {
    // Chosen again, it keeps the way it goes.
    final order = sortBy == state.sortBy ? state.sortOrder : sortBy.start;
    state = state.copyWith(sortBy: sortBy, sortOrder: order);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_sortByKey, sortBy.name);
    await prefs.setString(_sortOrderKey, order.name);
  }

  Future<void> setSortOrder(LibrarySortOrder sortOrder) async {
    state = state.copyWith(sortOrder: sortOrder);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_sortOrderKey, sortOrder.name);
  }

  Future<void> setViewMode(LibraryViewMode viewMode) async {
    state = state.copyWith(viewMode: viewMode);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_viewModeKey, viewMode.name);
  }
}
