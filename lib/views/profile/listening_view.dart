import 'package:flumael/infrastructure/models/listening_stats.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/widgets/flumael/flumael_chips.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/genre_tiles.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/rows/slice_grid.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/profile/listened_covers.dart';
import 'package:flumael/views/profile/listening_chart.dart';
import 'package:flumael/views/profile/listening_words.dart';
import 'package:flumael/views/profile/page_column.dart';
import 'package:flumael/views/profile/profile_providers.dart';
import 'package:flumael/views/profile/recent_listens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The user's listening on this device over a period: how long, how much,
/// when, and what. From the listening log alone; the server only gives the
/// names and covers of the few most listened. A sliver.
class ListeningView extends ConsumerStatefulWidget {
  const ListeningView({super.key});

  @override
  ConsumerState<ListeningView> createState() => _ListeningViewState();
}

class _ListeningViewState extends ConsumerState<ListeningView> {
  ListeningPeriod _period = ListeningPeriod.week;

  /// What is on the page, until the chosen period has been read.
  ListeningStats? _shown;

  bool? _visible;

  /// The page stays built while another section is shown: come back to, it
  /// reads the log again, and what the server could not answer.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    final back = _visible == false && visible;
    _visible = visible;
    if (!back) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(listeningStatsProvider);
      final s = _shown;
      if (s == null) return;
      for (final item in [...s.topArtists, ...s.topAlbums, ...s.topTracks]) {
        final provider = ownItemProvider(item.id);
        if (ref.read(provider).hasError) ref.invalidate(provider);
      }
      if (ref.read(ownGenresProvider).hasError) {
        ref.invalidate(ownGenresProvider);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final read = ref.watch(listeningStatsProvider(_period));
    if (read.value case final now?) _shown = now;
    final s = _shown;
    if (s == null) {
      return read.hasError && !read.isLoading
          ? SliverPageMessage(
              child: PageMessage(
                icon: AppIcons.bar_chart,
                title: l10n.profileStatsFailed,
                onAction: () => ref.invalidate(listeningStatsProvider(_period)),
              ),
            )
          : const SliverToBoxAdapter(child: PageColumn(child: _Loading()));
    }
    if (!s.everListened) {
      return SliverPageMessage(
        child: PageMessage(
          icon: AppIcons.headphones,
          title: l10n.profileEmptyTitle,
          message: l10n.profileEmptyBody,
          actionLabel: l10n.downloadsBrowseLibrary,
          onAction: () => context.go('/library'),
        ),
      );
    }
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageColumn(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FlumaelSegmented<ListeningPeriod>(
                segments: [
                  for (final p in ListeningPeriod.values)
                    (
                      p,
                      p.days == null
                          ? l10n.profilePeriodYear
                          : l10n.friendsDays(p.days!),
                    ),
                ],
                selected: _period,
                onSelected: (p) => setState(() => _period = p),
              ),
            ),
          ),
          const SizedBox(height: FlumaelTokens.sectionGapDense),
          SectionChange(
            of: s.period,
            place: s.period.index,
            child: _Statistics(s),
          ),
        ],
      ),
    );
  }
}

class _Statistics extends StatelessWidget {
  final ListeningStats stats;

  const _Statistics(this.stats);

  @override
  Widget build(BuildContext context) {
    final s = stats;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageColumn(child: _Figures(s)),
        const SizedBox(height: FlumaelTokens.sectionGap),
        PageColumn(child: ListeningChart(stats: s)),
        const RecentListens(),
        ListenedCovers(kind: MediaItemType.artist, items: s.topArtists),
        ListenedCovers(kind: MediaItemType.album, items: s.topAlbums),
        _Tracks(s.topTracks),
        _Genres(s.genres),
      ],
    );
  }
}

/// The time listened, what it was before, and the plays, artists and
/// tracks under it. At the normal text size each is one line whatever it
/// says, so a period takes another's place without moving anything.
class _Figures extends StatelessWidget {
  final ListeningStats stats;

  const _Figures(this.stats);

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final s = stats;
    const role = TitleRole.entity;
    final height =
        role.scalerOf(context).scale(role.sizeFor(context)) * role.height;
    final number = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // On one line, smaller where it does not fit.
        SizedBox(
          height: height,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: TitleText(
              s.plays == 0
                  ? l10n.profileNoListens
                  : listeningTime(l10n, s.time),
              role: role,
              maxLines: 1,
            ),
          ),
        ),
        const SizedBox(height: FlumaelTokens.subtitleGap),
        Text(
          listeningCompared(l10n, s),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: FlumaelTokens.bodyL(color: t.inkMuted),
        ),
        const SizedBox(height: FlumaelTokens.sectionGapDense),
        SliceGrid(
          columns: const [3],
          radius: FlumaelShape.l,
          children: [
            for (final (count, word) in [
              (s.plays, l10n.profilePlaysWord(s.plays)),
              (s.artists, l10n.profileArtistsWord(s.artists)),
              (s.tracks, l10n.profileTracksWord(s.tracks)),
            ])
              SliceFigure(number.format(count), word),
          ],
        ),
      ],
    );
  }
}

/// The most played tracks, by how many times; a tap plays them from there.
/// One the server does not have any more is left out.
class _Tracks extends ConsumerWidget {
  final List<ListenedItem> items;

  const _Tracks(this.items);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = [for (final i in items) (i, ref.watch(ownItemProvider(i.id)))];
    final here = [
      for (final (i, r) in read)
        if (r.value case final track?) track.copyWith(playCount: i.plays),
    ];
    final waiting = read.where((r) => r.$2.value == null && r.$2.isLoading);
    if (here.isEmpty && waiting.isEmpty) return const SizedBox.shrink();
    return _Section(
      title: AppLocalizations.of(context).profileTopTracks,
      child: PageInset(
        inset: 0,
        child: Column(
          children: [
            for (final (i, track) in here.indexed)
              TrackRow(
                key: ValueKey(track.id),
                track: track,
                rank: i + 1,
                place: RowPlace.of(i, here.length),
                onTap: () => ref
                    .read(playerControllerProvider.notifier)
                    .playAlbum(here, initialIndex: i, own: true),
              ),
            if (waiting.isNotEmpty) LoadingRows(count: waiting.length),
          ],
        ),
      ),
    );
  }
}

class _Genres extends ConsumerWidget {
  final List<String> names;

  const _Genres(this.names);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (names.isEmpty) return const SizedBox.shrink();
    final read = ref.watch(ownGenresProvider);
    final genres = [for (final name in names) ?read.value?[name.toLowerCase()]];
    if (genres.isEmpty && !(read.isLoading && !read.hasValue)) {
      return const SizedBox.shrink();
    }
    return _Section(
      title: AppLocalizations.of(context).profileTopGenres,
      child: GenreTiles(genres: genres.isEmpty ? null : genres),
    );
  }
}

/// A titled part under the chart, with the room above it.
class _Section extends StatelessWidget {
  final String title;
  final Widget child;

  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: FlumaelTokens.sectionGap),
    child: PageColumn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title),
          const SizedBox(height: FlumaelTokens.titleGap),
          child,
        ],
      ),
    ),
  );
}

/// The first figures on their way: the log is on this device, so this is
/// seen for a moment at most.
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LoadingBlock(width: 260, height: 44),
      SizedBox(height: FlumaelTokens.sectionGapDense),
      LoadingBlock(width: 300, height: 48),
      SizedBox(height: FlumaelTokens.sectionGap),
      LoadingBlock(width: double.infinity, height: 200),
    ],
  );
}
