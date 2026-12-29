import 'package:flumael/infrastructure/models/media_entity.dart';

class OfflineTrack {
  final MediaEntity metadata;
  final int sizeBytes;
  final String? format;
  final int? bitrate;
  final String? qualityLabel;

  OfflineTrack({
    required this.metadata,
    required this.sizeBytes,
    this.format,
    this.bitrate,
    this.qualityLabel,
  });
}

class AlbumGroup {
  final String name;
  final String id;
  final List<OfflineTrack> tracks;

  int get sizeBytes => tracks.fold(0, (sum, track) => sum + track.sizeBytes);

  AlbumGroup({required this.name, required this.id, required this.tracks});
}

class ArtistGroup {
  final String name;
  final List<AlbumGroup> albums;

  ArtistGroup({required this.name, required this.albums});
}

/// Frozen copy of an album's structure as it was at download time:
/// the album entity plus every track the album had then, regardless
/// of whether each track was actually downloaded. The Downloads
/// section queries these to render the full track list offline,
/// greying out tracks whose files aren't present.
class AlbumSnapshot {
  final MediaEntity album;
  final List<MediaEntity> tracks;

  const AlbumSnapshot({required this.album, required this.tracks});
}
