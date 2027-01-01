import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/play_event.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/shared/widgets/rows/list_segments.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/friend_widgets.dart';
import 'package:flumael/views/profile/page_column.dart';
import 'package:flumael/views/profile/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The user's last listens on this device, newest first, as many as asked.
// ignore: specify_nonobvious_property_types
final recentListensProvider = StreamProvider.autoDispose
    .family<List<PlayEvent>, int>((ref, limit) {
      ref.watch(ownServerIdProvider);
      return ref.watch(playEventStoreProvider).watchListens(limit: limit);
    });

/// The songs listened to last, and the way to all of them. Nothing where
/// nothing was.
class RecentListens extends ConsumerWidget {
  const RecentListens({super.key});

  static const int _few = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // One more says whether there are others.
    final read = ref.watch(recentListensProvider(_few + 1)).value ?? const [];
    if (read.isEmpty) return const SizedBox.shrink();
    final shown = read.take(_few).toList();
    return Padding(
      padding: const EdgeInsets.only(top: FlumaelTokens.sectionGap),
      child: PageColumn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              l10n.recentListensTitle,
              action: read.length > _few ? l10n.commonAll : null,
              onAction: read.length > _few
                  ? () => openPage(context, const RecentListensPage())
                  : null,
            ),
            const SizedBox(height: FlumaelTokens.titleGap),
            PageInset(
              inset: 0,
              child: Column(
                spacing: FlumaelTokens.segmentGap,
                children: [
                  for (final (i, listen) in shown.indexed)
                    ListenRow(
                      key: ValueKey(listen.startedAt),
                      listen: listen,
                      when: friendAgo(
                        l10n,
                        listen.startedAt.millisecondsSinceEpoch,
                      ),
                      place: RowPlace.of(i, shown.length),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A listen of the user's: the song, from the log at once and then as the
/// server has it, and when it was.
class ListenRow extends ConsumerWidget {
  final PlayEvent listen;
  final String when;
  final RowPlace place;

  const ListenRow({
    super.key,
    required this.listen,
    required this.when,
    required this.place,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(ownItemProvider(listen.trackId));
    // Asked and not there: the server has it no more.
    final gone = read is AsyncData<MediaEntity?> && read.value == null;
    return OwnLibraryScope(
      child: TrackRow(
        track: read.value ?? listen.song,
        when: when,
        place: place,
        onTap: gone
            ? null
            : () => ref
                  .read(playerControllerProvider.notifier)
                  .playTrack(
                    ref.read(ownItemProvider(listen.trackId)).value ??
                        listen.song,
                    own: true,
                  ),
      ),
    );
  }
}

/// All that is remembered of the last listens, by day.
class RecentListensPage extends ConsumerWidget {
  const RecentListensPage({super.key});

  static const int _most = 500;

  /// "Today", "Yesterday", "Monday 28 December", with its year where it is not
  /// this one.
  static String dayName(AppLocalizations l10n, DateTime day, DateTime now) {
    final days = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
    if (days == 0) return l10n.recentListensToday;
    if (days == 1) return l10n.recentListensYesterday;
    final format = day.year == now.year
        ? DateFormat.MMMMEEEEd(l10n.localeName)
        : DateFormat.yMMMMEEEEd(l10n.localeName);
    return toBeginningOfSentenceCase(format.format(day), l10n.localeName);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final listens = ref.watch(recentListensProvider(_most)).value ?? const [];
    final now = DateTime.now();
    final days = <String, List<PlayEvent>>{};
    for (final l in listens) {
      (days[dayName(l10n, l.startedAt, now)] ??= []).add(l);
    }
    final time = DateFormat.jm(l10n.localeName);
    return Scaffold(
      body: PageScroll(
        slivers: [
          PageSliver(child: PageTitle(l10n.recentListensTitle)),
          for (final (i, MapEntry(key: day, value: heard))
              in days.entries.indexed) ...[
            PageSliver(
              child: Padding(
                padding: EdgeInsets.only(
                  top: i == 0 ? 0 : FlumaelTokens.sectionGapDense,
                  bottom: FlumaelTokens.titleGap,
                ),
                child: SectionHeader(day, role: TitleRole.group),
              ),
            ),
            SliverSegments(
              itemCount: heard.length,
              itemBuilder: (context, i, place) => ListenRow(
                key: ValueKey(heard[i].startedAt),
                listen: heard[i],
                when: time.format(heard[i].startedAt),
                place: place,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
