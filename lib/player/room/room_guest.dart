import 'dart:async';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_sync.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/remote_artwork_sources.dart';
import 'package:flumael/infrastructure/storage/songs_in_use.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/own_track_factory.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_library_service.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/player/room/room_pictures.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'room_guest.g.dart';
part 'room_guest_state.dart';

/// The guest's own queue from before it joined, put back when it leaves.
///
/// The entities, not the [PlayableTrack]s: those carry stream URLs, and a
/// Plex transcode session lives only as long as its track is queued, which
/// the room's queue ends. The queue is rebuilt from the entities on leaving,
/// and only on the server it was built on ([serverId]).
class _Saved {
  final List<MediaEntity> tracks;
  final int index;
  final Duration position;
  final String? serverId;

  /// The place of each track before the queue was shuffled
  /// ([PlaybackService.startRanks]).
  final List<int>? ranks;
  const _Saved(
    this.tracks,
    this.index,
    this.position,
    this.serverId,
    this.ranks,
  );
}

/// Being a guest in a room — null while this device is in none.
///
/// The guest's player plays the room's queue from the host's audio proxy
/// and follows the host's playhead: [_tick] measures the distance every
/// quarter second and closes it — a percent or two of speed for small
/// gaps (inaudible), a jump for large ones. The guest's own queue is put
/// aside on joining and back (paused) on leaving.
@Riverpod(keepAlive: true)
class RoomGuest extends _$RoomGuest {
  RoomClient? _client;
  String _artworkNamespace = '';
  RoomLibraryService? _library;
  final List<StreamSubscription<Object?>> _subs = [];
  Timer? _ticker;
  _Saved? _saved;
  Completer<void>? _cancelJoin;
  bool _leaving = false;

  /// Goes up with every join, cancel and leave: a join or a reconnection
  /// started under an earlier one stops at its next step.
  int _turn = 0;

  /// The player is the room's: its queue is aside and its settings are
  /// changed, for [_finish] to put back.
  bool _inside = false;

  /// The last way out of a room. A join waits for it: until it is over the
  /// player is not the guest's own.
  Future<void> _undone = Future.value();

  /// Paused on this device alone — from the lock screen, a headset, a
  /// call — while the room plays on. [_tick] leaves the player paused
  /// until the user plays again ([releaseHold]).
  bool _held = false;

  /// One queue edit at a time: they await mpv, and two interleaved would
  /// compute their indices against each other's half-done work.
  Future<void> _queueLock = Future.value();

  // Guest-side playhead, extrapolated between mpv's position events.
  Duration _lastPosition = Duration.zero;
  int _lastPositionAt = 0;
  final PlayheadEstimator _playhead = PlayheadEstimator();
  final Stopwatch _local = Stopwatch()..start();

  bool _seeking = false;
  int _cooldownUntil = 0;
  int _lastReport = 0;

  /// How long after `play` the sound really starts, learnt from the error
  /// measured after each aligned start ([_realign]); the start is called
  /// that much early.
  int _resumeLatencyMs = 20;

  /// How far ahead an aligned start aims: enough for the seek, the request
  /// to the host and the decoder to be done before the room gets there.
  /// Grows when a start comes too late.
  int _alignLeadMs = 400;

  /// An aligned start happened; the next readings tell how good it was.
  bool _calibrate = false;

  /// The last few measured distances. Each one is noisy — ±30 ms, measured:
  /// both playheads are read from position events 33 ms apart and the
  /// host's arrives a frame at a time — while the real distance holds
  /// within a few ms. Acting on each single reading would chase the noise,
  /// so the guest acts on their median. Emptied at every discontinuity.
  final List<int> _diffs = [];
  static const _window = 8;

  int get _median {
    final sorted = [..._diffs]..sort();
    return sorted[sorted.length ~/ 2];
  }

  /// The guest's pitch-correction setting before the room, put back on
  /// leaving. It is off in a room: with it on, a nudge moves the position
  /// and not the sound.
  bool? _pitchBefore;

  /// The guest's own repeat, put back on leaving: on in a room, it would
  /// play each track's start again while the host moves on.
  TrackRepeatMode? _repeatBefore;

  /// How this device came in, for going back in after the connection is lost.
  RoomWayBack? _way;

  /// Every measurement the guest makes, for a harness that measures the
  /// sync: what it believes its distance is, and the speed it then plays at.
  @visibleForTesting
  static void Function(int diffMs, double rate, bool seeking)? debugOnTick;

