import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/button_groups.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/flumael/touch_room.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_spring.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/library/providers/library_filters.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The two ways to play a whole list.
enum LibraryStart { play, shuffle }

/// What stands over a list: Play, Shuffle and how many there are at the start,
/// its filters, its order and its view at the end. The names of the filters,
/// then of Shuffle, give way to their glyphs where the line is short, and
/// Play keeps its own.
///
/// On a phone the order and the filters are two circles at the end of the one
/// line, and the filters have a line under it only while one is on. There the
/// count is its [figure] where the word has no room, and only then is Play its
/// glyph too: large text.
class ListControls extends StatelessWidget {
  /// Null leaves the button out; [enabled] greys both.
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;
  final bool enabled;

  /// The one whose songs are on their way.
  final LibraryStart? starting;
  final String? count;

  /// The number in [count], for a line without room for its word.
  final String? figure;

  /// Whose order can be chosen here; null: none.
  final LibrarySortCategory? sort;

  /// Whether the view can be chosen too, where the list has two.
  final bool views;

  /// Whether a wide page has [sort] over the list already ([ListOrder]).
  final bool sortAbove;

  /// What narrows the list.
  final List<LibraryFilterChip> filters;

  /// Makes a new playlist.
  final VoidCallback? onCreate;

  /// In place of the first line, while songs are picked.
  final Widget? selection;

  const ListControls({
    super.key,
    this.onPlay,
    this.onShuffle,
    this.enabled = true,
    this.starting,
    this.count,
    this.figure,
    this.sort,
    this.views = true,
    this.sortAbove = false,
    this.filters = const [],
    this.onCreate,
    this.selection,
  });

  /// The room a page needs to have all of it on one line.
  static const double wideFrom = 580;

