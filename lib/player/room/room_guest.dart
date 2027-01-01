import 'dart:async';
import 'dart:math' as math;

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
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/services/device_name.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart'
    show EndFileError, MpvCommandException, NetworkWaitPhase, PlayerState;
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

  int _cooldownUntil = 0;
  int _lastReport = 0;

  /// How long after `play` the sound really starts, learnt from the error
  /// measured after each aligned start ([_align]); the start is called
  /// that much early.
  int _resumeLatencyMs = 20;

  /// How far ahead an aligned start aims: enough for the request to the host
  /// and the decoder to be done before the room gets there. Learnt from how
  /// long the last one took.
  int _leadMs = 400;

  /// The lead towards a place already read: nothing is asked of the host.
  static const _readLeadMs = 250;

  /// How far into a track the room may be for this device to open it at its
  /// start: that much is read, or was read ahead, sooner than a place is found.
  static const _fromStartMs = 10000;

  /// The longest lead: past it a slow start is not the network's delay.
  static const _maxLeadMs = 25000;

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
    await ref.read(permissionsProvider.notifier).beforeReaching([
      for (final a in addresses) a.host,
    ]);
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
      device: ref.read(deviceNameProvider).kind,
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
    // In by now: how long the track takes to come is another matter.
    unawaited(_locked(_reload));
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
    mediaId: client.playerUrl(t),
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
    if (at < 0) return _service.playQueue(tracks, play: false);
    // A wait for the old queue ends here: this one takes its place.
    _landing?.call();
    while (_aligning) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      if (!identical(client, _client)) return;
    }
    await _align(
      open: (from) =>
          _service.playQueue(tracks, index: at, play: false, at: from),
    );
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
      // Out of the room meanwhile: the queue is the guest's own again.
      if (_client != client) return;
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
    if (client == null || st == null || !st.joined) return;
    final clock = client.clock;
    final s = _service;
    final p = s.player.state;
    _watchSilence(client, p);
    if (_aligning) return;
    final expected = _expectedMs();
    if (expected == null) return;

    if (clock.current == null) {
      if (p.playback.playWhenReady) unawaited(s.pause());
      return;
    }
    if (clock.current == _refused) {
      _askAgain(client);
      return;
    }
    final mine = s.currentEntry?.room?.key;
    if (mine != clock.current) {
      _followTrack(clock.current!, expected);
      return;
    }
    final actual = _actualMs();
    final raw = expected - actual;
    debugOnTick?.call(raw, p.settings.rate, _aligning);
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
        unawaited(_align());
      }
      return;
    }
    if (!p.playback.playWhenReady) {
      // Far from the room there is nothing to be heard on the way.
      if (raw.abs() <= 400) {
        unawaited(s.play());
      } else if (_now >= _cooldownUntil) {
        unawaited(_align());
      }
      return;
    }
    // While it waits for the host's bytes, a jump would throw away those on
    // their way and ask for others: on a slow network, for ever.
    if (_waitsForBytes(p)) {
      _diffs.clear();
      return;
    }
    if (_now < _cooldownUntil || !settled) return;
    switch (decideSync(expectedMs: actual + diff, actualMs: actual)) {
      case SyncSeek():
        unawaited(_align());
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
    debugOnEvent?.call(
      'switch $at→$target (host at $expected of $hostTrack, mine left $left)',
    );
    unawaited(
      _align(
        open: (from) async {
          await s.skipToIndex(target);
          if (from > Duration.zero) await s.seek(from);
        },
      ),
    );
  }

  static bool _waitsForBytes(PlayerState p) =>
      p.network.buffering || p.network.pausedForCache;

  /// The player is being brought to the room's playhead: [_tick] waits.
  bool _aligning = false;

  /// Ends the wait of [_land].
  void Function()? _landing;

  /// How long a place in a track is waited for. The player mends a broken
  /// connection by itself meanwhile.
  static const _landWithin = Duration(seconds: 45);

  /// Goes to [ms] of the current track, or through [open] to that place of
  /// another, and waits until the player is there with the audio loaded. False
  /// when it does not get there, or when the host has gone elsewhere meanwhile.
  Future<bool> _land(
    RoomClient client,
    int ms, {
    Future<void> Function(Duration from)? open,
  }) async {
    final there = Completer<bool>();
    void end(bool landed) {
      if (!there.isCompleted) there.complete(landed);
    }

    var was = client.clock;
    bool moved(RoomClock now) {
      final before = was;
      was = now;
      return now.current != before.current ||
          (now.positionMs - before.positionAt(now.hostMs)).abs() > 1000;
    }

    void refuse() {
      if (there.isCompleted) return;
      _refuse(was.current);
      end(false);
    }

    _landing = () => end(false);
    final subs = [
      _service.player.stream.error.listen((e) {
        if (e is EndFileError) refuse();
      }),
      _service.seekCompletedStream.listen((_) {
        // The start of the file is said too, when it opens.
        final at = _service.position.inMilliseconds;
        if ((at - ms).abs() < 2000) end(true);
      }),
      client.clocks.listen((now) {
        if (moved(now)) end(false);
      }, onDone: () => end(false)),
    ];
    final limit = Timer(_landWithin, () => end(false));
    try {
      final to = Duration(milliseconds: ms);
      try {
        await (open == null ? _service.seek(to) : open(to));
      } on MpvCommandException {
        // Between two files the player takes no seek: again once it does. With
        // no file at all it never will.
        final until = _now + 2000;
        while (!there.isCompleted) {
          if (_now >= until) refuse();
          await Future<void>.delayed(const Duration(milliseconds: 50));
          try {
            await _service.seek(to);
            break;
          } on MpvCommandException {
            continue;
          }
        }
      }
      final landed = await there.future;
      if (landed) _refused = null;
      return landed;
    } catch (e, s) {
      ErrorReporter.reportOnce(e, s, source: 'room', key: 'guest align');
      return false;
    } finally {
      _landing = null;
      limit.cancel();
      for (final s in subs) {
        await s.cancel();
      }
    }
  }

  // ── A track that does not open ───────────────────────────────────────

  /// How long before the host is first asked again for a track that did not
  /// open. Twice as long after each refusal, up to [_askAtMostEvery].
  @visibleForTesting
  static Duration askAgainAfter = const Duration(seconds: 10);
  static const _askAtMostEvery = Duration(minutes: 1);

  /// The entry that did not open. The player has gone through the rest of the
  /// queue by then, and is left with no file: it is not to be seeked, and
  /// opening it again would ask the host for the whole queue.
  String? _refused;
  Duration _askEvery = Duration.zero;
  int _askAt = 0;

  void _refuse(String? key) {
    final again = _askEvery * 2;
    _askEvery = key != _refused || _askEvery == Duration.zero
        ? askAgainAfter
        : again < _askAtMostEvery
        ? again
        : _askAtMostEvery;
    _refused = key;
    _askAt = _now + _askEvery.inMilliseconds;
  }

  /// Opens the refused track once the host has it: a folder chosen again, a
  /// server that is back. Asked for that track alone.
  void _askAgain(RoomClient client) {
    if (_service.player.state.playback.playWhenReady) {
      unawaited(_service.pause());
    }
    if (_now < _askAt) return;
    final key = _refused;
    _refuse(key);
    final track = client.state.queue.where((t) => t.key == key).firstOrNull;
    if (track == null) return;
    unawaited(
      client.askAudio(track).then((answer) {
        if (answer == null || answer >= 400) return;
        if (!identical(client, _client) || client.clock.current != key) return;
        unawaited(_locked(_reload));
      }),
    );
  }

  /// Whether the player has read as far as the room is, with some to spare.
  bool _hasRead(int ms) =>
      _service.player.state.network.buffer.inMilliseconds > ms + 1000;

  /// Waits for the bytes on their way to reach the room's playhead, for as long
  /// as a new jump would take: they come faster than the music plays.
  Future<void> _readUp(RoomClient client, int tookMs) async {
    final key = client.clock.current;
    final until = _now + tookMs.clamp(2000, _maxLeadMs);
    while (_now < until &&
        client.clock.current == key &&
        !_hasRead(_expectedMs() ?? 0)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  /// Lands on the room's playhead: pause, go to where the room *will* be a lead
  /// from now, wait there with the audio loaded, and start at the moment the
  /// room arrives. A plain seek lands wherever the request to the host and the
  /// decoder happen to finish (measured: 80–200 ms off, either way); a start
  /// from paused takes a short, steady time, which [_resumeLatencyMs] learns.
  ///
  /// With [open] the track is another: it opens at its place, since to open it
  /// at its start and then jump asks the host twice.
  Future<void> _align({Future<void> Function(Duration from)? open}) async {
    final client = _client;
    if (_aligning || client == null) return;
    _aligning = true;
    _diffs.clear();
    _playhead.reset();
    final s = _service;
    final key = client.clock.current;
    // Elsewhere, or not to be followed any more: the ticks see to it.
    bool gone() => !identical(client, _client) || client.clock.current != key;
    var rest = 500;
    // Whether to trust that a place already read is reached at once.
    var trusted = true;
    try {
      // A start that comes too late is tried again from where the room is then.
      for (var attempt = 0; attempt < 4; attempt++) {
        final opening = attempt == 0 ? open : null;
        final now = _expectedMs();
        if (now == null) {
          await opening?.call(Duration.zero);
          return;
        }
        final playing = client.clock.playing;
        final read = trusted && opening == null && _hasRead(now);
        final lead = !playing
            ? 0
            : read
            ? _readLeadMs
            : _leadMs;
        final fromStart = opening != null && now + lead < _fromStartMs;
        final target = fromStart ? 0 : _within(client, now + lead);
        debugOnEvent?.call(
          'align at $target (lead $lead, resume $_resumeLatencyMs)',
        );
        if (playing) await s.pause();
        final began = _now;
        if (!await _land(client, target, open: opening)) {
          // The host is elsewhere: there at once. Else a rest before another
          // try, for a host that does not answer.
          if (_now - began >= _landWithin.inMilliseconds) rest = 3000;
          return;
        }
        final took = _now - began;
        if (!read && !fromStart) {
          _leadMs = ((took * 1.25).round() + 150).clamp(300, _maxLeadMs);
        }
        if (!client.clock.playing || gone()) return;
        final then = _expectedMs();
        if (then == null) return;
        final wait = target - then - _resumeLatencyMs;
        if (wait < 0) {
          if (read) {
            trusted = false;
          } else {
            await _readUp(client, took);
          }
          if (gone()) return;
          continue;
        }
        if (wait > 0) {
          await Future<void>.delayed(Duration(milliseconds: wait));
        }
        if (!client.clock.playing || gone() || _held) return;
        await s.play();
        _calibrate = true;
        return;
      }
    } finally {
      _aligning = false;
      _cooldownUntil = _now + rest;
    }
  }

  /// [ms], kept off the end of the room's track: a seek over it would go to the
  /// next one.
  static int _within(RoomClient client, int ms) {
    final length = client.state.queue
        .where((t) => t.key == client.clock.current)
        .firstOrNull
        ?.durationMs;
    final last = length == null ? ms : math.max(0, length - 1000);
    return ms.clamp(0, math.max(0, last));
  }

  // ── When nothing is heard ────────────────────────────────────────────

  /// How long the room may play with nothing heard here before it is said.
  @visibleForTesting
  static Duration silenceAfter = const Duration(seconds: 10);

  int? _silentSince;
  String? _silentKey;

  /// The entry it was said of: once each.
  String? _saidSilent;

  void _watchSilence(RoomClient client, PlayerState p) {
    final clock = client.clock;
    final key = clock.current;
    final heard = p.playback.playing && !_waitsForBytes(p);
    if (key == null || !clock.playing || _held || heard) {
      _silentSince = null;
      return;
    }
    if (key != _silentKey) _silentSince = null;
    _silentKey = key;
    final since = _silentSince ??= _now;
    // A refusal is known at once; what is only late has some time.
    final early = key != _refused && _now - since < silenceAfter.inMilliseconds;
    if (key == _saidSilent || early) return;
    _saidSilent = key;
    unawaited(_saySilence(client, key));
  }

  /// Tells the user, and the log, why the room's track is not heard: whether
  /// its host answers for it is asked apart from the player.
  Future<void> _saySilence(RoomClient client, String key) async {
    final track = client.state.queue.where((t) => t.key == key).firstOrNull;
    if (track == null) return;
    final answer = await client.askAudio(track);
    if (!ref.mounted || !identical(client, _client)) return;
    if (_silentSince == null || client.clock.current != key) return;
    final network = _service.player.state.network;
    final player = key == _refused
        ? 'could not open it'
        : network.wait.phase == NetworkWaitPhase.waiting
        ? 'waits for the network'
        : 'read ${network.buffer.inSeconds} s';
    ErrorReporter.reportOnce(
      RoomSilence(
        'the host answers ${answer ?? 'nothing'} over ${client.address.kind}, '
        'the player $player',
      ),
      null,
      source: 'room',
      key: 'silence $answer',
    );
    ref
        .read(roomNoticesProvider.notifier)
        .show(
          RoomNotice(
            key == _refused || (answer ?? 0) >= 400
                ? RoomNoticeKind.trackRefused
                : RoomNoticeKind.trackLate,
            roomName: client.state.name,
          ),
        );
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

/// The room plays and nothing is heard on this device. It names no track and
/// no address.
class RoomSilence implements Exception {
  const RoomSilence(this.message);
  final String message;

  @override
  String toString() => 'RoomSilence: $message';
}