  /// The guest's decisions (jumps, track switches), for the same harness.
  @visibleForTesting
  static void Function(String what)? debugOnEvent;

  @override
  RoomGuestState? build() {
    ref.onDispose(() => unawaited(_teardown()));
    // The guest's own queue, aside until the room ends.
    ref.onDispose(
      ref
          .read(songsInUseProvider)
          .register(
            () => switch (_saved) {
              _Saved(:final tracks, :final serverId?) => [
                for (final t in tracks) (serverId: serverId, itemId: t.id),
              ],
              _ => const [],
            },
          ),
    );
    return null;
  }

  PlaybackService get _service => ref.read(playbackServiceProvider);

  int get _now => _local.elapsedMilliseconds;

  /// The artwork namespace of the room hosted by [hostId]: a UUID, so the
  /// cache's orphan sweep reaps its covers once the room is gone.
  static String artworkNamespaceFor(String hostId) =>
      const Uuid().v5(Namespace.url.value, 'flumael-room:$hostId');

  // ── Joining and leaving ──────────────────────────────────────────────

  /// Joins the room at [addresses] (tried in turn — an invite lists every
  /// address the host has). Returns how it went; on success the guest's
  /// player follows the room from now on. With [hostId] only that device
  /// will do.
  Future<RoomJoinOutcome> join(
    List<RoomAddress> addresses, {
    String? code,
    String? hostId,
  }) async {
    if (addresses.isEmpty) return const RoomUnreachable();
    if (state != null) await leave();
    await _undone;
    if (!ref.mounted) return _givenUp;
    final turn = ++_turn;
    bool gone() => !ref.mounted || turn != _turn;
    final cancel = _cancelJoin = Completer<void>();
    // One room at a time: hosting and visiting at once makes no sense.
    if (ref.read(roomHostProvider) != null) {
      await ref.read(roomHostProvider.notifier).end();
      if (gone()) return _givenUp;
    }
    final identity = await ref.read(roomIdentityProvider.future);
    if (gone()) return _givenUp;
    final profile = await _profile();
    if (gone()) return _givenUp;
    RoomJoinOutcome outcome = const RoomUnreachable();
    for (final address in addresses) {
      state = RoomGuestState(
        phase: RoomGuestPhase.connecting,
        address: address,
      );
      outcome = await RoomClient.join(
        address,
        identity: identity,
        profile: profile,
        code: code,
        hostId: hostId,
        cancelled: cancel.future,
        onPending: () {
          if (!gone() && state?.address == address) {
            state = state!.copyWith(phase: RoomGuestPhase.waiting);
          }
        },
      );
      // Cancelled while waiting (the user closed the sheet).
      if (gone()) {
        if (outcome is RoomJoined) unawaited(outcome.client.leave());
        return _givenUp;
      }
      if (outcome is! RoomUnreachable) break;
    }
    switch (outcome) {
      case RoomJoined(:final client):
        _way = RoomWayBack(
          roomName: client.state.name,
          addresses: [
            client.address,
            for (final a in addresses)
              if (a != client.address) a,
          ],
          code: code,
          hostId: roomMemberId(client.hostPublicKey),
        );
        if (await _enter(client, gone)) return outcome;
        if (cancel.isCompleted) return _givenUp;
        // The room went before the guest was in.
        final reason = await client.ended;
        return reason == null ? const RoomUnreachable() : RoomRefused(reason);
      case RoomRefused():
      case RoomUnreachable():
        state = null;
    }
    return outcome;
  }

  /// How a join ends that the user, or a later one, gave up.
  static const _givenUp = RoomRefused(RoomRejection.declined);

  /// Stops a join in progress, or a reconnection.
  void _giveUp() {
    _turn++;
    final c = _cancelJoin;
    if (c != null && !c.isCompleted) c.complete();
  }