  /// Nothing but its filters: a list they leave empty.
  bool get _bare =>
      onPlay == null &&
      onShuffle == null &&
      onCreate == null &&
      sort == null &&
      count == null;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: _bare && filters.isEmpty ? null : _controls(context),
  );

  Widget _controls(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: FlumaelTokens.inlineGap,
      bottom: FlumaelTokens.itemGap,
    ),
    child: TouchRoom(
      child: LayoutBuilder(
        builder: (context, c) {
          final room = c.maxWidth - 2 * PageInset.of(context);
          return Consumer(
            builder: (context, ref, _) {
              final wide = room >= wideFrom;
              final look = !wide
                  ? null
                  : _WideLook.values
                        .where((l) => _wideWidth(context, ref, l) <= room)
                        .firstOrNull;
              if (look != null) return _wide(context, look);
              final order = wide && sortAbove ? null : sort;
              if (_bare) return _filtersLine(context);
              final line = _narrow(
                context,
                sort: order,
                look:
                    _NarrowLook.values
                        .where((l) => _narrowWidth(context, order, l) <= room)
                        .firstOrNull ??
                    _NarrowLook.glyphs,
              );
              if (filters.isEmpty) return line;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TouchRoom(above: 0, child: line),
                  HeightFollow(
                    child: _filtered(ref)
                        ? Padding(
                            padding: const EdgeInsets.only(
                              top: FlumaelTokens.controlGap,
                            ),
                            child: TouchRoom(
                              under: 0,
                              child: _filtersLine(context),
                            ),
                          )
                        : null,
                  ),
                ],
              );
            },
          );
        },
      ),
    ),
  );

  static const double _gap = FlumaelTokens.inlineGap;

  static double _button(BuildContext context, String s, {bool icon = false}) =>
      _wordsWidth(context, s, FlumaelTokens.labelM()) +
      2 * ControlSize.m.padding +
      (icon ? ControlSize.m.iconSize + ControlSize.m.gap : 0);

  static String? _orderOf(
    AppLocalizations l10n,
    WidgetRef ref,
    LibrarySortCategory? sort,
  ) {
    if (sort == null) return null;
    final caps = ref.watch(musicServiceProvider.select((s) => s.capabilities));
    return librarySortLabel(
      l10n,
      ref.watch(
        librarySortControllerProvider(
          sort,
        ).select((s) => s.effectiveFor(sort, caps)),
      ),
    );
  }

  /// Whether the filters are behind a glyph and one of them is on.
  bool _filtered(WidgetRef ref) =>
      filters.isNotEmpty &&
      ref.watch(
        libraryFiltersProvider(
          filters.first.category,
        ).select((s) => s.isNotEmpty),
      );

  /// How long a phone's line is as [look] has it.
  double _narrowWidth(
    BuildContext context,
    LibrarySortCategory? sort,
    _NarrowLook look,
  ) {
    const circle = FlumaelTokens.controlM + _gap;
    return (onPlay == null
            ? 0
            : look == _NarrowLook.glyphs
            ? circle
            : _button(context, AppLocalizations.of(context).play, icon: true) +
                  _gap) +
        (onShuffle == null ? 0 : circle) +
        _wordsWidth(context, _countIn(look) ?? '', FlumaelTokens.meta()) +
        2 * (FlumaelTokens.controlGap - _gap) +
        (onCreate == null ? 0 : circle) +
        (sort == null ? 0 : circle) +
        (filters.isEmpty ? 0 : circle);
  }

  String? _countIn(_NarrowLook look) =>
      look == _NarrowLook.words ? count : figure ?? count;

  /// How long a wide page's line is as [look] has it.
  double _wideWidth(BuildContext context, WidgetRef ref, _WideLook look) {
    final l10n = AppLocalizations.of(context);
    final order = sortAbove ? null : _orderOf(l10n, ref, sort);
    final parts = [
      if (onPlay != null) _button(context, l10n.play, icon: true),
      if (onShuffle != null)
        look == _WideLook.glyphs
            ? FlumaelTokens.controlM
            : _button(context, l10n.commonShuffle, icon: true),
      if (onCreate != null)
        _button(context, l10n.libraryCreatePlaylist, icon: true),
      _wordsWidth(context, count ?? '', FlumaelTokens.meta()) +
          2 * FlumaelTokens.controlGap,
      for (final f in filters)
        f._width(
          context,
          named:
              look == _WideLook.names ||
              ref.watch(
                libraryFiltersProvider(
                  f.category,
                ).select((s) => s.contains(f.filter)),
              ),
        ),
      if (order != null) _button(context, order, icon: true),
      if (order != null && views && sort!.hasViews) _Views.width,
    ];
    return parts.fold(-_gap, (sum, w) => sum + w + _gap);
  }

  Widget _count(BuildContext context, [String? shown]) => Text(
    shown ?? count ?? '',
    semanticsLabel: count,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: FlumaelTokens.meta(
      color: FlumaelTokens.of(context).onSurfaceVariant,
    ),
  );

  Widget _line(BuildContext context, List<Widget> children) => Padding(
    padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: FlumaelTokens.controlM),
      child: Row(children: children),
    ),
  );

  /// [line], or what is done with the picked songs in its place.
  Widget _orSelection(BuildContext context, Widget line) => AnimatedSwitcher(
    duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
    child: selection == null
        ? KeyedSubtree(key: const ValueKey('list'), child: line)
        : KeyedSubtree(
            key: const ValueKey('picked'),
            child: _line(context, [Expanded(child: selection!)]),
          ),
  );

  Widget _wide(BuildContext context, _WideLook look) {
    final l10n = AppLocalizations.of(context);
    final order = sortAbove ? null : sort;
    final start = [
      if (onPlay != null)
        FlumaelButton(
          icon: AppIcons.play_arrow,
          label: l10n.play,
          loading: starting == LibraryStart.play,
          onTap: enabled ? onPlay : null,
        ),
      if (onShuffle != null)
        look == _WideLook.glyphs
            ? FlumaelIconButton(
                icon: AppIcons.shuffle,
                style: FlumaelButtonStyle.soft,
                tooltip: l10n.commonShuffle,
                loading: starting == LibraryStart.shuffle,
                onTap: enabled ? onShuffle : null,
              )
            : FlumaelButton(
                icon: AppIcons.shuffle,
                label: l10n.commonShuffle,
                style: FlumaelButtonStyle.soft,
                loading: starting == LibraryStart.shuffle,
                onTap: enabled ? onShuffle : null,
              ),
      if (onCreate != null)
        FlumaelButton(
          icon: AppIcons.add,
          label: l10n.libraryCreatePlaylist,
          onTap: onCreate,
        ),
    ];
    // Nothing to do here but to look: the list starts at once.
    if (start.isEmpty && filters.isEmpty && sortAbove) {
      return const SizedBox.shrink();
    }
    return _orSelection(
      context,
      _line(context, [
        Expanded(
          child: Row(
            children: [
              for (final button in start) ...[
                button,
                const SizedBox(width: _gap),
              ],
              if (start.isNotEmpty)
                const SizedBox(width: FlumaelTokens.controlGap - _gap),
              Flexible(child: _count(context)),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _gap,
          children: [
            for (final f in filters)
              LibraryFilterChip(
                category: f.category,
                filter: f.filter,
                look: look == _WideLook.names
                    ? FilterLook.named
                    : FilterLook.glyph,
              ),
            if (order != null) SortButton(category: order, views: false),
            if (order != null && views && order.hasViews)
              _Views(category: order),
          ],
        ),
      ]),
    );
  }

  Widget _narrow(
    BuildContext context, {
    required LibrarySortCategory? sort,
    required _NarrowLook look,
  }) {
    final l10n = AppLocalizations.of(context);
    final start = [
      if (onPlay != null)
        look == _NarrowLook.glyphs
            ? FlumaelIconButton(
                icon: AppIcons.play_arrow,
                style: FlumaelButtonStyle.primary,
                tooltip: l10n.play,
                loading: starting == LibraryStart.play,
                onTap: enabled ? onPlay : null,
              )
            : FlumaelButton(
                icon: AppIcons.play_arrow,
                label: l10n.play,
                loading: starting == LibraryStart.play,
                onTap: enabled ? onPlay : null,
              ),
      if (onShuffle != null)
        FlumaelIconButton(
          icon: AppIcons.shuffle,
          style: FlumaelButtonStyle.soft,
          tooltip: l10n.commonShuffle,
          loading: starting == LibraryStart.shuffle,
          onTap: enabled ? onShuffle : null,
        ),
    ];
    final end = [
      if (onCreate != null)
        FlumaelIconButton(
          icon: AppIcons.add,
          style: FlumaelButtonStyle.soft,
          tooltip: l10n.libraryCreatePlaylist,
          onTap: onCreate,
        ),
      if (sort != null)
        SortButton(category: sort, views: views, look: SortButtonLook.glyph),
      if (filters.isNotEmpty) _FiltersButton(filters),
    ];
    const gap = SizedBox(width: FlumaelTokens.controlGap);
    final words = _count(context, _countIn(look));
    return _orSelection(
      context,
      _line(context, [
        for (final button in start) ...[button, const SizedBox(width: _gap)],
        // With nothing before it, the count begins the line.
        Expanded(
          child: Align(
            alignment: start.isEmpty
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            child: words,
          ),
        ),
        if (end.isNotEmpty) ...[
          gap,
          ...end.expand((b) => [b, const SizedBox(width: _gap)]).toList()
            ..removeLast(),
        ],
      ]),
    );
  }

  /// The filters under a phone's line, while one is on: a tap takes it off,
  /// or puts another beside it.
  Widget _filtersLine(BuildContext context) => SingleChildScrollView(
    // One line, whatever the text size: it scrolls to the page's edge.
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.symmetric(horizontal: PageInset.of(context)),
    child: Row(spacing: _gap, children: filters),
  );
}

/// What gives way on a phone's line, in this order.
enum _NarrowLook { words, figure, glyphs }

/// What gives way on a wide page's line, in this order.
enum _WideLook { names, filterGlyphs, glyphs }

double _wordsWidth(BuildContext context, String s, TextStyle style) {
  final p = TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = p.width.ceilToDouble();
  p.dispose();
  return width;
}

/// The order of a list and its view, at the end of the line of the Library's
/// sections. The order is a glyph where the sections need the [room].
class ListOrder extends ConsumerWidget {
  final LibrarySortCategory category;
  final double room;

  const ListOrder({super.key, required this.category, required this.room});

  /// What the names of the sections take, in the longer language.
  static const double _sections = 440;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ListControls._orderOf(
      AppLocalizations.of(context),
      ref,
      category,
    )!;
    final views = category.hasViews;
    final left =
        room -
        ListControls._button(context, order, icon: true) -
        (views ? ListControls._gap + _Views.width : 0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ListControls._gap,
      children: [
        SortButton(
          category: category,
          views: false,
          look: left >= MediaQuery.textScalerOf(context).scale(_sections)
              ? SortButtonLook.full
              : SortButtonLook.glyph,
        ),
        if (views) _Views(category: category),
      ],
    );
  }
}

