import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/composite_tag_codec.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/growing_wait.dart';
import 'package:flumael/infrastructure/room/room_audio.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_discovery.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/room/room_library_host.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/room_server.dart';
import 'package:flumael/infrastructure/room/room_sync.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_service.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/offline_art_service.dart';
import 'package:flumael/player/audio/services/queued_servers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_pictures.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/services/device_name.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'room_host.g.dart';

/// This device's key, loaded (or made) once per run.
@Riverpod(keepAlive: true)
Future<RoomIdentity> roomIdentity(Ref ref) => RoomIdentity.load();

/// A room this device hosts, as its screen shows it.
@immutable
class RoomHostState {
  final String name;
  final RoomVisibility visibility;
  final String code;
  final int port;

  /// Where guests can reach this device (LAN first), for the invite.
  final List<String> addresses;
  final bool askBeforeJoin;
  final bool rememberedComeIn;

  /// What someone let in from now on may do (starts from the setting).
  final RoomPermissions joinPermissions;

  /// The host, then the guests in the order they came.
  final List<RoomMember> members;

  /// Devices waiting at the door, oldest first.
  final List<RoomJoinRequest> requests;

  /// Queue entry key → member id of whoever added it.
  final Map<String, String> addedBy;

  const RoomHostState({
    required this.name,
    required this.visibility,
    required this.code,
    required this.port,
    required this.addresses,
    required this.askBeforeJoin,
    required this.rememberedComeIn,
    required this.joinPermissions,
    required this.members,
    this.requests = const [],
    this.addedBy = const {},
  });

  List<RoomMember> get guests => [
    for (final m in members)
      if (!m.isHost) m,
  ];

  /// The invite link: every address, the port, the code when the room needs
  /// it, and this device's id, so that nobody else can answer at the address.
  String get inviteLink => RoomAddress.inviteLink(
    addresses,
    port,
    code: visibility == RoomVisibility.codeOnly ? code : null,
    hostId: members.firstWhere((m) => m.isHost).id,
  );

  RoomHostState copyWith({
    String? name,
    RoomVisibility? visibility,
    List<String>? addresses,
    bool? askBeforeJoin,
    bool? rememberedComeIn,
    RoomPermissions? joinPermissions,
    List<RoomMember>? members,
    List<RoomJoinRequest>? requests,
    Map<String, String>? addedBy,
  }) => RoomHostState(
    name: name ?? this.name,
    visibility: visibility ?? this.visibility,
    code: code,
    port: port,
    addresses: addresses ?? this.addresses,
    askBeforeJoin: askBeforeJoin ?? this.askBeforeJoin,
    rememberedComeIn: rememberedComeIn ?? this.rememberedComeIn,
    joinPermissions: joinPermissions ?? this.joinPermissions,
    members: members ?? this.members,
    requests: requests ?? this.requests,
    addedBy: addedBy ?? this.addedBy,
  );
}

/// The room this device hosts — null while it hosts none.
///
/// The host plays as it always does; this mirrors its queue and playhead
/// to the guests ([RoomServer]) and carries out what they ask
/// ([RoomHostDelegate.onIntent]) through the [PlayerController], exactly as
/// if the host had pressed the button. Nothing here ever plays audio.
@Riverpod(keepAlive: true)
class RoomHost extends _$RoomHost {
  RoomServer? _server;
  final RoomAdvertiser _advertiser = RoomAdvertiser();
  final List<StreamSubscription<Object?>> _subs = [];
  StreamSubscription<Object?>? _networkSub;
  Timer? _clockTimer;
  Timer? _clockRetry;

  /// The one client the audio proxy relays Plex / Jellyfin through, closed
  /// with the room: every guest seek is a request, and a client of its own
  /// for each would never be closed.
  HttpClient? _relay;
  final Map<String, Completer<RoomAdmission>> _waiting = {};

  /// Strangers turned away: they wait before they can ask again, and longer
  /// each time.
  final _declined = GrowingWait(
    first: const Duration(seconds: 30),
    longest: const Duration(minutes: 10),
  );

