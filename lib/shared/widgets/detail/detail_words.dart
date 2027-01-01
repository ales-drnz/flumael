import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:material_ui/material_ui.dart';

/// The figures under a detail page's name: "2024, 8 songs, 33 min". Each is
/// given only once it is final, never a count that grows with the pages loaded
/// so far. [tracks] of a larger [of]: "6 of 10 songs".
String detailMetaLine(
  AppLocalizations l10n, {
  int? year,
  int? albums,
  int? tracks,
  int? of,
  Duration? duration,
}) => [
  if (year != null) '$year',
  if (albums != null) l10n.albumCount(albums),
  if (tracks != null && of != null && tracks != of)
    l10n.trackCountOf(tracks, of)
  else if (tracks != null && tracks > 0)
    l10n.trackCount(tracks),
  if (duration != null && duration.inSeconds > 0)
    detailDurationLabel(l10n, duration),
].join(', ');

/// "48 min", "1 h 32 min": to the minute, never "0 min".
String detailDurationLabel(AppLocalizations l10n, Duration d) {
  final total = ((d.inSeconds + 30) ~/ 60).clamp(1, 1 << 30);
  if (total < 60) return l10n.detailDurationMinutes(total);
  return l10n.detailDurationHours(total ~/ 60, total % 60);
}

/// How long [tracks] last together; null when none says.
Duration? totalDuration(Iterable<MediaEntity> tracks) {
  final ticks = tracks.fold(0, (sum, t) => sum + (t.durationTicks ?? 0));
  return ticks > 0 ? Duration(microseconds: ticks ~/ 10) : null;
}

/// The year of [entity], from its year or its release date.
int? entityYear(MediaEntity entity) =>
    entity.productionYear ??
    (entity.releaseDate == null
        ? null
        : DateTime.tryParse(entity.releaseDate!)?.year);

/// A playlist's artists: the two that appear most, then how many more.
String? playlistArtistsLine(AppLocalizations l10n, List<MediaEntity> tracks) {
  final counts = <String, int>{};
  for (final t in tracks) {
    final a = t.artist;
    if (a == null || a.isEmpty) continue;
    counts[a] = (counts[a] ?? 0) + 1;
  }
  if (counts.isEmpty) return null;
  final names = counts.keys.toList()
    ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  if (names.length <= 2) return names.join(', ');
  return l10n.detailArtistsAndOthers(
    names.take(2).join(', '),
    names.length - 2,
  );
}

/// How many albums an artist or a genre has: the server's own total, else
/// the list's length once its last page is in; null meanwhile.
int? albumCountFor(
  MediaEntity entity,
  isp.PagingState<int, MediaEntity> state, {
  required bool lastPage,
}) {
  final total = entity.childCount;
  if (total != null && total > 0) return total;
  return state.hasFetched && lastPage ? state.items.length : null;
}

/// The tracks with a play count, most played first, at most [limit].
List<MediaEntity> popularTracks(List<MediaEntity> tracks, {int limit = 5}) {
  final played = tracks.where((t) => (t.playCount ?? 0) > 0).toList()
    ..sort((a, b) => b.playCount!.compareTo(a.playCount!));
  return played.take(limit).toList();
}

/// Whose album this is, as a link to them when they have a page.
class DetailArtist extends StatelessWidget {
  final String? name;
  final String? id;

  const DetailArtist({super.key, required this.name, this.id});

  @override
  Widget build(BuildContext context) {
    final artist = name;
    if (artist == null || artist.isEmpty) return const SizedBox.shrink();
    final page = id;
    return TextLink(
      artist,
      style: FlumaelTokens.titleM(color: FlumaelTokens.of(context).ink),
      onTap: page == null || page.isEmpty
          ? null
          : () => openEntity(
              context,
              MediaEntity(id: page, name: artist, type: MediaItemType.artist),
            ),
    );
  }
}

/// An album's or an artist's genres as links. They are known by name, so a
/// genre is looked up when it is pressed.
class DetailGenres extends ConsumerStatefulWidget {
  final List<String> names;

  /// The figures they go on from, in the middle of the page; null where they
  /// have a line of their own.
  final String? after;

  const DetailGenres(this.names, {super.key, this.after});

  @override
  ConsumerState<DetailGenres> createState() => _DetailGenresState();
}

class _DetailGenresState extends ConsumerState<DetailGenres> {
  /// The font's, after a comma.
  static const double _space = 4;

  bool _busy = false;

  Future<void> _open(String name) async {
    if (_busy) return;
    _busy = true;
    try {
      final wanted = name.toLowerCase();
      final genres = await ref
          .read(catalogueServiceProvider)
          .getGenres(searchTerm: name, enrich: false);
      final match = genres
          .where((g) => g.name.toLowerCase() == wanted)
          .firstOrNull;
      if (match != null && mounted) openEntity(context, match);
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'detail-genre-link', context: name);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = FlumaelTokens.meta(
      color: FlumaelTokens.of(context).inkMuted,
      height: 20 / 14,
    );
    final names = widget.names.take(3).toList();
    Widget link(String name) =>
        TextLink(name, style: style, onTap: () => _open(name));
    final after = widget.after;
    if (after == null) {
      return Wrap(
        spacing: FlumaelTokens.controlGap,
        children: [for (final name in names) link(name)],
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: _space,
      children: [
        if (after.isNotEmpty)
          Text('$after,', textAlign: TextAlign.center, style: style),
        for (final (i, name) in names.indexed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: link(name)),
              if (i < names.length - 1)
                ExcludeSemantics(child: Text(',', style: style)),
            ],
          ),
      ],
    );
  }
}
