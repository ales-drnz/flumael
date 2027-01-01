import 'dart:typed_data';

import 'package:flumael/infrastructure/models/media_entity.dart';

const Object _unset = Object();

/// Marks a track that belongs to a listening room this device is a guest
/// in. Its ids are the *host's*: the guest's own server has never heard of
/// them, so nothing may look them up there — not the lyrics, not the
/// artwork pipeline, not the play reporting. [serverId] is the namespace
/// its covers are cached under (see `RoomGuest`).
class RoomTrackRef {
  /// The room's artwork namespace, a UUID derived from the host's id.
  final String serverId;

  /// The room queue entry this is.
  final String key;

  const RoomTrackRef({required this.serverId, required this.key});

  @override
  bool operator ==(Object other) =>
      other is RoomTrackRef && other.serverId == serverId && other.key == key;

  @override
  int get hashCode => Object.hash(serverId, key);
}

/// A track resolved for playback.
///
/// It carries the domain [track] ([MediaEntity], the single source of metadata)
/// plus everything the engine and UI need that the entity alone doesn't: the
/// resolved [mediaId] (the stream URL or local file path mpv opens), the
/// artwork, the lyrics, and the per-play session and source bookkeeping.
class PlayableTrack {
  /// Domain metadata for this track.
  final MediaEntity track;

  /// The URL or file path mpv actually opens. This is the identity used in
  /// the mpv playlist (a queue entry's `Media.uri`), so it doubles as the
  /// queue-item id.
  final String mediaId;

  /// Resolved cover-art location (often filled lazily once the track
  /// becomes current). Null until resolved.
  final Uri? artUri;

  /// Synced/plain lyrics, if any. Null until [detailsLoaded] — and after
  /// it, null means the track has none.
  final String? lyrics;

  /// Whether [lyrics] and the technical details on [track] (sample rate,
  /// bit depth) have been fetched.
  ///
  /// They are NOT fetched when the queue is built: that would cost one or two
  /// server round trips per track, all before the first note.
  /// `TrackDetailsLoader` fills them in when a track becomes current (and for
  /// the one after it), so a screen that reads [lyrics] must treat
  /// `!detailsLoaded` as "loading", not as "no lyrics".
  final bool detailsLoaded;

  /// The last attempt to fetch them failed (the server did not answer).
  /// [detailsLoaded] stays false, so the next hydration tries again, and a
  /// screen can say "couldn't load" with a retry instead of "no lyrics" —
  /// which would stay wrong for as long as the track is queued.
  final bool detailsFailed;

  /// Decoded embedded artwork bytes for offline tracks, shared per album.
  final Uint8List? artworkBytes;

  /// Unique per-play id used by server "now playing" reporting.
  final String playSessionId;

  /// Human-readable source label ('Streaming' / 'Offline (Cache)').
  final String playbackSource;

  /// The bitrate cap requested from the server (null = original / no cap).
  final int? requestedBitrate;

  /// The codec requested from the server (null = original / offline).
  final String? requestedCodec;

  /// The length mpv works out from the bitrate, for a [track] that has none.
  /// It can be far off, so it stays out of the entity, which is saved.
  final Duration? estimatedDuration;

  /// Set on a room guest's tracks (see [RoomTrackRef]).
  final RoomTrackRef? room;

  /// The id of the user's own server [track]'s ids belong to, stamped by
  /// `PlayableTrackFactory` when the queue is built. The queue outlives a
  /// server switch, and an id of the old server means nothing — or worse,
  /// another item — on the new one: reporting, hydration, the listening
  /// log, auto-download and lazy metadata all check [isFromOwnServer]
  /// before asking the server about this track. Null on a room track, and
  /// on a track built without a stamp (read as the active server's).
  final String? serverId;

  /// Added by the app after the last song (`initSimilarMusic`).
  final bool similar;

