/// Complete track information for the info sheet.
/// Combines technical metadata, file tags, and genre — all in one place.
class TrackDetails {
  // Technical
  final String? container;
  final String? codec;
  final int? bitrate;
  final int? sampleRate;
  final int? bitDepth;
  final int? channels;
  final int? fileSize;

  // Tags
  final String? artist;
  final String? albumArtist;
  final String? album;
  final String? genre;
  final int? year;
  final String? releaseDate;
  final String? composer;
  final int? trackNumber;
  final int? discNumber;

  const TrackDetails({
    this.container,
    this.codec,
    this.bitrate,
    this.sampleRate,
    this.bitDepth,
    this.channels,
    this.fileSize,
    this.artist,
    this.albumArtist,
    this.album,
    this.genre,
    this.year,
    this.releaseDate,
    this.composer,
    this.trackNumber,
    this.discNumber,
  });
}
