import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/core/replay_gain_plan.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/auto_download_service.dart';
import 'package:flumael/player/audio/services/dock_menu_service.dart';
import 'package:flumael/player/audio/services/home_widget.dart';
import 'package:flumael/player/audio/services/lazy_metadata_service.dart';
import 'package:flumael/player/audio/services/offline_art_service.dart';
import 'package:flumael/player/audio/services/own_track_factory.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/audio/services/playback_reporter.dart';
import 'package:flumael/player/audio/services/queue_streams.dart';
import 'package:flumael/player/audio/services/similar_music.dart';
import 'package:flumael/player/audio/services/taskbar_integration_service.dart';
import 'package:flumael/player/audio/services/track_details_loader.dart';
import 'package:flumael/player/car/car_channel.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/providers/replaced_queue.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flutter/foundation.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart'
    show
        MediaSessionCommand,
        MediaSessionCommandNext,
        MediaSessionCommandPause,
        MediaSessionCommandPlay,
        MediaSessionCommandPlayPause,
        MediaSessionCommandPrevious,
        MediaSessionCommandSeekTo,
        MediaSessionCommandStop;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'player_controller_provider.g.dart';

@Riverpod(keepAlive: true)
class PlayerController extends _$PlayerController {
  PlaybackService get _service => ref.read(playbackServiceProvider);

  late TrackDetailsLoader _details;

  @override
  Stream<PlaybackSnapshot> build() async* {
    final service = ref.watch(playbackServiceProvider);

    // Initialize loosely coupled background services.
    initSongsInUse(ref);
    initAutoDownloadService(ref);
    initLazyMetadataService(ref);
    initPlaybackReporting(ref);
    initTaskbarIntegration(ref, this);
    initDockMenuIntegration(ref, this);
    initHomeWidget(ref, this);
    initCar(ref, this);
    initQueueStreams(ref);
    initOfflineArt(ref);
    initSimilarMusic(ref, _goOnWith);
    _details = initTrackDetails(ref);

    // The OS media session's commands that are the app's to carry out.
    final sessionSub = service.mediaSessionCommands.listen(_onSessionCommand);
    ref.onDispose(sessionSub.cancel);

    // ReplayGain follows the track playing: the server's measured gains (Plex's
    // arrive with its details, `TrackDetailsLoader`) and, for the auto mode,
    // whether its album is playing in order. The engine writes only a result
    // that changed.
    void pushReplayGain() => unawaited(
      service.setReplayGainContext(
        ReplayGainContext.of(
          service.current.value,
          service.queue.value,
          index: service.currentIndex,
          shuffle: service.snapshot.value.shuffle,
        ),
      ),
    );
    final replayGainSubs = [
      service.current.stream.listen((_) => pushReplayGain()),
      service.queue.stream.listen((_) => pushReplayGain()),
      service.snapshot.stream
          .map((s) => s.shuffle)
          .distinct()
          .listen((_) => pushReplayGain()),
    ];
    ref.onDispose(() {
      for (final sub in replayGainSubs) {
        unawaited(sub.cancel());
      }
    });

    ref.listen(currentTrackProvider, (prev, next) {
      final id = next.value?.id;
      if (id == prev?.value?.id) return;
      ref.read(leftBackwardsProvider.notifier).playing(id);
    });

    // When the current track lacks a resolved artUri (typical for
    // SMB/Local/online items at queue-build time), resolve it in the
    // background and patch the live track so the lock-screen / notification
    // shows cover art.
    ref.listen(currentTrackProvider, (prev, next) async {
      final item = next.value;
      if (item == null || item.artUri != null) return;
      // A download's cover is the offline store's (`initOfflineArt`).
      if (item.playbackSource == offlineSource) return;
      final serverId = ref.read(ownServerIdProvider);
      // A room's track has its cover from the host; one queued before a
      // server switch has ids the server in use does not know.
      if (!item.isFromOwnServer(serverId)) return;
      final artworkRef = item.track.toArtworkRef(serverId);
      if (artworkRef is! SingleArtworkRef) return;

      final musicService = ref.read(ownMusicServiceProvider);
      // The user is actively playing this track, so force a fresh fetch even
      // if it's in the negative cache.
      final path = await ArtworkCacheService.getOrFetch(
        service: musicService,
        serverId: artworkRef.serverId,
        itemId: artworkRef.itemId,
        albumId: artworkRef.albumId,
        version: artworkRef.version,
        skipNegativeCache: true,
      );
      if (path == null) {
        debugPrint(
          '[ARTWORK] artUri patch skipped — fetch returned null for '
          '(server=${artworkRef.serverId}, item=${artworkRef.itemId}, '
          'album=${artworkRef.albumId})',
        );
        return;
      }
      // Race guard: the user may have skipped during the fetch.
      final stillCurrent = service.current.value;
      if (stillCurrent?.id != item.id) {
        debugPrint(
          '[ARTWORK] artUri patch dropped — track changed during fetch '
          '(item=${artworkRef.itemId})',
        );
        return;
      }
      // The item id of a server stream is its URL, token included: log
      // the server's item id instead.
      debugPrint('[ARTWORK] patched ${artworkRef.itemId} → $path');
      service.updateCurrent(stillCurrent!.copyWith(artUri: Uri.file(path)));
    });

    yield* service.snapshot.following;
  }

