part of 'track_info_view.dart';

MediaEntity? _artistOf(MediaEntity e) {
  final id = e.artistId;
  final name = e.artistNames.isNotEmpty ? e.artistNames.join(', ') : e.artist;
  if (id == null || id.isEmpty || name == null || name.isEmpty) return null;
  return MediaEntity(id: id, name: name, type: MediaItemType.artist);
}

MediaEntity? _albumOf(MediaEntity e) {
  final id = e.albumId;
  final name = e.album;
  if (id == null || id.isEmpty || name == null || name.isEmpty) return null;
  return MediaEntity(
    id: id,
    name: name,
    type: MediaItemType.album,
    artist: e.artist,
    artistId: e.artistId,
  );
}

/// The track: its cover, its title, its artist and its album — links to
/// their pages when their ids are known.
class _Header extends ConsumerWidget {
  final TrackInfoData data;
  final void Function(MediaEntity entity)? open;

  /// The artwork namespace, when it is not the connected server's (a
  /// listening room's track).
  final String? serverId;

  const _Header({required this.data, required this.open, this.serverId});

  static const double _coverSize = 76;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = FlumaelTokens.of(context);
    final e = data.entity;
    final style = FlumaelTokens.bodyL(color: t.inkMuted);
    Widget link(String name, MediaEntity? target) => TextLink(
      name,
      style: style,
      onTap: target == null || open == null ? null : () => open!(target),
    );
    return Row(
      children: [
        CommonImage(
          artwork: e.toArtworkRef(
            serverId ?? ref.watch(currentServerIdProvider),
          ),
          placeholderIcon: AppIcons.music_note,
          width: _coverSize,
          height: _coverSize,
        ),
        const SizedBox(width: FlumaelTokens.itemGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TitleText(e.name, role: TitleRole.section, maxLines: 2),
              if (data.tags['artist'] case final artist? when artist.isNotEmpty)
                link(artist, _artistOf(e)),
              if (data.tags['album'] case final album? when album.isNotEmpty)
                link(album, _albumOf(e)),
            ],
          ),
        ),
      ],
    );
  }
}