  const PlayableTrack({
    required this.track,
    required this.mediaId,
    required this.playSessionId,
    required this.playbackSource,
    this.artUri,
    this.lyrics,
    this.detailsLoaded = false,
    this.detailsFailed = false,
    this.artworkBytes,
    this.requestedBitrate,
    this.requestedCodec,
    this.estimatedDuration,
    this.room,
    this.serverId,
    this.similar = false,
  });

  /// The mpv playlist identity (== [mediaId]).
  String get id => mediaId;

  /// The real (server) track id — stable across transcode markers.
  String get itemId => track.id;

  String get title => track.name;

  String? get artist => track.artistNames.isNotEmpty
      ? track.artistNames.join(', ')
      : track.artist;

  String? get album => track.album;

  Duration? get duration => track.durationTicks != null
      ? Duration(microseconds: track.durationTicks! ~/ 10)
      : estimatedDuration;

  /// The server [track]'s ids belong to: the room's for a guest's track,
  /// else [activeServerId] (the one connected). Every artwork lookup for a
  /// playable track goes through this.
  String? sourceServerId(String? activeServerId) =>
      room?.serverId ?? serverId ?? activeServerId;

  /// Whether this track's ids are those of [ownServerId], the user's own
  /// server in use now — false for a room's track and for one queued
  /// before a server switch.
  bool isFromOwnServer(String? ownServerId) =>
      room == null && (serverId == null || serverId == ownServerId);

  PlayableTrack copyWith({
    MediaEntity? track,
    String? mediaId,
    Object? artUri = _unset,
    Object? lyrics = _unset,
    bool? detailsLoaded,
    bool? detailsFailed,
    Uint8List? artworkBytes,
    String? playSessionId,
    String? playbackSource,
    Object? requestedBitrate = _unset,
    String? requestedCodec,
    Duration? estimatedDuration,
    RoomTrackRef? room,
    String? serverId,
    bool? similar,
  }) => PlayableTrack(
    track: track ?? this.track,
    mediaId: mediaId ?? this.mediaId,
    artUri: identical(artUri, _unset) ? this.artUri : artUri as Uri?,
    lyrics: identical(lyrics, _unset) ? this.lyrics : lyrics as String?,
    detailsLoaded: detailsLoaded ?? this.detailsLoaded,
    detailsFailed: detailsFailed ?? this.detailsFailed,
    artworkBytes: artworkBytes ?? this.artworkBytes,
    playSessionId: playSessionId ?? this.playSessionId,
    playbackSource: playbackSource ?? this.playbackSource,
    requestedBitrate: identical(requestedBitrate, _unset)
        ? this.requestedBitrate
        : requestedBitrate as int?,
    requestedCodec: requestedCodec ?? this.requestedCodec,
    estimatedDuration: estimatedDuration ?? this.estimatedDuration,
    room: room ?? this.room,
    serverId: serverId ?? this.serverId,
    similar: similar ?? this.similar,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayableTrack &&
          other.mediaId == mediaId &&
          other.track == track &&
          other.artUri == artUri &&
          other.lyrics == lyrics &&
          other.detailsLoaded == detailsLoaded &&
          other.detailsFailed == detailsFailed &&
          other.requestedBitrate == requestedBitrate &&
          other.estimatedDuration == estimatedDuration &&
          other.room == room &&
          other.serverId == serverId &&
          other.similar == similar &&
          identical(other.artworkBytes, artworkBytes);

  // The cover bytes compare by identity (they are shared per album, and
  // arrive by `patchTrack` once the track is about to play).
  // `lyrics` and `detailsLoaded` are part of equality on purpose: Riverpod 3
  // filters notifications with `==`, so leaving them out would swallow the
  // update that delivers the lyrics to a screen already watching the track.
  @override
  int get hashCode => Object.hash(
    mediaId,
    track,
    artUri,
    lyrics,
    detailsLoaded,
    detailsFailed,
    requestedBitrate,
    estimatedDuration,
    serverId,
  );
}