  // ── OS media session ──────────────────────────────────────────────────

  /// A command from the lock screen, a headset, media keys or audio focus.
  ///
  /// mpv_audio_kit has already applied play, pause, seek, shuffle and
  /// repeat to the player; next and previous are left to this (see
  /// `PlaybackService`), so they go through the same path as the app's
  /// buttons: "previous" restarts a track past its first 3 s, and in a
  /// listening room both are requests to the host. In a room a pause is
  /// this device's alone — the guest stays paused while the room plays on
  /// (`RoomGuest.holdLocally`) instead of being resumed by the next sync
  /// tick — and a seek is asked of the host.
  void _onSessionCommand(MediaSessionCommand command) {
    final g = _guest;
    switch (command) {
      case MediaSessionCommandNext():
        skipToNext();
      case MediaSessionCommandPrevious():
        skipToPrevious();
      case MediaSessionCommandPause():
      case MediaSessionCommandStop():
        g?.holdLocally();
      case MediaSessionCommandPlay():
        g?.releaseHold();
      case MediaSessionCommandPlayPause():
        if (g == null) return;
        _service.playWhenReady ? g.releaseHold() : g.holdLocally();
      case MediaSessionCommandSeekTo(:final position):
        // Without the permission the room puts the playhead back.
        g?.send(RoomSeek(position.inMilliseconds));
      default:
        break;
    }
  }

  // ── Shuffle / repeat ──────────────────────────────────────────────────

  // A room guest's shuffle and repeat are the host's to set: its own flags
  // would describe a playlist it does not own (see `roomControlsProvider`).

  void toggleShuffle() {
    if (_inRoom) return;
    _service.setShuffle(!_service.snapshot.value.shuffle);
  }

  void cycleRepeatMode() {
    if (_inRoom) return;
    _service.setRepeat(_service.snapshot.value.repeatMode.next);
  }

  void setShuffle(bool enabled) {
    if (_inRoom) return;
    _service.setShuffle(enabled);
  }

  void setRepeat(TrackRepeatMode mode) {
    if (_inRoom) return;
    _service.setRepeat(mode);
  }

  // ── Listening rooms ───────────────────────────────────────────────────
  // In someone else's room this device's player belongs to the room: the
  // transport becomes a request to the host (sent only with the
  // permission — the buttons are disabled without it), and starting
  // something of one's own leaves the room first.

  /// The room this device is a guest in, when it is in one.
  RoomGuest? get _guest => ref.read(roomGuestProvider)?.joined == true
      ? ref.read(roomGuestProvider.notifier)
      : null;

  bool get _inRoom => _guest != null;

  /// Asks the user before playing something of their own leaves the room
  /// ("Leave the room?"): true to go ahead. Set by the shell's room listener,
  /// which has a context for the sheet; with none set (tests, a headless run)
  /// leaving is not asked about.
  static Future<bool> Function(RoomLeavePrompt prompt)? confirmLeaveRoom;