/// Covers or rows, where there is room to say both.
class _Views extends ConsumerWidget {
  final LibrarySortCategory category;

  const _Views({required this.category});

  static const double width =
      2 * FlumaelTokens.controlL + FlumaelTokens.segmentGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = librarySortControllerProvider(category);
    return SizedBox(
      width: width,
      child: ConnectedButtonGroup<LibraryViewMode>(
        expand: true,
        items: [
          for (final mode in LibraryViewMode.values)
            GroupItem(mode, _viewLabel(l10n, mode), icon: mode.icon),
        ],
        selected: ref.watch(provider.select((s) => s.viewMode)),
        onSelected: ref.read(provider.notifier).setViewMode,
      ),
    );
  }
}

String _viewLabel(AppLocalizations l10n, LibraryViewMode mode) =>
    switch (mode) {
      LibraryViewMode.grid => l10n.commonViewGrid,
      LibraryViewMode.list => l10n.commonViewList,
    };

/// The name of an order.
String librarySortLabel(AppLocalizations l10n, LibrarySortBy sortBy) =>
    switch (sortBy) {
      LibrarySortBy.name => l10n.menuSortName,
      LibrarySortBy.year => l10n.commonYear,
      LibrarySortBy.dateAdded => l10n.menuSortDateAdded,
      LibrarySortBy.mostPlayed => l10n.menuSortMostPlayed,
      LibrarySortBy.recentlyPlayed => l10n.menuSortRecentlyPlayed,
      LibrarySortBy.random => l10n.menuSortRandom,
    };