  /// Entities guests were shown (search results, album tracks), so adding
  /// one needs no lookup: item id → entity. Bounded, oldest out first.
  final Map<String, MediaEntity> _offered = {};

  /// Room mode: guests browsing this device's library ([RoomLibraryOps]).
  late final RoomLibraryHost _library = RoomLibraryHost(
    service: () => ref.read(ownMusicServiceProvider),
    share: () => ref.read(roomSettingsControllerProvider).libraryShare,
    remember: _remember,
    expose: _expose,
    libraryName: () => ref.read(ownMusicServiceProvider).name,
  );

  /// The last position mpv reported, and when (on the room's clock).
  Duration _lastPosition = Duration.zero;
  int _lastPositionAt = 0;

  /// The playhead the guests are sent, with the event jitter filtered out
  /// (see [PlayheadEstimator]).
  final PlayheadEstimator _playhead = PlayheadEstimator();

  /// When the current track last changed (room clock), or null once the
  /// new track's playhead is known.
  int? _trackChangedAt;

  @override
  RoomHostState? build() {
    ref.onDispose(() => unawaited(_shutdown()));
    return null;
  }

  PlaybackService get _service => ref.read(playbackServiceProvider);

  /// The most tracks one add request puts in the queue.
  static const maxAddIds = 200;

  /// The opening in progress. A second [start] joins it: two would bind two
  /// servers and keep one.
  Future<void>? _opening;

  /// Goes up when the room closes: an opening from before stops.
  int _closings = 0;

  @visibleForTesting
  static Future<List<String>> Function() readAddresses = roomHostAddresses;

  /// Opens a room called [name] with the settings' defaults.
  Future<void> start({required String name}) {
    if (state != null) return Future.value();
    final running = _opening;
    if (running != null) return running;
    late final Future<void> opening;
    opening = _open(name).whenComplete(() {
      if (identical(_opening, opening)) _opening = null;
    });
    return _opening = opening;
  }

  Future<void> _open(String name) async {
    final closings = _closings;
    bool gone() => !ref.mounted || closings != _closings;
    final identity = await ref.read(roomIdentityProvider.future);
    if (gone()) return;
    final settings = ref.read(roomSettingsControllerProvider);
    final code = newRoomCode();
    final pictures = ref.read(roomPicturesProvider);
    final hostMember = RoomMember(
      id: identity.id,
      name: settings.displayName,
      color: settings.color,
      device: ref.read(deviceNameProvider).kind,
      isHost: true,
      permissions: RoomPermissions.all,
      // Like the name: guests see it whatever friends are shown.
      avatarKey: pictures.myKey(),
    );
    final server = RoomServer(
      identity: identity,
      delegate: _Delegate(this),
      host: hostMember,
      name: name,
      code: code,
      visibility: settings.visibility,
      readAvatar: pictures.read,
      ownsAvatar: (id, key) =>
          ref.read(friendsControllerProvider).data.friend(id)?.avatarKey == key,
      keepAvatar: pictures.keep,
      isBlocked: (id) => ref.read(friendsControllerProvider).data.isBlocked(id),
    );
    server.setRoom(library: settings.libraryShare);
    await server.start();
    if (gone()) return server.close();
    _server = server;
    // Everyone hears the same speed. Kept, for the way out has no `ref`.
    final player = _heldSpeed = _service;
    unawaited(_holdSpeed(player, true));
    state = RoomHostState(
      name: name,
      visibility: settings.visibility,
      code: code,
      port: server.port,
      addresses: const [],
      askBeforeJoin: settings.askBeforeJoin,
      rememberedComeIn: settings.rememberedComeIn,
      joinPermissions: settings.defaultPermissions,
      members: [hostMember],
    );
    Future<void> address() async {
      final a = await readAddresses();
      if (!gone() && state != null) state = state!.copyWith(addresses: a);
    }

    unawaited(address());
    // The invite holds the addresses, which change with the network.
    _networkSub = ref
        .read(deviceNetworkProvider)
        .connections
        .listen((_) => unawaited(address()), onError: (Object _) {});
    Future<void> advertise() async {
      final may = await ref
          .read(permissionsProvider.notifier)
          .ask(SystemPermission.localNetwork);
      // The name as it is by now.
      if (gone() || !may.allowed) return;
      await _advertiser.start(
        name: state?.name ?? name,
        port: server.port,
        hostId: identity.id,
      );
    }

    unawaited(advertise());
    _follow();
    // A picture picked or removed mid-room reaches the guests at once.
    _subs.add(
      pictures.myKeyChanges.listen((_) {
        final server = _server;
        final host = server?.state.host;
        if (server == null || host == null) return;
        final key = pictures.myKey();
        if (key == host.avatarKey) return;
        server.setRoom(
          host: host.copyWith(avatarKey: key, clearAvatar: key == null),
        );
        _membersChanged();
      }),
    );
    // A sharing setting changed mid-room reaches the guests at once (and
    // what was cached under the old one is dropped).
    _subs.add(
      _settingsChanges().listen((share) {
        _library.clear();
        _server?.setRoom(library: share);
      }),
    );
  }