  /// Starting playback of one's own leaves the room — once the user said
  /// so (see [confirmLeaveRoom]) — and says it did. False: they stayed,
  /// and nothing is to be played.
  Future<bool> _leaveRoomToPlay(String? title) async {
    final guest = _guest;
    if (guest == null) return true;
    final st = ref.read(roomGuestProvider);
    final name = st?.room?.name ?? '';
    final ask = confirmLeaveRoom;
    if (ask != null) {
      final ok = await ask(
        RoomLeavePrompt(
          hostName: st?.host?.name ?? '',
          roomName: name,
          title: title,
        ),
      );
      if (!ok) return false;
    }
    // The guest may have left by other means while the sheet was open.
    final still = _guest;
    if (still == null) return true;
    await still.leave(
      notice: RoomNotice(RoomNoticeKind.leftToPlay, roomName: name),
    );
    return true;
  }

  // While a guest browses the host's library, what it picks there goes into the
  // room: a tap adds, never replaces the queue.

  /// The host's library, when the app is browsing it — and so when the
  /// entities handed to the entry points below are the host's. [own]
  /// says they are not (the Download tab: the user's own files).
  bool _toRoom(bool own) =>
      !own && _inRoom && ref.read(activeRoomLibraryProvider) != null;

  /// Sends the host's tracks [tracks] to the room: at the end, after the
  /// one playing ([next]), or to play now ([now], control only).
  void _sendToRoom(
    List<MediaEntity> tracks, {
    bool next = false,
    bool now = false,
  }) {
    final guest = _guest;
    if (guest == null) return;
    final ids = [
      for (final t in tracks)
        if (t.type == MediaItemType.song) t.id,
    ];
    if (ids.isEmpty) return;
    final name = ref.read(roomGuestProvider)?.room?.name ?? '';
    final RoomIntent intent = now
        ? RoomPlayNow(ids)
        : next
        ? RoomAddNext(ids)
        : RoomAdd(ids);
    final notices = ref.read(roomNoticesProvider.notifier);
    if (!guest.send(intent)) {
      notices.show(
        RoomNotice(RoomNoticeKind.notAllowed, roomName: name, control: now),
      );
      return;
    }
    if (now) return; // The player says so itself.
    notices.show(
      RoomNotice(
        RoomNoticeKind.addedToRoom,
        roomName: name,
        count: ids.length,
        next: next,
      ),
    );
  }

  /// "Play now" on the host's library: [tracks] right after the one
  /// playing, and skip to them (the control permission). Outside room mode
  /// it is plain "Play".
  Future<void> playNow(List<MediaEntity> tracks, {int? ask}) async {
    if (tracks.isEmpty) return;
    final mine = ask ?? askToPlay();
    if (!isLastAsk(mine)) return;
    if (_toRoom(false)) return _sendToRoom(tracks, now: true);
    await playAlbum(tracks, ask: mine);
  }

  /// Queueing one's own tracks into a room cannot work — the host has no
  /// way to play them — so it is refused, with a word why.
  bool _refuseOwnInRoom() {
    if (!_inRoom) return false;
    final name = ref.read(roomGuestProvider)?.room?.name ?? '';
    ref
        .read(roomNoticesProvider.notifier)
        .show(RoomNotice(RoomNoticeKind.ownTracksInRoom, roomName: name));
    return true;
  }

  // ── Track resolution ──────────────────────────────────────────────────

  Future<PlayableTrackFactory> _factory() =>
      ref.read(ownTrackFactoryProvider)();

  /// Resolves [tracks] for the queue. Network-free for Jellyfin, and for
  /// Plex entities that carry a stream key; see [PlayableTrackFactory].
  @visibleForTesting
  Future<List<PlayableTrack>> buildQueue(List<MediaEntity> tracks) async =>
      (await (await _factory()).buildAll(tracks)).tracks;

  /// Asks again for the details of the track that is playing — the
  /// lyrics page's "Try again" after a failure, or on a track that came
  /// back without lyrics.
  Future<void> reloadDetails() => _details.reload();

  // ── Playback entry points ─────────────────────────────────────────────

  /// Counts the requests to play: the last one wins.
  int _asks = 0;