/// How a [SortButton] is drawn: its glyph beside the order's name, or alone.
enum SortButtonLook { full, glyph }

/// A list's order, and its view where it has two. Offers the orders the
/// library in use can honour ([LibrarySortCategory.sortOptionsFor]); a
/// chosen one it cannot shows, and sorts, as the name.
class SortButton extends ConsumerWidget {
  final LibrarySortCategory category;

  final SortButtonLook look;

  /// Whether its menu has the view too: not beside the control that has it.
  final bool views;

  const SortButton({
    super.key,
    required this.category,
    this.look = SortButtonLook.full,
    this.views = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = librarySortControllerProvider(category);
    final caps = ref.watch(musicServiceProvider.select((s) => s.capabilities));
    final sortBy = ref.watch(
      provider.select((s) => s.effectiveFor(category, caps)),
    );
    final label = librarySortLabel(l10n, sortBy);
    final tooltip = l10n.menuOrderViewTooltipCurrent(label);
    List<Widget> items(BuildContext context) {
      final settings = ref.read(provider);
      final notifier = ref.read(provider.notifier);
      return [
        if (views && category.hasViews) ...[
          AppMenuLabel(l10n.commonViewMode),
          for (final mode in LibraryViewMode.values)
            AppMenuItem(
              onPressed: () => notifier.setViewMode(mode),
              icon: mode.icon,
              selected: settings.viewMode == mode,
              label: _viewLabel(l10n, mode),
            ),
          const AppMenuDivider(),
        ],
        AppMenuLabel(l10n.menuSortBy),
        for (final option in category.sortOptionsFor(caps))
          AppMenuItem(
            onPressed: () => notifier.setSortBy(option),
            icon: option.icon,
            selected: sortBy == option,
            label: librarySortLabel(l10n, option),
          ),
        const AppMenuDivider(),
        AppMenuLabel(l10n.menuOrder),
        for (final order in LibrarySortOrder.values)
          AppMenuItem(
            onPressed: () => notifier.setSortOrder(order),
            icon: order == LibrarySortOrder.ascending
                ? AppIcons.arrow_upward
                : AppIcons.arrow_downward,
            selected: settings.sortOrder == order,
            label: order == LibrarySortOrder.ascending
                ? l10n.menuOrderAscending
                : l10n.menuOrderDescending,
          ),
      ];
    }

    return MenuDrop(
      menuBuilder: items,
      builder: (context, toggle) => look == SortButtonLook.glyph
          ? FlumaelIconButton(
              icon: AppIcons.sort,
              style: FlumaelButtonStyle.soft,
              tooltip: tooltip,
              onTap: toggle,
            )
          : Tooltip(
              message: tooltip,
              child: FlumaelButton(
                icon: AppIcons.sort,
                label: label,
                style: FlumaelButtonStyle.soft,
                onTap: toggle,
              ),
            ),
    );
  }
}

/// The name of a filter.
String libraryFilterLabel(AppLocalizations l10n, LibraryFilter f) =>
    switch (f) {
      LibraryFilter.favorites => l10n.commonFavorites,
      LibraryFilter.downloaded => l10n.libraryFilterDownloaded,
      LibraryFilter.unplayed => l10n.libraryFilterUnplayed,
    };

/// The filters of a list, chosen from a phone's line.
class _FiltersButton extends ConsumerWidget {
  final List<LibraryFilterChip> filters;