  Stream<RoomLibraryShare> _settingsChanges() {
    final c = StreamController<RoomLibraryShare>();
    final sub = ref.listen(
      roomSettingsControllerProvider.select((s) => s.libraryShare),
      (_, next) => c.add(next),
    );
    c.onCancel = sub.close;
    return c.stream;
  }

  /// Closes the room; every guest is told it ended.
  Future<void> end() async {
    await _shutdown();
    state = null;
  }

  /// The player whose speed is held at 1 while the room is open.
  PlaybackService? _heldSpeed;

  static Future<void> _holdSpeed(PlaybackService player, bool on) async {
    try {
      await player.holdNormalSpeed(on);
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'room', context: 'room speed');
    }
  }

  Future<void> _shutdown() async {
    if (_heldSpeed case final player?) {
      _heldSpeed = null;
      unawaited(_holdSpeed(player, false));
    }
    _closings++;
    _opening = null;
    _clockTimer?.cancel();
    _clockTimer = null;
    _clockRetry?.cancel();
    _clockRetry = null;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    // Not waited for: `connections` ends only at the network's next change.
    unawaited(_networkSub?.cancel().catchError((Object _) {}));
    _networkSub = null;
    for (final c in _waiting.values) {
      if (!c.isCompleted) c.complete(const RoomTurnAway(RoomRejection.ended));
    }
    _waiting.clear();
    _declined.clear();
    await _advertiser.stop();
    final server = _server;
    _server = null;
    await server?.close();
    _relay?.close(force: true);
    _relay = null;
    _offered.clear();
    _library.clear();
  }

  // ── Mirroring the player ─────────────────────────────────────────────

  void _follow() {
    final s = _service;
    _subs
      ..add(s.queue.stream.listen((_) => _publishQueue()))
      ..add(
        s.positionStream.listen((p) {
          _lastPosition = p;
          _lastPositionAt = _server?.nowMs ?? 0;
          final st = s.player.state;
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
      )
      ..add(
        s.seekCompletedStream.listen((_) {
          _playhead.reset();
          _publishClock();
        }),
      )
      ..add(
        s.current.stream.listen((_) {
          // A new track: mpv goes on reporting the old one's position for a
          // moment, and the new one starts when it has loaded, not now
          // (measured: ~300 ms later over HTTP). Saying "playing from 0"
          // at once would put the guests that far ahead, so the clock waits
          // for the new track's first real positions (see [_publishClock]).
          _playhead.reset();
          _lastPosition = Duration.zero;
          _lastPositionAt = _server?.nowMs ?? 0;
          _trackChangedAt = _server?.nowMs ?? 0;
        }),
      )
      ..add(
        s.snapshot.stream
            .map((x) => (x.playing, x.processing, x.speed, x.queueIndex))
            .distinct()
            .listen((_) => _publishClock()),
      );
    _lastPosition = s.player.state.playback.position;
    _lastPositionAt = _server?.nowMs ?? 0;
    _publishQueue();
    _publishClock();
    // A heartbeat, so a guest that missed a frame (or joined between two)
    // is never far behind.
    _clockTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _publishClock(),
    );
  }

  /// The room queue entry key of each queue entry: a hash of its media id
  /// (which may carry the server token — never sent as it is) plus which
  /// occurrence of it this is, for the same track queued twice.
  ///
  /// Worked out once per list: the clock asks at every beat, and the player
  /// makes a new list for every change of its queue.
  static List<String> entryKeys(List<PlayableTrack> queue) =>
      _entryKeys[queue] ??= _hashEntries(queue);

  static final Expando<List<String>> _entryKeys = Expando();

  static List<String> _hashEntries(List<PlayableTrack> queue) {
    final seen = <String, int>{};
    return List.unmodifiable([
      for (final t in queue)
        () {
          final h = crypto.sha1
              .convert(utf8.encode(t.id))
              .toString()
              .substring(0, 12);
          final n = seen[h] = (seen[h] ?? -1) + 1;
          return n == 0 ? h : '$h-$n';
        }(),
    ]);
  }

  List<RoomTrack> _roomQueue() {
    final queue = _service.queue.value;
    final keys = entryKeys(queue);
    final addedBy = state?.addedBy ?? const {};
    return [
      for (var i = 0; i < queue.length; i++)
        RoomTrack(
          key: keys[i],
          itemId: queue[i].itemId,
          title: queue[i].title,
          artist: queue[i].artist,
          album: queue[i].album,
          albumId: queue[i].track.albumId,
          artistId: queue[i].track.artistId,
          durationMs: queue[i].duration?.inMilliseconds,
          addedBy: addedBy[keys[i]],
        ),
    ];
  }

  void _publishQueue() {
    final server = _server;
    if (server == null) return;
    server.setRoom(queue: _roomQueue());
  }

  void _publishClock() {
    final server = _server;
    if (server == null) return;
    final s = _service;
    final snap = s.snapshot.value;
    final queue = s.queue.value;
    final cur = s.current.value;
    String? key;
    if (cur != null) {
      final i = s.currentIndex;
      if (i >= 0) key = entryKeys(queue)[i];
    }
    final now = server.nowMs;
    // Just after a track change the playhead is unknown: send nothing (the
    // guests are making the same gapless step and wait for it) until the
    // new track reports a few real positions, or 1.5 s have passed.
    final changed = _trackChangedAt;
    if (changed != null) {
      if (_playhead.samples < 3 && now - changed < 1500) {
        // One retry chain at a time, whatever heartbeats and snapshot
        // changes come in the window.
        if (_clockRetry?.isActive != true) {
          _clockRetry = Timer(const Duration(milliseconds: 60), () {
            _clockRetry = null;
            _publishClock();
          });
        }
        return;
      }
      _trackChangedAt = null;
    }
    // Buffering counts as stopped: the guests wait for the host instead of
    // running ahead of a playhead that is not moving.
    final playing = snap.playing && snap.processing == PlaybackProcessing.ready;
    var pos = _lastPosition.inMilliseconds;
    if (playing) {
      final estimate = _playhead.positionAt(now);
      if (estimate != null && _playhead.samples >= 5) {
        pos = estimate;
      } else {
        final since = now - _lastPositionAt;
        if (since > 0 && since < 500) pos += (since * snap.speed).round();
      }
    }
    server.publishClock(
      RoomClock(
        current: key,
        positionMs: pos,
        hostMs: now,
        playing: playing,
        rate: snap.speed,
      ),
    );
  }

  // ── The host's controls ──────────────────────────────────────────────

  void rename(String name) {
    final clean = name.trim();
    final st = state;
    if (clean.isEmpty || st == null) return;
    state = st.copyWith(name: clean);
    _server?.setRoom(name: clean);
    final id = _server?.identity.id;
    final port = _server?.port;
    if (id != null && port != null) {
      unawaited(_advertiser.start(name: clean, port: port, hostId: id));
    }
  }

  // What is chosen here is what the next room starts from.
  RoomSettingsController get _settings =>
      ref.read(roomSettingsControllerProvider.notifier);

  void setVisibility(RoomVisibility v) {
    final st = state;
    if (st == null) return;
    state = st.copyWith(visibility: v);
    _server?.setRoom(visibility: v);
    unawaited(_settings.setVisibility(v));
  }

  void setAskBeforeJoin(bool v) {
    if (state == null) return;
    state = state!.copyWith(askBeforeJoin: v);
    unawaited(_settings.setAskBeforeJoin(v));
  }

  void setRememberedComeIn(bool v) {
    if (state == null) return;
    state = state!.copyWith(rememberedComeIn: v);
    unawaited(_settings.setRememberedComeIn(v));
  }

  void setJoinPermissions(RoomPermissions p) {
    if (state == null) return;
    state = state!.copyWith(joinPermissions: p);
    unawaited(_settings.setDefaultPermissions(p));
  }

  void setPermissions(String memberId, RoomPermissions p) {
    _server?.setPermissions(memberId, p);
    // A remembered device keeps what it was last given.
    final settings = ref.read(roomSettingsControllerProvider);
    final known = settings.rememberedDevice(memberId);
    if (known != null) {
      unawaited(
        ref
            .read(roomSettingsControllerProvider.notifier)
            .remember(
              RememberedDevice(
                id: known.id,
                name: known.name,
                color: known.color,
                permissions: p,
              ),
            ),
      );
    }
  }

  Future<void> kick(String memberId) async {
    ref.read(friendsControllerProvider.notifier).forgetLetIn(memberId);
    await _server?.kick(memberId);
  }

  /// Answers the request of [requestId]: in with [permissions], or not.
  /// [remember] lets the device in without asking next time.
  void decide(
    String requestId, {
    required bool admit,
    RoomPermissions permissions = RoomPermissions.listenOnly,
    bool remember = false,
  }) {
    final st = state;
    if (st == null) return;
    final request = st.requests.where((r) => r.id == requestId).firstOrNull;
    state = st.copyWith(
      requests: [
        for (final r in st.requests)
          if (r.id != requestId) r,
      ],
    );
    final c = _waiting.remove(requestId);
    if (c == null || c.isCompleted) return;
    if (!admit) {
      _declined.grow(requestId);
      // Another key costs nothing, another address does.
      if (request != null) _declined.grow(request.address);
      c.complete(const RoomTurnAway(RoomRejection.declined));
      return;
    }
    if (remember && request != null) {
      unawaited(
        ref
            .read(roomSettingsControllerProvider.notifier)
            .remember(
              RememberedDevice(
                id: request.id,
                name: request.name,
                color: request.color,
                permissions: permissions,
              ),
            ),
      );
    }
    c.complete(RoomAdmit(permissions));
  }

  // ── Delegate ─────────────────────────────────────────────────────────

  Future<RoomAdmission> _admit(RoomJoinRequest request) {
    final st = state;
    if (st == null) {
      return Future.value(const RoomTurnAway(RoomRejection.ended));
    }
    // A friend this device said yes to (or lets join without asking).
    if (ref.read(friendsControllerProvider.notifier).admitsToRoom(request.id)) {
      final known = ref
          .read(roomSettingsControllerProvider)
          .rememberedDevice(request.id);
      return Future.value(RoomAdmit(known?.permissions ?? st.joinPermissions));
    }
    final known = ref
        .read(roomSettingsControllerProvider)
        .rememberedDevice(request.id);
    if (known != null && st.rememberedComeIn) {
      return Future.value(RoomAdmit(known.permissions));
    }
    if (!st.askBeforeJoin) {
      return Future.value(RoomAdmit(st.joinPermissions));
    }
    if (_declined.holds(request.id) || _declined.holds(request.address)) {
      return Future.value(const RoomTurnAway(RoomRejection.declined));
    }
    final c = Completer<RoomAdmission>();
    _waiting[request.id]?.complete(const RoomTurnAway(RoomRejection.declined));
    _waiting[request.id] = c;
    state = st.copyWith(
      requests: [
        for (final r in st.requests)
          if (r.id != request.id) r,
        request,
      ],
    );
    unawaited(
      request.withdrawn.then((_) {
        if (_waiting[request.id] != c) return;
        _waiting.remove(request.id);
        final now = state;
        if (now == null) return;
        state = now.copyWith(
          requests: [
            for (final r in now.requests)
              if (r.id != request.id) r,
          ],
        );
      }),
    );
    return c.future;
  }

  void _membersChanged() {
    final server = _server;
    final st = state;
    if (server == null || st == null) return;
    final present = {for (final m in server.state.members) m.id};
    for (final m in st.members) {
      if (!present.contains(m.id)) _library.forget(m.id);
    }
    state = st.copyWith(members: server.state.members);
  }

  /// Intents run one at a time, in the order they came: each reads the queue's
  /// indices, awaits mpv, and changes them. Two at once (a guest's add while
  /// another removes) would compute against each other's half-done work and
  /// move or remove the wrong entries.
  Future<void> _intentLock = Future.value();

  Future<void> _intent(String memberId, RoomIntent intent) {
    final next = _intentLock.then((_) => _runIntent(memberId, intent));
    _intentLock = next;
    return next;
  }

  Future<void> _runIntent(String memberId, RoomIntent intent) async {
    // The room may have closed while it waited its turn.
    if (!ref.mounted) return;
    if (state == null) return;
    final c = ref.read(playerControllerProvider.notifier);
    final queue = _service.queue.value;
    final keys = entryKeys(queue);
    int indexOf(String key) => keys.indexOf(key);
    try {
      switch (intent) {
        case RoomPlay():
          c.play();
        case RoomPause():
          c.pause();
        case RoomSeek(:final ms):
          c.seek(Duration(milliseconds: ms < 0 ? 0 : ms));
        case RoomNext():
          c.skipToNext();
        case RoomPrevious():
          c.skipToPrevious();
        case RoomJump(:final key):
          final i = indexOf(key);
          if (i >= 0) c.skipToQueueItem(i);
        case RoomMove(:final key, :final to):
          final from = indexOf(key);
          if (from < 0 || to < 0 || to >= queue.length || from == to) return;
          // `to` is where it ends up; mpv wants the index before removal.
          await c.moveQueueItem(from, to > from ? to + 1 : to);
        case RoomRemove(:final key):
          final i = indexOf(key);
          if (i >= 0) await c.removeQueueItem(i);
        case RoomClearUpcoming():
          await c.clearUpcoming();
        case RoomShuffle(:final on):
          c.setShuffle(on);
        case RoomCycleRepeat():
          c.cycleRepeatMode();
        // What makes the host's server look something up is within the rate.
        case RoomAdd() || RoomAddNext() || RoomPlayNow()
            when !_library.take(memberId):
          return;
        case RoomAdd(:final itemIds):
          await _add(memberId, itemIds);
        case RoomAddNext(:final itemIds):
          await _add(memberId, itemIds, next: true);
        case RoomPlayNow(:final itemIds):
          await _add(memberId, itemIds, next: true, now: true);
      }
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'room', context: 'intent $intent');
    }
  }

  /// Puts the host's tracks [itemIds] into the queue for [memberId]: at the
  /// end, or right after the one playing ([next]) — and then plays the
  /// first of them ([now]). Never replaces the queue.
  Future<void> _add(
    String memberId,
    List<String> itemIds, {
    bool next = false,
    bool now = false,
  }) async {
    final service = ref.read(ownMusicServiceProvider);
    // A request is a page of a list at most: past [maxAddIds] it is not a
    // person adding tracks, and each unknown id costs the host's server a
    // lookup.
    final ids = itemIds.where(isPlainItemId).take(maxAddIds).toList();
    if (ids.isEmpty) return;
    final found = List<MediaEntity?>.filled(ids.length, null);
    var cursor = 0;
    Future<void> worker() async {
      while (cursor < ids.length) {
        final i = cursor++;
        try {
          found[i] = _offered[ids[i]] ?? await service.getItem(ids[i]);
        } catch (_) {
          // Not found or the server failed: that one is left out.
        }
      }
    }

    await Future.wait([for (var w = 0; w < 4 && w < ids.length; w++) worker()]);
    final entities = [
      for (final e in found)
        if (e != null && e.type == MediaItemType.song) e,
    ];
    if (entities.isEmpty) return;
    _remember(entities);
    final c = ref.read(playerControllerProvider.notifier);
    final before = _service.queue.value;
    final at = _service.currentIndex;
    // Where the new entries land: the end, or just after the current one.
    final int from;
    if (before.isEmpty) {
      from = 0;
      await c.playAlbum(entities);
    } else if (next && at >= 0) {
      from = at + 1;
      await c.playAllNext(entities);
    } else {
      from = before.length;
      await c.addAllToQueue(entities);
    }
    final queue = _service.queue.value;
    final keys = entryKeys(queue);
    final st = state;
    if (st == null) return;
    // Entries that left the queue are dropped, or the map would grow with
    // every track a guest ever added.
    final live = keys.toSet();
    final added = {
      for (final e in st.addedBy.entries)
        if (live.contains(e.key)) e.key: e.value,
    };
    for (var i = from; i < from + entities.length && i < keys.length; i++) {
      added[keys[i]] = memberId;
    }
    state = st.copyWith(addedBy: added);
    _publishQueue();
    if (now && before.isNotEmpty && from < queue.length) {
      c.skipToQueueItem(from);
    }
  }

  void _remember(Iterable<MediaEntity> entities) {
    final list = entities.toList();
    for (final e in list) {
      _offered.remove(e.id);
      _offered[e.id] = e;
    }
    while (_offered.length > 1000) {
      _offered.remove(_offered.keys.first);
    }
    // What a guest was shown it may stream (and nothing else: `/stream`
    // serves only the queue's tracks and these).
    _server?.exposeAudio([for (final e in list) e.id]);
    _expose(list);
  }

  /// Lets guests fetch the covers of [entities]: their own, their album's
  /// and artist's, and a composite cover's sources.
  void _expose(Iterable<MediaEntity> entities) {
    final server = _server;
    if (server == null) return;
    server.exposeArt([
      for (final e in entities) ...[
        e.id,
        ?e.albumId,
        ?e.artistId,
        if (CompositeTagCodec.isCompositeTag(e.imageTag))
          ...switch (CompositeTagCodec.parse(e.imageTag!, serverId: '')) {
            CompositeArtworkRef(:final sourceItemIds) => sourceItemIds,
            _ => const <String>[],
          },
      ],
    ]);
  }

  bool _shown(String itemId) =>
      _offered.containsKey(itemId) ||
      _service.queue.value.any((t) => t.itemId == itemId);

  Future<Object?> _request(
    String memberId,
    String op,
    Map<String, dynamic> args,
  ) async {
    if (RoomLibraryHost.handles(op)) {
      return _library.handle(memberId, op, args);
    }
    // The requests of the add sheet, under the same rules as the library's: a
    // guest who may neither browse nor add asks only for the words of what it
    // was shown.
    if (!_library.take(memberId)) {
      throw const RoomRequestRefused(RoomRequestError.busy);
    }
    final id = args['id'];
    final allowed =
        ref.read(roomSettingsControllerProvider).libraryShare.browse ||
        (_server?.permissionsOf(memberId)?.add ?? false) ||
        (op == 'lyrics' && id is String && _shown(id));
    if (!allowed) throw const RoomRequestRefused(RoomRequestError.denied);
    if (id is String && !isPlainItemId(id)) throw ArgumentError('bad id');
    final service = ref.read(ownMusicServiceProvider);
    switch (op) {
      case 'search':
        final q = (args['q'] as String? ?? '').trim();
        if (q.isEmpty) return const {};
        final results = await service.search(q);
        final songs = results.songs.take(40).toList();
        final albums = results.albums.take(20).toList();
        _remember(songs);
        _expose(albums);
        return {
          'songs': [for (final e in songs) e.toJson()],
          'albums': [for (final e in albums) e.toJson()],
        };
      case 'album':
        final id = args['id'] as String?;
        if (id == null) return const [];
        final tracks = await service.getAlbumTracks(id);
        _remember(tracks);
        return [for (final e in tracks) e.toJson()];
      case 'lyrics':
        final id = args['id'] as String?;
        if (id == null) return null;
        return _serviceOf(_queued(id))?.getLyrics(id);
    }
    throw ArgumentError('unknown request $op');
  }

  /// The queue entry of [itemId]. The queue outlives a switch of server, and
  /// two servers can have the same id: the one playing first, then what is
  /// still to play. For a [cover] the id can be the album's.
  PlayableTrack? _queued(String itemId, {bool cover = false}) {
    final queue = _service.queue.value;
    final at = _service.currentIndex;
    bool named(PlayableTrack t) =>
        t.itemId == itemId || (cover && t.track.albumId == itemId);
    return queue.skip(at < 0 ? 0 : at).where(named).firstOrNull ??
        queue.where(named).firstOrNull;
  }

  /// The service that knows [itemId]: its own server's when it is queued,
  /// else the one in use.
  MusicService? _serviceOf(PlayableTrack? track) => track == null
      ? ref.read(ownMusicServiceProvider)
      : ref.read(queuedServersProvider).serviceFor(track);

  Future<RoomAudio?> _openAudio(String itemId) async {
    final track = _queued(itemId);
    final own = track?.isFromOwnServer(ref.read(ownServerIdProvider)) ?? true;
    if (own) {
      final downloads = ref.read(downloadServiceProvider.notifier);
      if (await downloads.isDownloaded(itemId)) {
        return FileRoomAudio(await downloads.getLocalPath(itemId));
      }
    } else if (track!.playbackSource == offlineSource &&
        await File(track.mediaId).exists()) {
      // The downloads above are those of the server in use.
      return FileRoomAudio(track.mediaId);
    }
    final service = _serviceOf(track);
    if (service == null) return null;
    if (service case final IndexedLibrary indexed) {
      return switch (await indexed.originalFile(itemId)) {
        LocalTrackFile(:final path) => FileRoomAudio(path),
        SmbTrackFile(:final withPool, :final path) => SmbRoomAudio(
          withPool,
          path,
        ),
      };
    }
    // Plex / Jellyfin: the original file, never a transcode — every guest
    // hears the same master. The queue entry's stream key saves Plex a
    // lookup.
    final entity = track?.track ?? _offered[itemId];
    final url = await service.getStreamUrl(
      itemId,
      streamKey: entity?.streamKey,
    );
    if (!url.startsWith('http')) return null;
    final Object server = service;
    return HttpRoomAudio(
      Uri.parse(server is StreamingServer ? await server.openable(url) : url),
      client: _relay ??= HttpRoomAudio.newClient(),
    );
  }

  Future<Uint8List?> _artwork(String itemId, String? albumId) async {
    final track = _queued(itemId, cover: true);
    final serverId = track?.serverId ?? ref.read(ownServerIdProvider);
    final service = _serviceOf(track);
    if (serverId == null || service == null) return null;
    final path = await ArtworkCacheService.getOrFetch(
      service: service,
      serverId: serverId,
      itemId: albumId ?? itemId,
      albumId: albumId,
    );
    if (path == null) return null;
    try {
      return await File(path).readAsBytes();
    } catch (_) {
      return null;
    }
  }
}

class _Delegate implements RoomHostDelegate {
  _Delegate(this._host);
  final RoomHost _host;

  @override
  Future<RoomAdmission> admit(RoomJoinRequest request) => _host._admit(request);

  @override
  void onIntent(String memberId, RoomIntent intent) =>
      unawaited(_host._intent(memberId, intent));

  @override
  Future<Object?> onRequest(
    String memberId,
    String op,
    Map<String, dynamic> args,
  ) => _host._request(memberId, op, args);

  @override
  Future<RoomAudio?> openAudio(String itemId) => _host._openAudio(itemId);

  @override
  Future<Uint8List?> artwork(String itemId, String? albumId) =>
      _host._artwork(itemId, albumId);

  @override
  void onMembersChanged() => _host._membersChanged();
}