  /// Takes the user's tap on something that has yet to be fetched. The number
  /// goes to the entry point below as `ask:`, which does nothing when
  /// something else was asked for meanwhile. Without one, the call itself is
  /// the tap.
  int askToPlay() => ++_asks;

  /// Whether nothing else was asked for since [ask].
  bool isLastAsk(int ask) => ask == _asks;

  /// Plays [track] now, and what was queued goes on after it: it takes its
  /// place right after the playing one. One that was still to come moves up.
  Future<void> playTrack(
    MediaEntity track, {
    bool own = false,
    int? ask,
  }) async {
    if (_toRoom(own)) return _sendToRoom([track]);
    final mine = ask ?? askToPlay();
    if (!isLastAsk(mine)) return;
    if (!await _leaveRoomToPlay(track.name)) return;
    final playable = await (await _factory()).build(track);
    if (!isLastAsk(mine)) return;
    _dropSourceOfNothing();
    _leaving(back: false);
    await _service.playNow(playable);
  }

  /// [tracks] right after the playing one, or after the entry [after] of what
  /// is to come, in order: one queue build and one queue update for a whole
  /// album, not one per track.
  Future<void> playAllNext(
    List<MediaEntity> tracks, {
    bool own = false,
    String? after,
  }) async {
    if (tracks.isEmpty) return;
    if (_toRoom(own)) return _sendToRoom(tracks, next: true);
    if (_refuseOwnInRoom()) return;
    final playable = await buildQueue(tracks);
    _dropSourceOfNothing();
    await _service.playAllNext(playable, after: after);
  }

  /// [tracks] at the end of the queue, in order (see [playAllNext]).
  Future<void> addAllToQueue(
    List<MediaEntity> tracks, {
    bool own = false,
  }) async {
    if (tracks.isEmpty) return;
    if (_toRoom(own)) return _sendToRoom(tracks);
    if (_refuseOwnInRoom()) return;
    final playable = await buildQueue(tracks);
    _dropSourceOfNothing();
    await _service.addAllToQueue(playable);
  }

  /// Similar music after the last song: not something the user put there.
  Future<bool> _goOnWith(
    List<MediaEntity> tracks, {
    required bool Function() stillWanted,
  }) async {
    final playable = await buildQueue(tracks);
    if (!stillWanted()) return false;
    await _service.addAllToQueue([
      for (final t in playable) t.copyWith(similar: true),
    ], byHand: false);
    return true;
  }

  /// "Shuffle": [tracks] in a random order, with the player's shuffle mode on,
  /// so that the button says so and turning it on does not shuffle them again.
  /// Every "Shuffle" button in the app comes here rather than shuffling a list
  /// itself and calling [playAlbum].
  ///
  /// Turning shuffle off puts them back in the order of [tracks], unless they
  /// are [unordered]: songs drawn from a whole library have none.
  ///
  /// In room mode the shuffled list is added to the room's queue.
  Future<void> shufflePlay(
    List<MediaEntity> tracks, {
    bool own = false,
    QueueSource? from,
    bool unordered = false,
    int? ask,
  }) async {
    if (tracks.isEmpty) return;
    final places = [for (var i = 0; i < tracks.length; i++) i]..shuffle();
    final shuffled = [for (final i in places) tracks[i]];
    if (_toRoom(own)) return _sendToRoom(shuffled);
    await _play(
      shuffled,
      0,
      shuffled: true,
      ranks: unordered ? null : places,
      from: from,
      ask: ask,
    );
  }

  /// "Play": [tracks] in order, with the shuffle mode off — from
  /// [initialIndex] when a row of the list was tapped.
  ///
  /// In room mode it adds to the room's queue instead: the whole list (a
  /// "Play" button), or only the tapped row's track when [initialIndex] is
  /// given.
  ///
  /// [from] is what the player says the queue came from, and links to.
  Future<void> playAlbum(
    List<MediaEntity> tracks, {
    int? initialIndex,
    bool own = false,
    QueueSource? from,
    int? ask,
  }) async {
    if (_toRoom(own)) {
      if (initialIndex == null) return _sendToRoom(tracks);
      if (initialIndex < 0 || initialIndex >= tracks.length) return;
      return _sendToRoom([tracks[initialIndex]]);
    }
    return _play(
      tracks,
      initialIndex ?? 0,
      shuffled: false,
      from: from,
      ask: ask,
    );
  }