  const _FiltersButton(this.filters);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return MenuDrop(
      menuBuilder: (context) => [
        for (final f in filters)
          AppMenuItem(
            icon: f._icon,
            label: libraryFilterLabel(l10n, f.filter),
            selected: ref
                .read(libraryFiltersProvider(f.category))
                .contains(f.filter),
            onPressed: () => ref
                .read(libraryFiltersProvider(f.category).notifier)
                .toggle(f.filter),
          ),
      ],
      builder: (context, toggle) => FlumaelIconButton(
        icon: AppIcons.filter_list,
        style: FlumaelButtonStyle.soft,
        tooltip: l10n.libraryFilters,
        onTap: toggle,
      ),
    );
  }
}

/// How a [LibraryFilterChip] is drawn: a chip on a phone's own line of them;
/// with its glyph and its name; or a circle that opens on its name while on.
enum FilterLook { chip, named, glyph }

/// One of the filters a tab can honour; they toggle and combine.
class LibraryFilterChip extends ConsumerWidget {
  final LibrarySortCategory category;
  final LibraryFilter filter;
  final FilterLook look;

  const LibraryFilterChip({
    super.key,
    required this.category,
    required this.filter,
    this.look = FilterLook.chip,
  });

  static const double _glyph = 20;
  static const double _side = (FlumaelTokens.controlM - _glyph) / 2;

  /// Before the name, and more than a glyph has after it.
  static const double _before = 8;
  static const double _after = 4;

  IconData get _icon => switch (filter) {
    LibraryFilter.favorites => AppIcons.favorite,
    LibraryFilter.downloaded => AppIcons.download,
    LibraryFilter.unplayed => AppIcons.headset_off,
  };

  double _width(BuildContext context, {required bool named}) =>
      FlumaelTokens.controlM +
      (named
          ? _before +
                _after +
                _wordsWidth(
                  context,
                  libraryFilterLabel(AppLocalizations.of(context), filter),
                  FlumaelTokens.labelM(),
                )
          : 0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final provider = libraryFiltersProvider(category);
    final on = ref.watch(provider.select((s) => s.contains(filter)));
    final label = libraryFilterLabel(AppLocalizations.of(context), filter);
    void toggle() => ref.read(provider.notifier).toggle(filter);
    if (look == FilterLook.chip) {
      return FlumaelChip(
        label: label,
        icon: on ? AppIcons.check : null,
        toggle: true,
        selected: on,
        onTap: toggle,
      );
    }
    final ink = on ? t.onPrimary : t.onSurfaceVariant;
    final named = on || look == FilterLook.named;
    final pill = Pressable(
      onTap: toggle,
      toggled: on,
      semanticLabel: label,
      shape: on
          ? ControlSize.m.onShape
          : const ControlShape.rounded(FlumaelTokens.controlM / 2),
      pressedShape: ControlSize.m.pressedShape,
      fill: on ? t.primary : t.surfaceContainer,
      overlayColor: ink,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: FlumaelTokens.controlM),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_icon, size: _glyph, color: ink),
              SpringTo.number(
                value: named ? 1 : 0,
                builder: (context, open, name) => ClipRect(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: open.clamp(0, 1),
                    child: name,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: _before,
                    end: _after,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: FlumaelTokens.labelM(color: ink),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return named ? pill : Tooltip(message: label, child: pill);
  }
}