  /// Who this device says it is: the name and colour of the settings, and its
  /// picture (the user's profile) when it has one: like the name, shown in
  /// every room it joins.
  Future<RoomProfile> _profile() async {
    final settings = ref.read(roomSettingsControllerProvider);
    Uint8List? avatar;
    final pictures = ref.read(roomPicturesProvider);
    final key = pictures.myKey();
    if (key != null) {
      try {
        avatar = await pictures.read(key);
      } catch (e, s) {
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'room',
          key: 'avatar-read',
          context: 'reading my picture',
        );
      }
    }
    return RoomProfile(
      name: settings.displayName,
      color: settings.color,
      device: roomDeviceLabel(),
      avatar: avatar,
    );
  }

  /// Picture keys asked of a host in this session: each is fetched once
  /// (a failure is not retried until the next session), and the set is
  /// bounded.
  final Set<String> _avatarsAsked = {};

  /// Fetches the members' pictures this device does not hold yet, one at a
  /// time, from the host's `/avatar`, and keeps them with the friends'
  /// avatars — where the widgets find them.
  Future<void> _wantAvatars(RoomClient client, RoomState room) async {
    final pictures = ref.read(roomPicturesProvider);
    for (final m in room.members) {
      final key = m.avatarKey;
      if (key == null || _avatarsAsked.contains(key)) continue;
      if (_avatarsAsked.length > 512) _avatarsAsked.clear();
      _avatarsAsked.add(key);
      try {
        if (await pictures.read(key) != null) continue;
        if (!ref.mounted || !identical(client, _client)) return;
        final bytes = await client.fetchAvatar(key);
        if (bytes == null) continue;
        await pictures.keep(key, bytes);
      } catch (e, s) {
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'room',
          key: 'avatar-keep',
          context: 'keeping a member picture',
        );
      }
    }
  }

  /// Stops waiting at the door.
  void cancel() {
    if (state?.joined ?? false) return;
    _giveUp();
    if (state == null) return;
    state = null;
    // Let in a moment ago: what [_enter] did so far is undone.
    if (_inside) unawaited(_finish(null, leaving: _client));
  }

  /// Takes the player into [client]'s room. False when [gone] says that the
  /// join was given up meanwhile: whoever gave it up undoes it.
  Future<bool> _enter(RoomClient client, bool Function() gone) async {
    bool stop() {
      if (!gone()) return false;
      unawaited(client.leave().catchError((_) {}));
      return true;
    }

    _inside = true;
    final s = _service;
    // Put the guest's own queue aside — it comes back on leaving.
    final queue = s.queue.value;
    if (queue.isNotEmpty && queue.every((t) => t.room == null)) {
      final i = s.currentIndex;
      _saved = _Saved(
        [for (final t in queue) t.track],
        i < 0 ? 0 : i,
        s.position,
        queue.first.serverId ?? ref.read(ownServerIdProvider),
        s.startRanks,
      );
    }
    _held = false;
    await s.pause();
    if (stop()) return false;
    await s.setRoomMode(true);
    if (stop()) return false;
    _pitchBefore ??= s.pitchCorrection;
    await s.setPitchCorrection(false);
    if (stop()) return false;
    await s.holdNormalSpeed(true);
    if (stop()) return false;
    _repeatBefore ??= s.snapshot.value.repeatMode;
    await s.setRepeat(TrackRepeatMode.off);
    if (stop()) return false;
    _attach(client);
    // The first pong gives the host's clock; loading before it would start
    // the track at a guess and jump a moment later. It comes in one round
    // trip — on a LAN, milliseconds.
    for (var i = 0; i < 20 && client.hostNowMs == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (stop()) return false;
    }
    state = RoomGuestState(
      phase: RoomGuestPhase.joined,
      address: client.address,
      room: client.state,
      memberId: client.memberId,
      playing: client.clock.playing,
    );
    unawaited(_probeLibrary(client));
    await _locked(_reload);
    return true;
  }

  /// Room mode needs a host that answers `caps`; one that does not (an earlier
  /// version) leaves [RoomGuestState.library] null and the add sheet in charge.
  Future<void> _probeLibrary(RoomClient client) async {
    try {
      final caps = RoomLibraryCaps.fromJson(
        await client.request(RoomLibraryOps.caps),
      );
      final st = state;
      if (caps == null || st == null || !identical(client, _client)) return;
      _library?.hostSorts = caps.sorts;
      state = st.copyWith(library: caps);
    } catch (_) {
      // Not supported, or the room went: no room mode, nothing to report.
    }
  }

  void _attach(RoomClient client) {
    _client = client;
    final namespace = artworkNamespaceFor(roomMemberId(client.hostPublicKey));
    if (_library?.serverId != namespace) {
      _library = RoomLibraryService(
        client: () => _client,
        serverId: namespace,
        hostName: () => state?.host?.name ?? '',
      );
    }
    _artworkNamespace = namespace;
    ref
        .read(remoteArtworkSourcesProvider.notifier)
        .put(_artworkNamespace, _library!);
    _subs
      ..add(
        client.states.listen((room) {
          final st = state;
          if (st != null) state = st.copyWith(room: room);
          unawaited(_locked(_applyQueue));
          unawaited(_wantAvatars(client, room));
        }),
      )
      ..add(
        client.clocks.listen((clock) {
          state = state?.copyWith(playing: clock.playing);
          _tick();
        }),
      )
      ..add(
        _service.current.stream.listen((_) {
          // mpv still reports the old file's position for a moment after a
          // track change (by a gapless transition, too): read nothing until
          // the new one does, or a stale 150 s reads as "far ahead" and the
          // guest jumps.
          _diffs.clear();
          _playhead.reset();
          _lastPosition = Duration.zero;
          _cooldownUntil = _now + 600;
        }),
      )
      ..add(
        _service.positionStream.listen((p) {
          _lastPosition = p;
          _lastPositionAt = _now;
          final st = _service.player.state;
          _playhead.add(
            posMs: p.inMilliseconds,
            atMs: _lastPositionAt,
            rate: st.settings.rate,
            playing:
                st.playback.playing &&
                !st.network.buffering &&
                !st.network.pausedForCache,
          );
        }),
      );
    unawaited(client.ended.then((reason) => _onEnded(client, reason)));
    unawaited(_wantAvatars(client, client.state));
    _ticker ??= Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _tick(),
    );
  }

  Future<void> _detach() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  /// How long a lost connection is tried again, and how often.
  @visibleForTesting
  static Duration reconnectFor = const Duration(seconds: 30);
  @visibleForTesting
  static Duration reconnectEvery = const Duration(seconds: 3);

  Future<void> _onEnded(RoomClient client, RoomRejection? reason) async {
    if (_leaving || !identical(client, _client)) return;
    if (state?.joined != true) {
      // Before the guest was in: [join] says so, there is no room to go
      // back to.
      _turn++;
      return _finish(null);
    }
    final turn = _turn;
    bool gone() => !ref.mounted || turn != _turn || state == null || _leaving;
    final roomName = state?.room?.name ?? '';
    if (reason != null) {
      await _finish(
        RoomNotice(
          reason == RoomRejection.kicked
              ? RoomNoticeKind.removed
              : RoomNoticeKind.ended,
          roomName: roomName,
          reason: reason,
        ),
      );
      return;
    }
    // Dropped: keep playing what the player already has (its stream URLs
    // stay valid on the host) and try to get back for half a minute.
    await _detach();
    if (gone()) return;
    state = state!.copyWith(
      phase: RoomGuestPhase.reconnecting,
      sync: RoomSyncState.unknown,
    );
    final identity = await ref.read(roomIdentityProvider.future);
    final profile = await _profile();
    final way = _way;
    final addresses = way?.addresses ?? [client.address];
    final until = DateTime.now().add(reconnectFor);
    for (var i = 0; DateTime.now().isBefore(until) && !gone(); i++) {
      final outcome = await RoomClient.join(
        addresses[i % addresses.length],
        identity: identity,
        profile: profile,
        code: way?.code,
        hostId: roomMemberId(client.hostPublicKey),
        cancelled: _cancelJoin?.future,
        connectTimeout: const Duration(seconds: 3),
      );
      if (gone()) {
        if (outcome is RoomJoined) unawaited(outcome.client.leave());
        return;
      }
      switch (outcome) {
        case RoomJoined(client: final again):
          _attach(again);
          state = state!.copyWith(
            phase: RoomGuestPhase.joined,
            room: again.state,
            memberId: again.memberId,
            playing: again.clock.playing,
          );
          // The queue's URLs hold the address and the token: with another of
          // either they lead nowhere.
          final same =
              again.address == client.address && again.token == client.token;
          await _locked(same ? _applyQueue : _reload);
          return;
        case RoomRefused(:final reason):
          // Its code has changed: whoever has the new one goes back in.
          final code = reason == RoomRejection.code;
          await _finish(
            RoomNotice(
              code ? RoomNoticeKind.dropped : RoomNoticeKind.refused,
              roomName: roomName,
              reason: reason,
              back: code ? way : null,
            ),
          );
          return;
        case RoomUnreachable():
          // Every address, then a rest.
          if ((i + 1) % addresses.length == 0) {
            await Future<void>.delayed(reconnectEvery);
          }
      }
    }
    if (!gone()) {
      await _finish(
        RoomNotice(RoomNoticeKind.dropped, roomName: roomName, back: way),
      );
    }
  }

  /// Leaves the room and puts the guest's own queue back (paused).
  Future<void> leave({RoomNotice? notice}) async {
    if (state == null) return;
    _giveUp();
    await _finish(notice, leaving: _client);
  }

  /// Out of the room: says goodbye to [leaving], closes what [_attach]
  /// opened, gives the guest its player back and shows [notice]. One at a
  /// time, so that a second one finds nothing left to undo.
  Future<void> _finish(RoomNotice? notice, {RoomClient? leaving}) {
    _leaving = true;
    final done = _undone.then((_) => _undo(notice, leaving));
    // A failure is the caller's; the next way out runs all the same.
    _undone = done.catchError((_) {});
    return done;
  }

  Future<void> _undo(RoomNotice? notice, RoomClient? leaving) async {
    _leaving = true;
    try {
      await leaving?.leave();
    } catch (_) {
      // Already gone.
    }
    await _teardown();
    if (!ref.mounted) return;
    state = null;
    if (_inside) {
      _inside = false;
      await _restore();
    }
    if (notice != null && ref.mounted) {
      ref.read(roomNoticesProvider.notifier).show(notice);
    }
    _leaving = false;
  }

  /// Puts back the queue and the settings the player had before the room.
  Future<void> _restore() async {
    final s = _service;
    try {
      await s.setRate(1);
      final pitch = _pitchBefore;
      _pitchBefore = null;
      if (pitch != null) await s.setPitchCorrection(pitch);
      await s.holdNormalSpeed(false);
      final repeat = _repeatBefore;
      _repeatBefore = null;
      if (repeat != null) await s.setRepeat(repeat);
      _held = false;
      await s.setRoomMode(false);
      await s.clear();
      final saved = _saved;
      _saved = null;
      if (saved != null &&
          saved.tracks.isNotEmpty &&
          saved.serverId == ref.read(ownServerIdProvider)) {
        final factory = await ref.read(ownTrackFactoryProvider)();
        final built = await factory.buildAll(
          saved.tracks,
          index: saved.index < 0 ? 0 : saved.index,
          ranks: saved.ranks,
        );
        await s.playQueue(
          built.tracks,
          index: built.index,
          play: false,
          at: built.hasCurrent ? saved.position : Duration.zero,
          startOrder: PlaybackService.orderOf(built.tracks, built.ranks),
        );
      }
    } catch (e, st) {
      ErrorReporter.report(e, st, source: 'room', context: 'restore queue');
    }
  }

  Future<void> _teardown() async {
    _ticker?.cancel();
    _ticker = null;
    await _detach();
    _client = null;
    _library?.close();
    _library = null;
    // Also run on dispose, when the ref is gone by the time the await
    // returns.
    if (_artworkNamespace.isNotEmpty && ref.mounted) {
      ref.read(remoteArtworkSourcesProvider.notifier).remove(_artworkNamespace);
    }
  }

  // ── Following the room ───────────────────────────────────────────────

  Future<void> _locked(Future<void> Function() body) {
    final next = _queueLock.then((_) => body()).catchError((
      Object e,
      StackTrace s,
    ) {
      ErrorReporter.report(e, s, source: 'room', context: 'guest queue');
    });
    _queueLock = next;
    return next;
  }

  PlayableTrack _playable(RoomClient client, RoomTrack t) => PlayableTrack(
    track: t.toEntity(),
    mediaId: client.streamUrl(t).toString(),
    playSessionId: t.key,
    playbackSource: 'Streaming',
    artUri: client.artUrl(t.albumId ?? t.itemId),
    room: RoomTrackRef(serverId: _artworkNamespace, key: t.key),
  );

  /// Where the room's playhead is, for this guest, now — with the guest's
  /// own audio delay ([RoomSettings.latencyMs]) added: output that comes
  /// out late has to be fed early.
  int? _expectedMs() {
    final client = _client;
    final hostNow = client?.hostNowMs;
    if (client == null || hostNow == null) return null;
    return client.clock.positionAt(hostNow) +
        ref.read(roomSettingsControllerProvider).latencyMs;
  }

  int _actualMs() {
    final estimate = _playhead.positionAt(_now);
    if (estimate != null && _playhead.samples >= 5) return estimate;
    var ms = _lastPosition.inMilliseconds;
    final p = _service.player.state;
    if (p.playback.playing) {
      final since = _now - _lastPositionAt;
      if (since > 0 && since < 300) ms += (since * p.settings.rate).round();
    }
    return ms;
  }

  /// Loads the room's whole queue afresh, at the host's entry and position.
  Future<void> _reload() async {
    final client = _client;
    if (client == null) return;
    final room = client.state;
    if (room.queue.isEmpty) {
      if (_service.queue.value.isNotEmpty) await _service.clear();
      return;
    }
    final tracks = [for (final t in room.queue) _playable(client, t)];
    final at = room.queue.indexWhere((t) => t.key == client.clock.current);
    _diffs.clear();
    _playhead.reset();
    // Loaded paused, then started on the beat by [_realign] — loading takes
    // a variable while (a request to the host), starting from paused does
    // not.
    // `skip(1)`: the stream starts with the current track's length.
    final loaded = _service.player.stream.duration
        .skip(1)
        .firstWhere((d) => d > Duration.zero)
        .timeout(const Duration(seconds: 8));
    loaded.ignore();
    await _service.playQueue(tracks, index: at < 0 ? 0 : at, play: false);
    try {
      await loaded;
    } catch (_) {
      // Never loaded: the ticks will try again.
    }
    if (at >= 0) await _realign();
  }

  /// Turns the guest's playlist into the room's with the fewest edits, so
  /// a track added or moved upstream never interrupts what is playing.
  Future<void> _applyQueue() async {
    final client = _client;
    if (client == null) return;
    final room = client.state;
    final mine = _service.queue.value;
    if (room.queue.isEmpty || mine.isEmpty) return _reload();
    if (mine.any((t) => t.room?.serverId != _artworkNamespace)) {
      return _reload();
    }
    final byKey = {for (final t in room.queue) t.key: t};
    final ops = planQueueEdits(
      current: [for (final t in mine) t.room!.key],
      target: [for (final t in room.queue) t.key],
      playing: _service.currentEntry?.room?.key,
    );
    if (ops == null) return _reload();
    for (final op in ops) {
      switch (op) {
        case QueueRemove(:final index):
          await _service.removeQueueItem(index);
        case QueueAppend(:final keys):
          await _service.addAllToQueue([
            for (final k in keys) _playable(client, byKey[k]!),
          ]);
        case QueueMove(:final from, :final to):
          await _service.moveQueueItem(from, to);
      }
    }
  }

  void _tick() {
    final client = _client;
    final st = state;
    if (client == null || st == null || !st.joined || _seeking) return;
    final clock = client.clock;
    final s = _service;
    final p = s.player.state;
    final expected = _expectedMs();
    if (expected == null) return;

    if (clock.current == null) {
      if (p.playback.playWhenReady) unawaited(s.pause());
      return;
    }
    final mine = s.currentEntry?.room?.key;
    if (mine != clock.current) {
      _followTrack(clock.current!, expected);
      return;
    }
    final actual = _actualMs();
    final raw = expected - actual;
    debugOnTick?.call(raw, p.settings.rate, _seeking);
    // A reading far from the others is a discontinuity (a seek, a pause, a
    // latency change), not noise: start the window again from it.
    if (_diffs.isNotEmpty && (raw - _median).abs() > 150) _diffs.clear();
    _diffs.add(raw);
    if (_diffs.length > _window) _diffs.removeAt(0);
    final diff = _median;
    _report(diff);
    // Too few readings to tell noise from distance — except for a gap no
    // noise explains.
    final settled = _diffs.length >= 4 || diff.abs() > 400;
    if (_calibrate &&
        clock.playing &&
        p.playback.playing &&
        _now >= _cooldownUntil &&
        _diffs.length >= 4) {
      // How late (or early) the last aligned start really was: start that
      // much earlier (or later) next time.
      _calibrate = false;
      // Only a plausible miss teaches anything (a start that met a track
      // change or a host seek says nothing about the start itself); half
      // the error, so one odd reading cannot throw it off.
      if (diff.abs() < 60) {
        _resumeLatencyMs = (_resumeLatencyMs + diff * 0.5).round().clamp(
          -50,
          150,
        );
      }
    }

    if (_held) {
      // Paused here on purpose: stay so, whatever the room does.
      if (p.playback.playWhenReady) unawaited(s.pause());
      return;
    }
    if (!clock.playing) {
      if (p.playback.playWhenReady) unawaited(s.pause());
      unawaited(s.setRate(1));
      if (diff.abs() > 250 && _now >= _cooldownUntil) {
        unawaited(_seekPaused(expected));
      }
      return;
    }
    if (!p.playback.playWhenReady) unawaited(s.play());
    if (_now < _cooldownUntil || !settled) return;
    switch (decideSync(expectedMs: actual + diff, actualMs: actual)) {
      case SyncSeek():
        unawaited(_realign());
      case SyncNudge(:final rate):
        unawaited(s.setRate(rate));
      case SyncHold():
        unawaited(s.setRate(1));
    }
  }

  /// The host is on another entry. Usually the next one, by a gapless
  /// transition the guest is about to make on its own — then it waits for
  /// it rather than cutting the end of the track off.
  void _followTrack(String key, int expected) {
    final s = _service;
    final queue = s.queue.value;
    final target = queue.indexWhere((t) => t.room?.key == key);
    if (target < 0) {
      unawaited(_locked(_applyQueue));
      return;
    }
    final cur = s.current.value;
    final at = s.currentIndex;
    final left = (cur?.duration?.inMilliseconds ?? 0) - _actualMs();
    // The host moved on to the next entry and the guest is about to, by the
    // same gapless transition: wait for it rather than cut the end off.
    if (at >= 0 &&
        target == at + 1 &&
        left > 0 &&
        left < 1500 &&
        expected < 1500) {
      return;
    }
    // The other way round: the guest crossed into the next entry a moment
    // before the host. Jumping back to the end of the old one would replay
    // it (a third of a second, measured); the host is about to follow.
    final hostTrack = queue[target].duration?.inMilliseconds ?? 0;
    if (at == target + 1 && hostTrack > 0 && hostTrack - expected < 1500) {
      return;
    }
    if (_now < _cooldownUntil) return;
    _cooldownUntil = _now + 1500;
    _diffs.clear();
    _playhead.reset();
    debugOnEvent?.call(
      'switch $at→$target (host at $expected of $hostTrack, mine left $left)',
    );
    unawaited(() async {
      // `skip(1)`: the stream starts with the current track's length.
      final loaded = s.player.stream.duration
          .skip(1)
          .firstWhere((d) => d > Duration.zero)
          .timeout(const Duration(seconds: 8));
      loaded.ignore();
      await s.skipToIndex(target);
      try {
        await loaded;
      } catch (_) {
        // Not loaded: the ticks will try again.
      }
      await _realign();
    }());
  }

  /// Seeks to [ms] and waits until mpv is there. True when it got there.
  Future<bool> _seekTo(int ms) async {
    final done = _service.seekCompletedStream.first.timeout(
      const Duration(seconds: 6),
    );
    // If the seek itself throws, `done` is never awaited: its timeout must
    // not surface as an uncaught error.
    done.ignore();
    try {
      await _service.seek(Duration(milliseconds: ms < 0 ? 0 : ms));
      await done;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The room is paused: just be at its place.
  Future<void> _seekPaused(int ms) async {
    if (_seeking) return;
    _seeking = true;
    _diffs.clear();
    _playhead.reset();
    debugOnEvent?.call('seek (paused) to $ms');
    try {
      await _seekTo(ms);
    } finally {
      _seeking = false;
      _cooldownUntil = _now + 300;
    }
  }

  /// Lands on the room's playhead: pause, seek to where the room *will* be
  /// [_alignLeadMs] from now, wait there with the audio loaded, and start at
  /// the moment the room arrives. A plain seek lands wherever the request to
  /// the host and the decoder happen to finish (measured: 80–200 ms off, either
  /// way); a start from paused takes a short, steady time, which
  /// [_resumeLatencyMs] learns.
  Future<void> _realign() async {
    if (_seeking) return;
    final s = _service;
    final client = _client;
    if (client == null) return;
    _seeking = true;
    _diffs.clear();
    _playhead.reset();
    try {
      // A start that comes too late (the seek outlasted the lead) is tried
      // again from where the room is then, with a longer lead.
      for (var attempt = 0; attempt < 3; attempt++) {
        final e0 = _expectedMs();
        if (e0 == null) return;
        if (!client.clock.playing) {
          await _seekTo(e0);
          return;
        }
        final target = e0 + _alignLeadMs;
        debugOnEvent?.call(
          'align at $target (lead $_alignLeadMs, resume $_resumeLatencyMs)',
        );
        await s.pause();
        if (!await _seekTo(target)) return;
        final e1 = _expectedMs();
        if (e1 == null) return;
        final wait = target - e1 - _resumeLatencyMs;
        if (wait < 0) {
          _alignLeadMs = (_alignLeadMs * 1.5).round().clamp(200, 3000);
          continue;
        }
        if (wait > 0) {
          await Future<void>.delayed(Duration(milliseconds: wait));
        }
        if (!client.clock.playing || _client != client || _held) return;
        await s.play();
        _calibrate = true;
        return;
      }
    } finally {
      _seeking = false;
      _cooldownUntil = _now + 500;
    }
  }

  /// How often the host hears how well this device is aligned, at most.
  static const Duration reportEvery = Duration(seconds: 3);

  void _report(int diff) {
    final now = _now;
    final sync = diff.abs() <= 60
        ? RoomSyncState.inSync
        : RoomSyncState.aligning;
    final st = state;
    if (st != null && (st.sync != sync || now - _lastReport > 1000)) {
      state = st.copyWith(sync: sync);
    }
    if (now - _lastReport < reportEvery.inMilliseconds) return;
    _lastReport = now;
    _client?.reportSync(sync, diff);
  }

  // ── Paused on this device only ───────────────────────────────────────

  /// Pauses this device only (the OS media session's pause: lock screen,
  /// headset, an incoming call), leaving the room playing.
  void holdLocally() {
    if (state?.joined != true) return;
    _held = true;
    state = state?.copyWith(held: true);
    if (_service.player.state.playback.playWhenReady) {
      unawaited(_service.pause());
    }
  }

  /// Ends [holdLocally]: the next tick lands back on the room's playhead.
  /// Returns whether there was a hold.
  bool releaseHold() {
    if (!_held) return false;
    _held = false;
    state = state?.copyWith(held: false);
    _diffs.clear();
    _playhead.reset();
    _cooldownUntil = 0;
    return true;
  }

  // ── What the guest asks of the room ──────────────────────────────────

  RoomPermissions get _perms =>
      state?.permissions ?? RoomPermissions.listenOnly;

  /// Sends [intent] if this guest may; returns whether it did.
  bool send(RoomIntent intent) {
    final client = _client;
    if (client == null || !intent.allowedBy(_perms)) return false;
    client.send(intent);
    return true;
  }

  /// The room's entry key at guest queue [index].
  String? keyAt(int index) {
    final q = _service.queue.value;
    return index >= 0 && index < q.length ? q[index].room?.key : null;
  }

  /// Searches the host's library.
  Future<({List<MediaEntity> songs, List<MediaEntity> albums})> search(
    String query,
  ) async {
    final client = _client;
    if (client == null) {
      return (songs: const <MediaEntity>[], albums: const <MediaEntity>[]);
    }
    final data = await client.request('search', {'q': query});
    List<MediaEntity> read(Object? list) => [
      if (list is List)
        for (final e in list)
          if (e is Map) MediaEntity.fromJson(Map<String, dynamic>.from(e)),
    ];
    final m = data is Map ? data : const {};
    return (songs: read(m['songs']), albums: read(m['albums']));
  }

  /// An album's tracks, from the host's library.
  Future<List<MediaEntity>> albumTracks(String albumId) async {
    final client = _client;
    if (client == null) return const [];
    final data = await client.request('album', {'id': albumId});
    return [
      if (data is List)
        for (final e in data)
          if (e is Map) MediaEntity.fromJson(Map<String, dynamic>.from(e)),
    ];
  }

  /// A room track's lyrics, from the host's server.
  Future<String?> lyrics(String itemId) async {
    final client = _client;
    if (client == null) return null;
    final data = await client.request('lyrics', {'id': itemId});
    return data is String ? data : null;
  }

  // ignore: riverpod_lint/avoid_public_notifier_properties -- fixed per room
  /// The namespace room covers are cached under (see [RoomTrackRef]).
  String get artworkNamespace => _artworkNamespace;

  // Read by `roomBrowseProvider`; the service is a live handle, not a value.
  // ignore: riverpod_lint/avoid_public_notifier_properties -- a live handle
  /// The host's library as a `MusicService` (room mode), while in a room.
  RoomLibraryService? get libraryService => _library;
}