  void _setSource(QueueSource? from) => ref
      .read(queueSourceProvider.notifier)
      .set(from?.on(ref.read(ownServerIdProvider)));

  /// Tracks put in an empty queue come from nowhere, whatever was there.
  void _dropSourceOfNothing() {
    if (_service.queue.value.isEmpty) _setSource(null);
  }

  Future<void> _play(
    List<MediaEntity> tracks,
    int index, {
    required bool shuffled,
    List<int>? ranks,
    QueueSource? from,
    int? ask,
  }) async {
    if (tracks.isEmpty) return;
    final mine = ask ?? askToPlay();
    if (!isLastAsk(mine)) return;
    final title = tracks[index.clamp(0, tracks.length - 1)].name;
    final guest = _inRoom;
    if (!await _leaveRoomToPlay(title)) return;
    final built = await (await _factory()).buildAll(
      tracks,
      index: index,
      ranks: ranks,
    );
    if (!isLastAsk(mine)) return;
    final replaced = guest ? null : _handMadeQueue();
    _setSource(from);
    final playing = _service.playQueue(
      built.tracks,
      index: built.index,
      startOrder: PlaybackService.orderOf(built.tracks, built.ranks),
    );
    if (replaced != null) {
      ref.read(replacedQueueProvider.notifier).say(replaced);
    }
    await playing;
    if (!isLastAsk(mine)) return;
    // The flag only: the order is already the one wanted.
    await _service.setShuffleFlag(shuffled);
  }

  /// The queue as it stands, if the user made it up by hand and some of it is
  /// still to be heard. Not one with another server's tracks: that server is
  /// let go of with them.
  ReplacedQueue? _handMadeQueue() {
    final tracks = _service.queue.value;
    final index = _service.currentIndex;
    if (!_service.handMade || index < 0 || index >= tracks.length - 1) {
      return null;
    }
    final server = ref.read(ownServerIdProvider);
    if (!tracks.every((t) => t.isFromOwnServer(server))) return null;
    return ReplacedQueue(
      tracks: tracks,
      index: index,
      position: _service.position,
      startOrder: _service.startOrder,
      shuffle: _service.snapshot.value.shuffle,
      playing: _service.playWhenReady,
      source: ref.read(queueSourceProvider),
    );
  }

  /// Puts back a queue made by hand that Play took the place of, where it was.
  /// Not in a room, whose queue is the host's, nor on another server.
  Future<void> putBackQueue(ReplacedQueue queue) async {
    final server = ref.read(ownServerIdProvider);
    if (_inRoom || !queue.tracks.every((t) => t.isFromOwnServer(server))) {
      return;
    }
    final mine = askToPlay();
    ref.read(queueSourceProvider.notifier).set(queue.source);
    final back = _service.playQueue(
      queue.tracks,
      index: queue.index,
      play: queue.playing,
      at: queue.position,
      startOrder: queue.startOrder,
    );
    _service.handMade = true;
    await back;
    if (isLastAsk(mine)) await _service.setShuffleFlag(queue.shuffle);
  }

  // ── Transport passthrough ─────────────────────────────────────────────

  void play() {
    final g = _guest;
    if (g == null) {
      _service.play();
      return;
    }
    // Paused here alone (the lock screen, no permission): playing again only
    // rejoins the room's playhead; the room itself may be playing all along.
    g.releaseHold();
    g.send(const RoomPlay());
  }

  /// A guest who may not pause the room pauses this device alone.
  void pause() {
    final g = _guest;
    if (g == null) {
      _service.pause();
    } else if (!g.send(const RoomPause())) {
      g.holdLocally();
    }
  }

  /// Pauses this device: of a room's guest nobody else's sound, whatever they
  /// are allowed. Says whether the queue is this device's own.
  Future<bool> pauseHere() async {
    final g = _guest;
    if (g == null) {
      await _service.pause();
      return true;
    }
    g.holdLocally();
    return false;
  }

