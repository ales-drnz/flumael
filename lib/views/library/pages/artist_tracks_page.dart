import 'dart:async';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/shared/widgets/library/sliver_entities.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/room/own_library_scope.dart';
import 'package:flumael/views/library/providers/library_sort_provider.dart';
import 'package:flumael/views/library/utils/detail_tracks.dart';
import 'package:flumael/views/library/utils/library_playback_utils.dart';
import 'package:flumael/views/library/utils/picks_tracks.dart';
import 'package:flumael/views/library/widgets/list_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An artist's tracks, in [artistTracksOrder].
Future<List<MediaEntity>> readArtistTracks(
  MusicService service,
  String artistId,
) async => artistTracksOrder(await service.getArtistTracks(artistId));

/// The most played first; those played as often (never, most of them) from
/// the newest album, in its own order. The same tracks always come out the
/// same way, whatever order the server sent them in.
List<MediaEntity> artistTracksOrder(List<MediaEntity> tracks) {
  int by(MediaEntity a, MediaEntity b) {
    for (final order in [
      (b.playCount ?? 0).compareTo(a.playCount ?? 0),
      (b.productionYear ?? 0).compareTo(a.productionYear ?? 0),
      (a.album ?? '').compareTo(b.album ?? ''),
      (a.albumId ?? '').compareTo(b.albumId ?? ''),
      (a.parentIndexNumber ?? 0).compareTo(b.parentIndexNumber ?? 0),
      (a.indexNumber ?? 0).compareTo(b.indexNumber ?? 0),
      a.name.compareTo(b.name),
    ]) {
      if (order != 0) return order;
    }
    return a.id.compareTo(b.id);
  }

  return [...tracks]..sort(by);
}

/// Every track of an artist, as the artist's page read them.
class ArtistTracksPage extends ConsumerStatefulWidget {
  final MediaEntity artist;
  final List<MediaEntity> tracks;

  const ArtistTracksPage({
    super.key,
    required this.artist,
    required this.tracks,
  });

  @override
  ConsumerState<ArtistTracksPage> createState() => _ArtistTracksPageState();
}

class _ArtistTracksPageState extends ConsumerState<ArtistTracksPage>
    with DetailTracks, PicksTracks {
  List<MediaEntity>? _followed;

  @override
  void initState() {
    super.initState();
    tracks = widget.tracks;
  }

  @override
  Future<Iterable<(int, MediaEntity)>> everySong() async => tracks!.indexed;

  @override
  String get tracksSource => 'artist-detail';

  @override
  Future<List<MediaEntity>> readTracks(MusicService service) =>
      readArtistTracks(service, widget.artist.id);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    listenLibraryRefresh(
      ref,
      LibrarySortCategory.artistDetail,
      (_) => fetchTracks(),
      catalogue: true,
    );
    final player = ref.read(playerControllerProvider.notifier);
    final all = tracks!;
    // A room host's list is not poured whole into the room from here.
    final host = watchHostLibrary(context, ref) != null;
    // Read again, it may be another list.
    if (!identical(all, _followed)) {
      _followed = all;
      scheduleMicrotask(() => followPicks(all));
    }
    return Scaffold(
      body: PageScroll(
        onRefresh: fetchTracks,
        slivers: [
          PageSliver(
            child: PageTitle(l10n.artistTracksTitle(widget.artist.name)),
          ),
          ListControls(
            onPlay: host ? null : () => unawaited(player.playAlbum(all)),
            onShuffle: host ? null : () => unawaited(player.shufflePlay(all)),
            enabled: all.isNotEmpty,
            count: all.isEmpty ? null : l10n.songCount(all.length),
            figure: '${all.length}',
          ),
          SliverRows(
            itemCount: all.length,
            itemBuilder: (context, i, place) {
              final key = ValueKey(all[i].id);
              TrackRow row({
                required VoidCallback onTap,
                bool chosen = false,
                VoidCallback? onSelect,
              }) => TrackRow(
                track: all[i],
                place: place,
                omitArtist: widget.artist.name,
                ofArtist: true,
                chosen: chosen,
                onSelect: onSelect,
                onTap: onTap,
              );
              void play() => player.playAlbum(all, initialIndex: i);
              return host
                  ? HostTrackDrag(
                      key: key,
                      track: all[i],
                      child: row(onTap: play),
                    )
                  : SelectableTrackRow(
                      key: key,
                      track: all[i],
                      index: i,
                      around: () => all.indexed,
                      place: place,
                      onPlay: play,
                      row:
                          ({
                            required chosen,
                            required onSelect,
                            required onTap,
                          }) => row(
                            onTap: onTap,
                            chosen: chosen,
                            onSelect: onSelect,
                          ),
                    );
            },
          ),
        ],
      ),
    );
  }
}
