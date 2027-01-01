import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/views/home/no_server_view.dart';
import 'package:flumael/views/library/library_list.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_place.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/widgets/list_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A place in the Library, as a link carries it:
/// `/library?tab=albums&sort=dateAdded&order=desc&filter=favorites`.
@immutable
class LibraryLink {
  final String? tab;
  final String? sort;
  final String? order;
  final String? filter;

  const LibraryLink({this.tab, this.sort, this.order, this.filter});

  factory LibraryLink.fromQuery(Map<String, String> q) => LibraryLink(
    tab: q['tab'],
    sort: q['sort'],
    order: q['order'],
    filter: q['filter'],
  );

  /// The location of the Library with these settings.
  String get location {
    final q = {'tab': ?tab, 'sort': ?sort, 'order': ?order, 'filter': ?filter};
    return Uri(
      path: '/library',
      queryParameters: q.isEmpty ? null : q,
    ).toString();
  }

  bool get isEmpty =>
      tab == null && sort == null && order == null && filter == null;

  @override
  bool operator ==(Object other) =>
      other is LibraryLink &&
      other.tab == tab &&
      other.sort == sort &&
      other.order == order &&
      other.filter == filter;

  @override
  int get hashCode => Object.hash(tab, sort, order, filter);
}

/// The Library: Albums, Artists, Songs, Genres, Playlists.
///
/// `/library?tab=…&sort=…&order=…&filter=…` opens a section in an order with
/// a filter on; without a tab, the one used last. Favourites, downloads and
/// unplayed are filters of the sections that can honour them.
class LibraryScreen extends ConsumerStatefulWidget {
  final LibraryLink link;

  const LibraryScreen({super.key, this.link = const LibraryLink()});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  /// The section the link names, until it is the Library's
  /// ([libraryTabProvider]): providers may not change while the tree builds.
  int? _linked;

  @override
  void initState() {
    super.initState();
    _applyLink();
  }

  @override
  void didUpdateWidget(LibraryScreen old) {
    super.didUpdateWidget(old);
    // A `go('/library?…')` while the Library is already the branch keeps
    // this state; follow the new link instead of ignoring it.
    if (widget.link != old.link) _applyLink();
  }

  void _applyLink() {
    final link = widget.link;
    if (link.isEmpty) return;
    _linked = libraryTabIndex(link.tab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final int tab = _linked ?? ref.read(libraryTabProvider);
      _linked = null;
      final category = libraryTabs[tab].$2;
      final sort = ref.read(librarySortControllerProvider(category).notifier);
      final sortBy = category.sortOptions
          .where((s) => s.name == link.sort)
          .firstOrNull;
      if (sortBy != null) sort.setSortBy(sortBy);
      switch (link.order) {
        case 'desc':
          sort.setSortOrder(LibrarySortOrder.descending);
        case 'asc':
          sort.setSortOrder(LibrarySortOrder.ascending);
      }
      // A link says what the list shows: its filter, and only it.
      ref
          .read(libraryTabProvider.notifier)
          .show(tab, filters: {?LibraryFilter.fromId(link.filter)});
      // Back to the section's plain place, so the same link asks again.
      GoRouter.maybeOf(context)?.go('/library');
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isAuthenticatedProvider)) return const NoServerPage();
    final l10n = AppLocalizations.of(context);
    // Room mode: the host's library — its playlists only if it shares them.
    final playlists = ref.watch(
      activeRoomLibraryProvider.select((b) => b == null || b.playlists),
    );
    final sections = librarySections(l10n, playlists: playlists);
    // Watched while a link stands over it too, or a change would not be seen.
    final int last = ref.watch(libraryTabProvider);
    final current = _linked ?? last;
    final tab = current.clamp(0, sections.length - 1);
    final category = libraryTabs[tab].$2;
    return SectionedPage(
      sections: [
        for (final (i, (label, _)) in sections.indexed)
          (
            label,
            (_) => LibraryList(
              key: ValueKey(libraryTabs[i].$2),
              category: libraryTabs[i].$2,
            ),
          ),
      ],
      selected: tab,
      onSelected: ref.read(libraryTabProvider.notifier).select,
      tools: (_, room) =>
          room < ListControls.wideFrom || category == LibrarySortCategory.genres
          ? null
          : ListOrder(category: category, room: room),
    );
  }
}