  void seek(Duration position) {
    final g = _guest;
    g == null
        ? _service.seek(position)
        : g.send(RoomSeek(position.inMilliseconds));
  }

  void _leaving({required bool back}) => ref
      .read(leftBackwardsProvider.notifier)
      .leave(back ? _service.current.value?.id : null);

  void skipToNext() {
    final g = _guest;
    _leaving(back: false);
    g == null ? _service.skipToNext() : g.send(const RoomNext());
  }

  void skipToPrevious() {
    final g = _guest;
    _leaving(back: g != null || !_service.previousRestarts);
    g == null ? _service.skipToPrevious() : g.send(const RoomPrevious());
  }

  void skipToQueueItem(int index) {
    final g = _guest;
    _leaving(back: index < _service.snapshot.value.queueIndex);
    if (g == null) {
      _service.skipToIndex(index);
      return;
    }
    final key = g.keyAt(index);
    if (key != null) g.send(RoomJump(key));
  }

  /// [newIndex] is mpv's `playlist-move` target (the index before the
  /// entry is taken out), as everywhere in the queue code.
  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    final g = _guest;
    if (g == null) return _service.moveQueueItem(oldIndex, newIndex);
    final key = g.keyAt(oldIndex);
    if (key == null) return;
    g.send(RoomMove(key, newIndex > oldIndex ? newIndex - 1 : newIndex));
  }

  /// Takes the queue entry at [index] out (not the one playing).
  Future<void> removeQueueItem(int index) async {
    final g = _guest;
    if (g == null) return _service.removeQueueItem(index);
    final key = g.keyAt(index);
    if (key != null) g.send(RoomRemove(key));
  }

  /// Takes out the entry [id], which was at [at] when that was asked: the
  /// queue may have moved on since. One that has just started is skipped, and
  /// one already heard is left.
  Future<void> removeUpcoming(String id, {required int at}) async {
    final queue = _service.queue.value;
    final playing = _service.snapshot.value.queueIndex;
    final now = at >= 0 && at < queue.length && queue[at].id == id
        ? at
        : queue.indexWhere((t) => t.id == id, playing < 0 ? 0 : playing);
    if (now == playing && now >= 0) return skipToNext();
    if (now > playing) await removeQueueItem(now);
  }

  /// Takes back what was just added: the tracks [itemIds] where they follow
  /// the entry [after], or each other for the last time, while they are still
  /// to play. Not in a room, whose queue is the host's.
  Future<void> removeAdded(List<String> itemIds, {String? after}) async {
    if (_inRoom) return;
    final queue = _service.queue.value;
    final now = _service.snapshot.value.queueIndex;
    for (var at = queue.length - itemIds.length; at > now && at >= 0; at--) {
      if (after != null && (at == 0 || queue[at - 1].id != after)) continue;
      if (itemIds.indexed.every((e) => queue[at + e.$1].itemId == e.$2)) {
        return _service.removeQueueItem(at, count: itemIds.length);
      }
    }
  }

  /// Takes out everything after the track that is playing.
  Future<void> clearUpcoming() async {
    final g = _guest;
    if (g == null) return _service.clearUpcoming();
    g.send(const RoomClearUpcoming());
  }

  /// Whether what is taken out of the queue can be put back: not by a guest,
  /// who has only the room's words for it.
  bool canRestoreQueue() => !_inRoom;

  /// Undoes [removeQueueItem] and [clearUpcoming]
  /// (see [PlaybackService.restoreToQueue]).
  Future<void> restoreToQueue(
    List<PlayableTrack> tracks, {
    required int at,
    required String after,
  }) async {
    if (canRestoreQueue()) {
      await _service.restoreToQueue(tracks, at: at, after: after);
    }
  }

  void setVolume(double volume) => _service.setVolume(volume);
}

/// What "Leave the room?" says: whose room, which room, and what the user
/// wanted to play.
@immutable
class RoomLeavePrompt {
  final String hostName;
  final String roomName;
  final String? title;
  const RoomLeavePrompt({
    required this.hostName,
    required this.roomName,
    this.title,
  });
}
