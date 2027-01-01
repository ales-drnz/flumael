import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/friends/friend_discovery.dart';
import 'package:flumael/infrastructure/friends/friend_node.dart';
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/growing_wait.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/infrastructure/room/wire_values.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/playback_reporter.dart'
    show LapWatch;
import 'package:flumael/player/friends/friend_pictures.dart';
import 'package:flumael/player/friends/sharing_rules.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/device_name.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/services/permissions/permission_backend.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'friend_requests.dart';
part 'friends_controller.g.dart';
part 'friends_state.dart';

/// Where friends, requests and the shared histories are kept: one JSON
/// file in the app's support directory (not per server — friends are
/// people, not libraries).
@Riverpod(keepAlive: true)
Future<File> friendsStoreFile(Ref ref) async {
  final dir = await getApplicationSupportDirectory();
  return File('${dir.path}/friends.json');
}

/// Friends: who they are, whether they are around, what they are playing
/// and played, and listening with them.
///
/// Every device runs a [FriendNode]; friends' devices connect to it
/// directly, prove their keys, and push their status as it changes. Links
/// are tried from both sides (each keeps trying the friends it cannot
/// reach, less and less often), so whichever device can reach the other makes the
/// connection. Nothing goes through a server, so a friend who is offline
/// is seen as they were last time — their history is a copy.
@Riverpod(keepAlive: true)
class FriendsController extends _$FriendsController {
  FriendNode? _node;

  /// Goes up with every start and stop of the node: a start from before
  /// stops at its next step.
  int _turn = 0;

  /// The last node's stop, which frees its port for the next one.
  Future<void> _nodeStopped = Future.value();
  String _myId = '';

  /// The port this device's node listens on (0 while offline).
  @visibleForTesting
  int get nodePort => _node?.port ?? 0;
  FriendDiscovery? _discovery;

  /// The pages in sight that show who is near.
  int _lookers = 0;
  StreamSubscription<Object?>? _peopleSub;
  StreamSubscription<Object?>? _networkSub;

  /// The friends out of reach, tried less and less often: at once again when
  /// they show up on the network, or when this device is back on one.
  final _away = GrowingWait(
    first: const Duration(seconds: 15),
    longest: const Duration(minutes: 10),
  );

  /// Strangers whose request was declined, and their addresses, since another
  /// key costs nothing: they wait before asking again.
  final _declined = GrowingWait(
    first: const Duration(seconds: 30),
    longest: const Duration(minutes: 30),
  );

  /// Friends told no to listening together: they wait before asking again.
  final _declinedAsks = GrowingWait(
    first: const Duration(seconds: 30),
    longest: const Duration(minutes: 30),
  );

  FriendStore? _store;
  final Map<String, FriendLink> _links = {};
  final Map<String, FriendLink> _strangers = {};
  final Set<String> _connecting = {};
  final List<StreamSubscription<Object?>> _subs = [];
  Timer? _reach;
  Timer? _heartbeat;
  Timer? _statusDebounce;
  Timer? _saveDebounce;

  /// The data [_store] has not been given yet.
  FriendData? _unsaved;

  late final FriendPictures _pictures = FriendPictures(
    data: () => state.data,
    isMounted: () => ref.mounted,
    artworkOf: (t) =>
        t.track.toArtworkRef(t.sourceServerId(ref.read(ownServerIdProvider))),
    readArtwork: (art) => readArtworkBytes(ref.container, art),
    sharedCovers: _coverKeysFor,
    saveMyAvatarKey: (key) {
      _save(state.data.copyWith(myAvatarKey: key, clearMyAvatar: key == null));
      _sendStatusToAll();
    },
  );

  // Pictures live outside the state on purpose: an arrival is an event for
  // the one cover or avatar showing it, not a change every friends watcher
  // rebuilds on. Carries cover and avatar keys alike.
  // ignore: riverpod_lint/avoid_public_notifier_properties -- an event stream
  Stream<String> get coverChanges => _pictures.changes;

  /// The most covers asked for at once from one friend's history: what the
  /// pages show (the newest listens), not the whole 500.
  static const int historyCoversAsked = 40;

  /// Friends just told "yes" to (a join ask): admitted to the room without
  /// a second question, for a couple of minutes.
  final Map<String, DateTime> _preAdmitted = {};
  final Map<String, Completer<Map<String, dynamic>?>> _joinReplies = {};

  /// How long a friend who asked to listen together waits for the answer, and
  /// so how long the question stands.
  @visibleForTesting
  static Duration joinAskFor = const Duration(seconds: 90);
  final Map<String, Timer> _askTimers = {};

  /// The friends [cancelJoin] was called for while [join] still runs.
  final Set<String> _cancelled = {};

  /// The playing track's start, for the history (it counts after 30 s).
  PlayableTrack? _historyTrack;
  DateTime? _historySince;
  final _laps = LapWatch();

  /// The listen under way, once told because the app was left.
  FriendPlay? _told;

  /// How long [_historyTrack] has been heard: only playing time counts
  /// toward a listen, so a track paused for a minute after five seconds is
  /// not told to friends as played.
  final Stopwatch _heard = Stopwatch();

  /// Turns a display name into the localised default room name; set by
  /// the UI, which has the strings (see `RoomListener`).
  static String Function(String name) roomNameFor = (n) => n;

  static const _settingsKey = 'friends_settings';

  /// Who could join without asking, before each friend alone said it:
  /// `everyone`, `chosen` or `ask`. Null once moved to the friends.
  String? _oldJoinRule;

  @override
  FriendsState build() {
    ref.onDispose(() => unawaited(_stop()));
    final settings = _readSettings();
    unawaited(_start());
    ref.listen(permissionProvider(SystemPermission.localNetwork), (was, now) {
      if (!now.allowed || (was ?? now).allowed || _node == null) return;
      _away.clear();
      unawaited(_announce().then((_) => _search()));
      _reachAll();
    });
    return FriendsState(settings: settings);
  }

  /// Off until the rules are accepted, whatever was chosen before.
  FriendsSettings _readSettings() {
    final s = _keptSettings();
    return ref.read(sharingRulesProvider) ? s : s.copyWith(enabled: false);
  }

  FriendsSettings _keptSettings() {
    try {
      final raw = ref.read(sharedPreferencesProvider).getString(_settingsKey);
      if (raw == null) return const FriendsSettings();
      final j = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (j['join'] case final String rule) _oldJoinRule = rule;
      return FriendsSettings.fromJson(j);
    } catch (_) {
      return const FriendsSettings();
    }
  }

  // ── Lifecycle ────────────────────────────────────────────────────────

  Future<void> _start() async {
    try {
      final file = await ref.read(friendsStoreFileProvider.future);
      _store = FriendStore(file);
      // Beside the store: `<support>/friends_images/{covers,avatars}`.
      final base = file.path.endsWith('.json')
          ? file.path.substring(0, file.path.length - 5)
          : file.path;
      _pictures.open('${base}_images');
      final data = await _store!.load();
      if (!ref.mounted) return;
      state = state.copyWith(loaded: true, data: data);
      await _moveJoinRule();
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'friends', context: 'load');
      if (!ref.mounted) return;
      state = state.copyWith(loaded: true);
    }
    _followPlayer();
    // As they are now: they may have changed while the store was read.
    if (state.settings.enabled) await _goOnline();
  }

  /// The old rule for all the friends, written on each of them: everyone could,
  /// or the chosen ones, or nobody whatever a friend's own menu said.
  Future<void> _moveJoinRule() async {
    final rule = _oldJoinRule;
    if (rule == null) return;
    if (rule != 'chosen') {
      final can = rule == 'everyone';
      _save(
        state.data.copyWith(
          friends: [
            for (final f in state.data.friends)
              f.copyWith(canJoinWithoutAsking: can),
          ],
        ),
      );
      // The friends first: the rule is forgotten once they have it.
      await _write();
    }
    _oldJoinRule = null;
    if (ref.mounted) await _keepSettings(state.settings);
  }

  Future<void> _keepSettings(FriendsSettings s) => ref
      .read(sharedPreferencesProvider)
      .setString(
        _settingsKey,
        jsonEncode({...s.toJson(), 'join': ?_oldJoinRule}),
      );

  Future<void> _goOnline() async {
    if (_node != null) return;
    final turn = ++_turn;
    bool gone() => !ref.mounted || turn != _turn;
    final identity = await ref.read(roomIdentityProvider.future);
    await _nodeStopped;
    if (gone()) return;
    _myId = identity.id;
    final node = FriendNode(identity: identity, onLink: _onLink);
    try {
      await node.start();
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'friends', context: 'node start');
      return;
    }
    if (gone()) return node.stop();
    _node = node;
    state = state.copyWith(reachable: true);
    // Before anything is said on the network, or looked for.
    await _permissions.ask(SystemPermission.localNetwork);
    if (gone()) return;
    final discovery = FriendDiscovery(selfId: identity.id);
    _discovery = discovery;
    // Its own field, not one of `_subs`: it goes with the discovery.
    _peopleSub = discovery.people.listen((people) {
      if (!ref.mounted) return;
      state = state.copyWith(
        nearby: _unblocked(people),
        discoveryAvailable: discovery.available,
      );
      // A friend just showed up on the network: reach it now.
      for (final p in people) {
        if (state.data.friend(p.id) != null && !_links.containsKey(p.id)) {
          _away.forget(p.id);
          unawaited(_reachFriend(p.id));
        }
      }
    });
    await _announce();
    if (!gone()) await _search();
    // Stopped meanwhile: once more, for what has started since.
    if (gone()) return discovery.stop();
    _reach = Timer.periodic(const Duration(seconds: 20), (_) => _reachAll());
    _heartbeat = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _sendStatusToAll(),
    );
    _networkSub = ref.read(deviceNetworkProvider).connections.listen((_) {
      _away.clear();
      _reachAll();
    }, onError: (Object _) {}); // A system that cannot say: the timer alone.
    _reachAll();
  }

  List<NearbyPerson> _unblocked(List<NearbyPerson> people) => [
    for (final p in people)
      if (!state.data.isBlocked(p.id)) p,
  ];

  /// The network is searched for the friends there are; for new ones, only
  /// while somebody would see them.
  @visibleForTesting
  bool get searches => _lookers > 0 || state.data.friends.isNotEmpty;

  Permissions get _permissions => ref.read(permissionsProvider.notifier);

  /// Nothing is said or sought before the user has answered.
  bool get _mayUseNetwork =>
      _permissions.of(SystemPermission.localNetwork).allowed;

  Future<void> _search() async {
    final d = _discovery;
    if (d == null || !_mayUseNetwork) return;
    if (!searches) return d.rest();
    await d.browse();
    if (ref.mounted && d == _discovery) {
      state = state.copyWith(discoveryAvailable: d.available);
    }
  }

  /// A page that shows who is near is in sight, until what this answers with
  /// is called.
  void Function() lookAround() {
    _lookers++;
    unawaited(_search());
    return () {
      _lookers--;
      if (ref.mounted) unawaited(_search());
    };
  }

  Future<void> _announce() async {
    final d = _discovery;
    final node = _node;
    if (d == null || node == null || !_mayUseNetwork) return;
    if (!state.settings.discoverable) {
      // Still browsing (to find friends), just not announcing.
      await d.unannounce();
      return;
    }
    final me = ref.read(roomSettingsControllerProvider);
    await d.announce(name: me.displayName, color: me.color, port: node.port);
  }

  Future<void> _goOffline() async {
    _reach?.cancel();
    _heartbeat?.cancel();
    _reach = null;
    _heartbeat = null;
    // Everything is let go before the first await: what goes online
    // meanwhile finds nothing of this, and loses nothing to it.
    _turn++;
    final links = [..._links.values, ..._strangers.values];
    if (ref.mounted && _links.isNotEmpty) {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      _save(
        state.data.copyWith(
          friends: [
            for (final f in state.data.friends)
              _links.containsKey(f.id) ? f.copyWith(lastSeenMs: nowMs) : f,
          ],
        ),
      );
    }
    _away.clear();
    final people = _peopleSub;
    final network = _networkSub;
    final discovery = _discovery;
    final node = _node;
    _links.clear();
    _strangers.clear();
    // No answer comes any more to what was asked.
    for (final reply in _joinReplies.values) {
      if (!reply.isCompleted) reply.complete(null);
    }
    _joinReplies.clear();
    _peopleSub = null;
    _networkSub = null;
    _discovery = null;
    _node = null;
    _forgetAsks([..._askTimers.keys]);
    if (ref.mounted) {
      state = state.copyWith(
        reachable: false,
        online: const {},
        nearby: const [],
      );
    }
    if (node != null) _nodeStopped = node.stop();
    for (final l in links) {
      await l.close();
    }
    await people?.cancel();
    // Not waited for: `connections` ends only at the network's next change.
    unawaited(network?.cancel().catchError((Object _) {}));
    await discovery?.stop();
    await _nodeStopped;
  }

  Future<void> _stop() async {
    _statusDebounce?.cancel();
    final saved = _write();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _goOffline();
    await saved;
  }

  // ── Settings ─────────────────────────────────────────────────────────

  Future<void> updateSettings(FriendsSettings next) async {
    if (next.enabled && !ref.read(sharingRulesProvider)) return;
    final before = state.settings;
    if (next == before) return;
    if (next.privateSession != before.privateSession) {
      // At once with the session: what plays is never seen in between.
      state = state.copyWith(
        settings: next,
        privateListen: _heard.elapsed > Duration.zero,
      );
      _takeBack();
    } else {
      state = state.copyWith(settings: next);
    }
    if (next.enabled && !before.enabled) _beginHistory();
    await _keepSettings(next);
    if (next.enabled != before.enabled) {
      next.enabled ? await _goOnline() : await _goOffline();
    } else if (next.discoverable != before.discoverable) {
      await _announce();
    }
    _sendStatusToAll();
    if (next.privateSession != before.privateSession) {
      for (final id in _links.keys) {
        _sendHistory(id);
      }
    }
  }

  // ── Links ────────────────────────────────────────────────────────────

  void _onLink(FriendLink link) {
    // Offline by now: its handshake was still running.
    if (!ref.mounted || _node == null) {
      unawaited(link.close());
      return;
    }
    // Blocked: without a word, as if nobody were here.
    if (state.data.isBlocked(link.peerId)) {
      unawaited(link.close());
      return;
    }
    final isFriend = state.data.friend(link.peerId) != null;
    // Keys cost nothing to mint: a stranger's links are capped, or one
    // device on the network could hold any number of sockets open here.
    if (!isFriend &&
        !_strangers.containsKey(link.peerId) &&
        _strangers.length >= friendMaxStrangerLinks) {
      unawaited(link.close());
      return;
    }
    // Every link starts by saying whether this side counts the other as a
    // friend; friendship is both sides saying so.
    link.send('hi', {...?_profile(), 'friend': isFriend});
    _strangers[link.peerId]?.close();
    _strangers[link.peerId] = link;
    var heard = 0;
    final sub = link.messages.listen((m) {
      if (!identical(_links[link.peerId], link) &&
          ++heard > friendMaxStrangerMessages) {
        unawaited(link.close());
        return;
      }
      _onMessage(link, m.type, m.body);
    });
    unawaited(
      link.closed.then((_) {
        unawaited(sub.cancel());
        _onClosed(link);
      }),
    );
    // A stranger that sends nothing useful is let go.
    Timer(const Duration(minutes: 3), () {
      if (identical(_strangers[link.peerId], link)) unawaited(link.close());
    });
  }

  Map<String, dynamic>? _profile() {
    final me = ref.read(roomSettingsControllerProvider);
    return {
      'n': me.displayName,
      'col': me.color,
      'dev': ref.read(deviceNameProvider).kind,
    };
  }

  void _promote(FriendLink link) {
    final id = link.peerId;
    if (identical(_strangers[id], link)) _strangers.remove(id);
    final old = _links[id];
    if (old != null && !identical(old, link) && old.isOpen) {
      // Both devices reached each other at once: two links. Both sides
      // must keep the *same* one, or each closes the other's and none is
      // left — the one opened by the smaller device id wins.
      String opener(FriendLink l) => l.outgoing ? _myId : l.peerId;
      if (opener(old).compareTo(opener(link)) <= 0) {
        unawaited(link.close());
        return;
      }
      unawaited(old.close());
    }
    _links[id] = link;
    _away.forget(id);
    final f = state.data.friend(id);
    if (f != null) {
      var updated = f.copyWith(
        lastSeenMs: DateTime.now().millisecondsSinceEpoch,
      );
      final a = link.peerAddress;
      if (a != null) updated = updated.reachedAt(a);
      _replaceFriend(updated);
    }
    // A first friend came along after the track started: its cover too.
    final playing = _player.current.value;
    if (playing != null) _prepareMyCover(playing);
    _sendStatus(id);
    _sendHistory(id);
  }

  void _onClosed(FriendLink link) {
    final id = link.peerId;
    if (identical(_strangers[id], link)) {
      _strangers.remove(id);
      // A friend who answers and hangs up each time is tried less often too.
      if (link.outgoing && state.data.friend(id) != null) _away.grow(id);
    }
    if (identical(_links[id], link)) {
      _links.remove(id);
      _joinReplies.remove(id)?.complete(null);
      if (!ref.mounted) return;
      // Whoever asked to listen together is not there to be answered.
      _forgetAsks([id]);
      final online = {...state.online}..remove(id);
      state = state.copyWith(online: online);
      final f = state.data.friend(id);
      if (f != null) {
        _replaceFriend(
          f.copyWith(lastSeenMs: DateTime.now().millisecondsSinceEpoch),
        );
      }
    }
  }

  void _onMessage(FriendLink link, String type, Map<String, dynamic> body) {
    if (!ref.mounted) return;
    final id = link.peerId;
    final friend = state.data.friend(id);
    final linked = identical(_links[id], link);
    switch (type) {
      case 'hi':
        final theyCount = body['friend'] == true;
        var known = friend;
        // They counted me a friend and I had asked them: that is a yes.
        if (theyCount && known == null) {
          final asked = state.data.outgoing
              .where((r) => r.id == id)
              .firstOrNull;
          if (asked != null) {
            known = Friend(
              publicKey: link.peerKey,
              name: _name(body) ?? asked.name,
              color: _color(body),
              device: _device(body) ?? '',
              addresses: [?link.peerAddress],
            );
            _save(
              state.data.copyWith(
                friends: [...state.data.friends, known],
                ended: _endedWithout(id),
                outgoing: [
                  for (final r in state.data.outgoing)
                    if (r.id != id) r,
                ],
              ),
            );
            link.send('hi', {...?_profile(), 'friend': true});
          } else if (!link.outgoing && state.data.ended.contains(id)) {
            // The friendship ended while they were away: told now that they
            // come for it. On a link opened from here they are being asked
            // again. A stranger who claims a friendship is not answered.
            link.send('unfriend');
            unawaited(link.close());
            return;
          }
        }
        if (known != null && theyCount) {
          _replaceFriend(
            known.copyWith(
              name: _name(body),
              color: _color(body),
              device: _device(body),
            ),
          );
          _promote(link);
        }
      case 'friendReq':
        if (friend != null) {
          link.send('hi', {...?_profile(), 'friend': true});
          return;
        }
        // Declined a moment ago: the answer is the same, and nobody is asked.
        if (_declined.holds(id) ||
            _declined.holds(link.peerAddress?.host ?? id)) {
          link.send('friendNo');
          return;
        }
        final req = FriendRequest(
          publicKey: link.peerKey,
          name: _name(body) ?? '?',
          color: _color(body),
          device: _device(body) ?? '',
          atMs: DateTime.now().millisecondsSinceEpoch,
          address: link.peerAddress,
        );
        final incoming = admitFriendRequest(state.data.incoming, req);
        if (incoming == null) {
          // Over the limit: not kept, and the asker is let go.
          unawaited(link.close());
          return;
        }
        _save(state.data.copyWith(incoming: incoming));
      case 'friendNo':
        if (!state.data.outgoing.any((r) => r.id == id)) return;
        _save(
          state.data.copyWith(
            outgoing: [
              for (final r in state.data.outgoing)
                if (r.id != id) r,
            ],
          ),
        );
      case 'friendCancel':
        if (!state.data.incoming.any((r) => r.id == id)) return;
        _save(
          state.data.copyWith(
            incoming: [
              for (final r in state.data.incoming)
                if (r.id != id) r,
            ],
          ),
        );
      case 'unfriend':
        if (friend == null) return;
        _forget(id);
        unawaited(link.close());
        return;
    }
    if (!linked || friend == null) return;
    switch (type) {
      case 'status':
        final st = FriendStatus.fromJson(body);
        state = state.copyWith(online: {...state.online, id: st});
        final f = state.data.friend(id);
        if (f != null) {
          // A friend who listens sends one every half minute: the place in
          // the track alone is not worth a write of the store.
          final now = st.nowPlaying;
          final changed =
              f.name != st.name ||
              f.color != st.color ||
              f.avatarKey != st.avatarKey ||
              (now != null && !now.sameButForPosition(f.lastNowPlaying));
          if (changed) {
            final oldAvatar = f.avatarKey;
            _replaceFriend(
              f.copyWith(
                name: st.name.isEmpty ? null : st.name,
                color: st.color,
                lastNowPlaying: now,
                lastSeenMs: DateTime.now().millisecondsSinceEpoch,
                avatarKey: st.avatarKey,
                clearAvatar: st.avatarKey == null,
              ),
            );
            if (oldAvatar != null && oldAvatar != st.avatarKey) {
              _pictures
                ..dropAvatar(oldAvatar)
                ..announce(oldAvatar);
            }
          }
        }
        unawaited(_pictures.wantAvatar(link, st.avatarKey));
        unawaited(_pictures.wantCovers(link, [?st.nowPlaying?.coverKey]));
      case 'history':
        final sent = body['items'];
        final items = [
          if (sent is List)
            for (final p in sent.take(friendHistoryMax))
              ?FriendPlay.fromJson(p),
        ];
        final f = state.data.friend(id);
        if (f != null) {
          final history = trimHistory(
            items,
            nowMs: DateTime.now().millisecondsSinceEpoch,
          );
          // They share nothing any more: nor is their last track kept.
          _replaceFriend(
            f.copyWith(
              history: history,
              clearLastNowPlaying:
                  history.isEmpty && state.online[id]?.nowPlaying == null,
            ),
          );
          unawaited(
            _pictures.wantCovers(link, [
              for (final p in history.take(historyCoversAsked)) ?p.coverKey,
            ]),
          );
        }
      case 'played':
        final p = FriendPlay.fromJson(body['item']);
        final f = state.data.friend(id);
        if (p != null && f != null) {
          unawaited(_pictures.wantCovers(link, [?p.coverKey]));
          _replaceFriend(
            f.copyWith(
              history: trimHistory([
                p,
                ...f.history,
              ], nowMs: DateTime.now().millisecondsSinceEpoch),
            ),
          );
        }
      case 'coverReq':
        unawaited(_pictures.sendCover(link, body['key']));
      case 'cover':
        unawaited(_pictures.onCover(body['key'], body['b64']));
      case 'avatarReq':
        unawaited(_pictures.sendAvatar(link, body['key']));
      case 'avatar':
        unawaited(_pictures.onAvatar(id, body['key'], body['b64']));
      case 'joinAsk':
        unawaited(_onJoinAsk(id));
      case 'joinCancel':
        _forgetAsks([id]);
      case 'joinReply':
        _joinReplies.remove(id)?.complete(body);
    }
  }

  String? _name(Map<String, dynamic> b) {
    final n = b['n'];
    return n is String && n.trim().isNotEmpty
        ? (n.length > 40 ? n.substring(0, 40) : n)
        : null;
  }

  String? _device(Map<String, dynamic> b) {
    final d = b['dev'];
    return d is String ? (d.length > 40 ? d.substring(0, 40) : d) : null;
  }

  int _color(Map<String, dynamic> b) =>
      (wireInt(b['col']) ?? 0) % roomAvatarPaletteSize;

  List<String> _endedWithout(String id) => [
    for (final e in state.data.ended)
      if (e != id) e,
  ];

  List<String> _endedWith(String id) =>
      [id, ..._endedWithout(id)].take(FriendData.maxEnded).toList();

  // ── Reaching friends ─────────────────────────────────────────────────

  void _reachAll() {
    for (final f in state.data.friends) {
      if (!_links.containsKey(f.id) && !_away.holds(f.id)) {
        unawaited(_reachFriend(f.id));
      }
    }
  }

  Future<void> _reachFriend(String id) async {
    final node = _node;
    if (node == null || _links.containsKey(id) || !_connecting.add(id)) return;
    try {
      final f = state.data.friend(id);
      if (f == null) return;
      final candidates = <RoomAddress>[
        for (final p in state.nearby)
          if (p.id == id) p.address,
        ...f.addresses,
      ];
      for (final a in candidates.toSet()) {
        if (_links.containsKey(id)) return;
        final link = await node.connect(a, timeout: const Duration(seconds: 3));
        if (link == null) continue;
        if (link.peerId != id) {
          // Someone else lives at that address now.
          continue;
        }
        return;
      }
      if (!_links.containsKey(id)) _away.grow(id);
    } finally {
      _connecting.remove(id);
    }
  }

  // ── Friend requests ──────────────────────────────────────────────────

  /// Asks the device at [address] to be friends. Returns its id (to show
  /// its fingerprint), or null when nobody answered, or someone other than
  /// [expectedId] did. Who is blocked is not asked: see
  /// [FriendData.isBlocked].
  Future<FriendLink?> sendRequest(
    RoomAddress address, {
    String? name,
    String? expectedId,
  }) async {
    final node = _node;
    if (node == null) return null;
    final link = await node.connect(address);
    if (link == null) return null;
    if (expectedId != null && link.peerId != expectedId) {
      unawaited(link.close());
      return null;
    }
    if (state.data.friend(link.peerId) != null ||
        state.data.isBlocked(link.peerId)) {
      return link;
    }
    link.send('friendReq', _profile());
    _save(
      state.data.copyWith(
        outgoing: [
          for (final r in state.data.outgoing)
            if (r.id != link.peerId) r,
          FriendRequest(
            publicKey: link.peerKey,
            name: name ?? address.host,
            color: 0,
            device: '',
            atMs: DateTime.now().millisecondsSinceEpoch,
            address: link.peerAddress ?? address,
          ),
        ],
        ended: _endedWithout(link.peerId),
      ),
    );
    return link;
  }

  Future<void> accept(String id) async {
    final req = state.data.incoming.where((r) => r.id == id).firstOrNull;
    if (req == null) return;
    final friend = Friend(
      publicKey: req.publicKey,
      name: req.name,
      color: req.color,
      device: req.device,
      addresses: [?req.address],
    );
    _save(
      state.data.copyWith(
        friends: [
          for (final f in state.data.friends)
            if (f.id != id) f,
          friend,
        ],
        incoming: [
          for (final r in state.data.incoming)
            if (r.id != id) r,
        ],
        ended: _endedWithout(id),
      ),
    );
    final link = _strangers[id];
    if (link != null && link.isOpen) {
      link.send('hi', {...?_profile(), 'friend': true});
    } else {
      // Their link closed: go to them (they still count the request as
      // pending and accept on our 'hi').
      unawaited(_reachFriend(id));
    }
  }

  void decline(String id) {
    final req = state.data.incoming.where((r) => r.id == id).firstOrNull;
    _declined.grow(id);
    if (req?.address?.host case final host?) _declined.grow(host);
    _strangers[id]?.send('friendNo');
    _save(
      state.data.copyWith(
        incoming: [
          for (final r in state.data.incoming)
            if (r.id != id) r,
        ],
      ),
    );
  }

  /// Takes back a request. They are told now, or when they say yes to it
  /// ([FriendData.ended]).
  void cancelRequest(String id) {
    if (!state.data.outgoing.any((r) => r.id == id)) return;
    final link = _strangers[id];
    link?.send('friendCancel');
    // Closed, so that a yes on its way comes back on a link of theirs.
    unawaited(link?.close());
    _save(
      state.data.copyWith(
        outgoing: [
          for (final r in state.data.outgoing)
            if (r.id != id) r,
        ],
        ended: _endedWith(id),
      ),
    );
  }

  /// Ends the friendship on both sides (the other side is told now, or when it
  /// comes back: [FriendData.ended]), sends them out of this device's room, and deletes
  /// everything kept about them.
  void remove(String id) {
    if (ref.read(roomHostProvider)?.members.any((m) => m.id == id) ?? false) {
      unawaited(ref.read(roomHostProvider.notifier).kick(id));
    }
    _links[id]?.send('unfriend');
    _forget(id);
    _save(state.data.copyWith(ended: _endedWith(id)));
  }

  /// Refuses [person] from now on, as a friend and in this device's rooms, and
  /// ends what there is with them. Nobody is told: to them this device is out
  /// of reach, and its rooms say no. Only who is in the room is told that they
  /// were sent out.
  void block(BlockedPerson person) {
    final id = person.id;
    if (id == _myId || state.data.isBlocked(id)) return;
    final asked = state.data.outgoing.any((r) => r.id == id);
    final friend = state.data.friend(id) != null;
    // Before anything is closed: whoever comes back meanwhile finds it.
    _save(
      state.data.copyWith(
        blocked: [person, ...state.data.blocked],
        incoming: [
          for (final r in state.data.incoming)
            if (r.id != id) r,
        ],
        outgoing: [
          for (final r in state.data.outgoing)
            if (r.id != id) r,
        ],
        // Told only once they are no longer blocked.
        ended: friend || asked ? _endedWith(id) : null,
      ),
    );
    cancelJoin(id);
    _forget(id);
    unawaited(_strangers.remove(id)?.close());
    state = state.copyWith(nearby: _unblocked(state.nearby));
    unawaited(ref.read(roomSettingsControllerProvider.notifier).forget(id));
    if (ref.read(roomHostProvider) != null) {
      final host = ref.read(roomHostProvider.notifier);
      host.decide(id, admit: false);
      unawaited(host.kick(id));
    }
    if (ref.read(roomGuestProvider)?.host?.id == id) {
      unawaited(ref.read(roomGuestProvider.notifier).leave());
    }
    unawaited(_write());
  }

  /// [id] may ask again. The friendship does not come back by itself.
  void unblock(String id) {
    if (!state.data.isBlocked(id)) return;
    _save(
      state.data.copyWith(
        blocked: [
          for (final p in state.data.blocked)
            if (p.id != id) p,
        ],
      ),
    );
    if (_discovery case final d?) {
      state = state.copyWith(nearby: _unblocked(d.current));
    }
    unawaited(_write());
  }

  /// A yes to [id] is spent: sent away, they are asked about again.
  void forgetLetIn(String id) => _preAdmitted.remove(id);

  void _forget(String id) {
    forgetLetIn(id);
    unawaited(_links.remove(id)?.close());
    _forgetAsks([id]);
    _away.forget(id);
    final avatar = state.data.friend(id)?.avatarKey;
    if (avatar != null) _pictures.dropAvatar(avatar);
    _save(
      state.data.copyWith(
        friends: [
          for (final f in state.data.friends)
            if (f.id != id) f,
        ],
      ),
    );
    state = state.copyWith(online: {...state.online}..remove(id));
  }

  void setHideMyActivity(String id, bool hide) {
    final f = state.data.friend(id);
    if (f == null) return;
    _replaceFriend(f.copyWith(hideMyActivity: hide));
    _sendStatus(id);
    _sendHistory(id);
  }

  void setCanJoinWithoutAsking(String id, bool can) {
    final f = state.data.friend(id);
    if (f == null) return;
    _replaceFriend(f.copyWith(canJoinWithoutAsking: can));
    _sendStatus(id);
  }

  void _replaceFriend(Friend f) => _save(
    state.data.copyWith(
      friends: [for (final x in state.data.friends) x.id == f.id ? f : x],
    ),
  );

  void _save(FriendData data) {
    final had = state.data.friends.isNotEmpty;
    state = state.copyWith(data: data);
    if (had != data.friends.isNotEmpty) unawaited(_search());
    _unsaved = data;
    // From the first change, not the last: a stream of them would put the
    // write off for as long as it runs.
    _saveDebounce ??= Timer(
      const Duration(milliseconds: 500),
      () => unawaited(_write()),
    );
  }

  /// Leaving the app, which may not come back: the listen under way is told,
  /// and what is not on disk yet is written.
  Future<void> flush() {
    if (ref.mounted) _closeListen();
    return _write();
  }

  Future<void> _write() async {
    _saveDebounce?.cancel();
    _saveDebounce = null;
    final data = _unsaved;
    final store = _store;
    if (store == null) return;
    try {
      if (data == null) return await store.idle;
      _unsaved = null;
      await store.save(data);
    } catch (e, s) {
      ErrorReporter.reportOnce(e, s, source: 'friends', key: 'save');
    }
  }

  // ── Sharing what is playing ──────────────────────────────────────────

  PlaybackService get _player => ref.read(playbackServiceProvider);

  void _followPlayer() {
    final s = _player;
    _subs
      ..add(s.current.stream.listen(_onTrack))
      ..add(s.positionStream.listen(_onPosition))
      ..add(
        s.snapshot.stream.map((x) => x.playing).distinct().listen((playing) {
          playing ? _heard.start() : _heard.stop();
          _statusSoon();
        }),
      )
      ..add(s.seekCompletedStream.listen((_) => _statusSoon()));
    ref.listen(roomHostProvider, (_, _) => _statusSoon());
    // Only joining, leaving or a renamed room changes what friends are told
    // ([FriendStatus.inRoom]); the guest state itself changes several times
    // a second (sync reports).
    ref.listen(
      roomGuestProvider.select(
        (g) => g != null && g.joined
            ? '${g.host?.id}\n${g.host?.name}\n${g.room?.name}'
            : null,
      ),
      (prev, next) {
        // A guest does not answer asks with a prompt (see [_onJoinAsk]):
        // those already waiting are answered now.
        if (next != null && prev == null) _declineAsksInRoom();
        _statusSoon();
      },
    );
    ref.listen(roomSettingsControllerProvider, (prev, next) {
      if (prev?.displayName != next.displayName || prev?.color != next.color) {
        unawaited(_announce());
      }
      _statusSoon();
    });
    _onTrack(s.current.value);
  }

  void _onTrack(PlayableTrack? track) {
    // A patch of the same entry (its lyrics arriving) is not a new track.
    if (track != null && track.id == _historyTrack?.id) {
      _historyTrack = track;
      return;
    }
    _closeListen();
    _historyTrack = track;
    _newListen(track == null ? null : DateTime.now());
    _laps.reset();
    if (track != null) _prepareMyCover(track);
    if (track != null && _player.snapshot.value.playing) {
      _heard.start();
    } else {
      _heard.stop();
    }
    _statusSoon();
  }

  /// A track on repeat counts once for each lap, as in the history of plays.
  void _onPosition(Duration position) {
    final lap = _laps.add(position, _historyTrack?.duration);
    if (lap == null) return;
    _closeListen();
    _newListen(lap.next);
    _statusSoon();
  }

  /// How long a track is heard before friends are told that it was played.
  @visibleForTesting
  static Duration listenAfter = const Duration(seconds: 30);

  void _newListen(DateTime? since) {
    _historySince = since;
    _told = null;
    _heard.reset();
    final private = state.settings.privateSession;
    if (state.privateListen != private) {
      state = state.copyWith(privateListen: private);
    }
  }

  /// Friends are told of what is heard from the moment they are turned on:
  /// nothing from before, nor the part heard of what plays.
  void _beginHistory() {
    if (_historyTrack != null) _historySince = DateTime.now();
    _told = null;
    _heard.reset();
    if (state.data.myHistory.isNotEmpty) {
      _save(state.data.copyWith(myHistory: const []));
    }
  }

  /// The one that just stopped counts as a listen after [listenAfter], once.
  void _closeListen() {
    final prev = _historyTrack;
    final since = _historySince;
    if (state.settings.enabled &&
        prev != null &&
        since != null &&
        _heard.elapsed >= listenAfter &&
        !state.hidesPlaying) {
      _historySince = null;
      _recordListen(prev, since);
    }
  }

  /// A listen told halfway that then goes private.
  void _takeBack() {
    final told = _told;
    if (told == null) return;
    _told = null;
    _save(
      state.data.copyWith(
        myHistory: [
          for (final p in state.data.myHistory)
            if (!identical(p, told)) p,
        ],
      ),
    );
  }

  void _recordListen(PlayableTrack t, DateTime at) {
    final play = _told = FriendPlay(
      title: t.title,
      artist: t.artist,
      album: t.album,
      atMs: at.millisecondsSinceEpoch,
      coverKey: _pictures.coverKeyOf(t),
    );
    _save(
      state.data.copyWith(
        myHistory: trimHistory([
          play,
          ...state.data.myHistory,
        ], nowMs: DateTime.now().millisecondsSinceEpoch),
      ),
    );
    for (final f in state.data.friends) {
      if (_sharesWith(f)) {
        _links[f.id]?.send('played', {'item': play.toJson()});
      }
    }
  }

  /// Friends see the whole profile, what is playing and what was played, but
  /// in a private session and for a friend it is hidden from.
  bool _sharesWith(Friend f) =>
      !state.settings.privateSession && !f.hideMyActivity;

  bool _sharesPlayingWith(Friend f) => _sharesWith(f) && !state.privateListen;

  void _statusSoon() {
    _statusDebounce?.cancel();
    _statusDebounce = Timer(
      const Duration(milliseconds: 400),
      _sendStatusToAll,
    );
  }

  void _sendStatusToAll() {
    if (!ref.mounted) return;
    for (final id in _links.keys) {
      _sendStatus(id);
    }
  }

  FriendStatus _statusFor(Friend f) {
    final me = ref.read(roomSettingsControllerProvider);
    final s = _player;
    final t = s.current.value;
    FriendNowPlaying? now;
    if (t != null && _sharesPlayingWith(f)) {
      now = FriendNowPlaying(
        title: t.title,
        artist: t.artist,
        album: t.album,
        durationMs: t.duration?.inMilliseconds,
        positionMs: s.position.inMilliseconds,
        atMs: DateTime.now().millisecondsSinceEpoch,
        playing: s.snapshot.value.playing,
        coverKey: _pictures.coverKeyOf(t),
      );
    }
    FriendRoom? room;
    final host = ref.read(roomHostProvider);
    if (host != null && _sharesWith(f)) room = _friendRoomOf(host);
    FriendInRoom? inRoom;
    final guest = ref.read(roomGuestProvider);
    final roomHost = guest?.host;
    if (guest != null &&
        guest.joined &&
        roomHost != null &&
        host == null &&
        _sharesWith(f)) {
      // Whose room and its name — never the code or an address: those are
      // the host's to give, and a friend of mine need not be theirs.
      inRoom = FriendInRoom(
        hostId: roomHost.id,
        name: guest.room?.name ?? '',
        hostName: roomHost.name,
      );
    }
    return FriendStatus(
      name: me.displayName,
      color: me.color,
      device: ref.read(deviceNameProvider).kind,
      nowPlaying: now,
      room: room,
      inRoom: inRoom,
      joinWithoutAsking: f.canJoinWithoutAsking,
      // Like the name: friends see it whatever is shared.
      avatarKey: state.data.myAvatarKey,
    );
  }

  void _sendStatus(String id) {
    final f = state.data.friend(id);
    final link = _links[id];
    if (f == null || link == null) return;
    link.send('status', _statusFor(f).toJson());
  }

  void _sendHistory(String id) {
    final f = state.data.friend(id);
    final link = _links[id];
    if (f == null || link == null) return;
    final items = _sharesWith(f)
        ? trimHistory(
            state.data.myHistory,
            nowMs: DateTime.now().millisecondsSinceEpoch,
          )
        : const <FriendPlay>[];
    link.send('history', {
      'items': [for (final p in items) p.toJson()],
    });
  }

  // ── Pictures: covers and avatars ─────────────────────────────────────

  /// A cover already in memory (null: not yet read, or none).
  Uint8List? coverNow(String? key) => _pictures.coverNow(key);

  /// A cover from disk, when it was received (or made) once.
  Future<Uint8List?> loadCover(String key) => _pictures.loadCover(key);

  /// An avatar already in memory.
  Uint8List? avatarNow(String? key) => _pictures.avatarNow(key);

  /// An avatar from disk.
  Future<Uint8List?> loadAvatar(String key) => _pictures.loadAvatar(key);

  /// Says that [key]'s picture changed, as an arrival does.
  @visibleForTesting
  void announcePicture(String key) => _pictures.announce(key);

  /// See [FriendPictures.keepAvatar].
  Future<void> keepAvatar(String key, Uint8List bytes) =>
      _pictures.keepAvatar(key, bytes);

  /// See [FriendPictures.setMyAvatar].
  Future<void> setMyAvatar(Uint8List picked) => _pictures.setMyAvatar(picked);

  /// See [FriendPictures.removeMyAvatar].
  Future<void> removeMyAvatar() => _pictures.removeMyAvatar();

  /// Makes the copy of [track]'s cover that friends are sent. Nothing while
  /// nothing is shared or there is nobody to share it with.
  void _prepareMyCover(PlayableTrack track) {
    if (state.friends.isEmpty || state.settings.privateSession) {
      return;
    }
    _pictures.prepareCover(track);
  }

  /// The cover keys [f] may ask for: the playing track's while it is
  /// shared with them, and those of the history they are sent. A key
  /// outside it is not answered.
  Set<String> _coverKeysFor(Friend f) {
    final t = _player.current.value;
    return {
      if (t != null && _sharesPlayingWith(f)) ?_pictures.coverKeyOf(t),
      if (_sharesWith(f))
        for (final p in trimHistory(
          state.data.myHistory,
          nowMs: DateTime.now().millisecondsSinceEpoch,
        ))
          ?p.coverKey,
    };
  }

  // ── Listening together ───────────────────────────────────────────────

  /// Whether [deviceId] comes into this device's room without a question:
  /// a friend just told "yes", or one allowed to join without asking.
  bool admitsToRoom(String deviceId) {
    final until = _preAdmitted[deviceId];
    if (until != null) {
      if (DateTime.now().isBefore(until)) return true;
      _preAdmitted.remove(deviceId);
    }
    return state.data.friend(deviceId)?.canJoinWithoutAsking ?? false;
  }

  /// Listens with friend [id]: into their room if they have one, else asks
  /// them to open one (they may say yes on their own, by their settings).
  Future<FriendJoinResult> join(String id) async {
    final link = _links[id];
    final status = state.online[id];
    final host = link?.peerAddress?.host;
    if (link == null || status == null || host == null) {
      return FriendJoinResult.unreachable;
    }
    var room = status.room;
    _cancelled.remove(id);
    if (room == null) {
      final c = Completer<Map<String, dynamic>?>();
      _joinReplies[id] = c;
      link.send('joinAsk', _profile());
      final reply = await c.future.timeout(joinAskFor, onTimeout: () => null);
      _joinReplies.remove(id);
      if (_cancelled.remove(id)) return FriendJoinResult.cancelled;
      if (reply?['inRoom'] == true) return FriendJoinResult.inRoom;
      if (reply == null && !_links.containsKey(id)) {
        return FriendJoinResult.unreachable;
      }
      if (reply == null || reply['ok'] != true) {
        return FriendJoinResult.declined;
      }
      room = FriendRoom.fromJson(reply['room']);
      if (room == null) return FriendJoinResult.failed;
    }
    final outcome = await ref
        .read(roomGuestProvider.notifier)
        .join([RoomAddress(host, room.port)], code: room.code, hostId: id);
    if (_cancelled.remove(id)) {
      if (outcome is RoomJoined) {
        await ref.read(roomGuestProvider.notifier).leave();
      }
      return FriendJoinResult.cancelled;
    }
    return switch (outcome) {
      RoomJoined() => FriendJoinResult.joined,
      RoomRefused() => FriendJoinResult.declined,
      RoomUnreachable() => FriendJoinResult.unreachable,
    };
  }

  /// Gives up listening with friend [id]: their answer is no longer waited
  /// for, and a room already being entered is left.
  void cancelJoin(String id) {
    _cancelled.add(id);
    final waiting = _joinReplies.remove(id);
    if (waiting == null) return;
    waiting.complete(null);
    _links[id]?.send('joinCancel');
  }

  Future<void> _onJoinAsk(String id) async {
    final f = state.data.friend(id);
    if (f == null) return;
    // Already in my room: they are listening with me — the answer is the
    // room, without a question.
    final hosted = ref.read(roomHostProvider);
    if (hosted != null && hosted.members.any((m) => m.id == id)) {
      _links[id]?.send('joinReply', {
        'ok': true,
        'room': _friendRoomOf(hosted).toJson(),
      });
      return;
    }
    // A guest never leaves the room it is in because someone asked: no
    // prompt, and the asker is told why (its way in is the host).
    if (ref.read(roomGuestProvider) != null) {
      _links[id]?.send('joinReply', {'ok': false, 'inRoom': true});
      return;
    }
    // A room says on the network what is playing: in a private session only
    // the user opens one.
    if (admitsToRoom(id) &&
        (hosted != null || !state.settings.privateSession)) {
      await _letIn(id);
      return;
    }
    if (_declinedAsks.holds(id)) {
      _links[id]?.send('joinReply', {'ok': false});
      return;
    }
    // They wait this long and no more.
    _askTimers.remove(id)?.cancel();
    _askTimers[id] = Timer(joinAskFor, () => _forgetAsks([id]));
    state = state.copyWith(
      joinAsks: [
        for (final a in state.joinAsks)
          if (a.friendId != id) a,
        FriendJoinAsk(id, f.name, f.color),
      ],
    );
  }

  /// The questions of [ids] are over: whoever asked left or gave up, had no
  /// answer in time, or got one.
  void _forgetAsks(List<String> ids) {
    for (final id in ids) {
      _askTimers.remove(id)?.cancel();
    }
    if (!ref.mounted || !state.joinAsks.any((a) => ids.contains(a.friendId))) {
      return;
    }
    state = state.copyWith(
      joinAsks: [
        for (final a in state.joinAsks)
          if (!ids.contains(a.friendId)) a,
      ],
    );
  }

  /// Yes to friend [id], unless their question is over.
  Future<void> acceptJoinAsk(String id) async {
    if (!state.joinAsks.any((a) => a.friendId == id)) return;
    _forgetAsks([id]);
    _declinedAsks.forget(id);
    await _letIn(id);
  }

  /// Opens (or keeps) this device's room for friend [id] and lets them in.
  Future<void> _letIn(String id) async {
    final link = _links[id];
    try {
      if (ref.read(roomGuestProvider) != null) {
        await ref.read(roomGuestProvider.notifier).leave();
      }
      if (ref.read(roomHostProvider) == null) {
        final me = ref.read(roomSettingsControllerProvider);
        await ref
            .read(roomHostProvider.notifier)
            .start(name: roomNameFor(me.displayName));
      }
      final host = ref.read(roomHostProvider);
      if (host == null) {
        link?.send('joinReply', {'ok': false});
        return;
      }
      _preAdmitted[id] = DateTime.now().add(const Duration(minutes: 2));
      link?.send('joinReply', {
        'ok': true,
        'room': _friendRoomOf(host).toJson(),
      });
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'friends', context: 'open room');
      link?.send('joinReply', {'ok': false});
    }
  }

  FriendRoom _friendRoomOf(RoomHostState host) => FriendRoom(
    name: host.name,
    port: host.port,
    count: host.members.length,
    code: host.visibility == RoomVisibility.codeOnly ? host.code : null,
  );

  /// Answers every waiting ask with "in a room" (this device just became a
  /// guest somewhere).
  void _declineAsksInRoom() {
    if (state.joinAsks.isEmpty) return;
    for (final a in state.joinAsks) {
      _links[a.friendId]?.send('joinReply', {'ok': false, 'inRoom': true});
    }
    _forgetAsks([for (final a in state.joinAsks) a.friendId]);
  }

  void declineJoinAsk(String id) {
    if (!state.joinAsks.any((a) => a.friendId == id)) return;
    _forgetAsks([id]);
    _declinedAsks.grow(id);
    _links[id]?.send('joinReply', {'ok': false});
  }

  /// This device's friend link: every address it has, and its node port.
  Future<String?> myLink() async {
    final node = _node;
    if (node == null) return null;
    final hosts = await _hostAddresses();
    if (hosts.isEmpty) return null;
    return friendLinkOf(hosts, node.port, node.identity.id);
  }

  Future<List<String>> _hostAddresses() async {
    try {
      final ifaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      return [
        for (final i in ifaces)
          for (final a in i.addresses)
            if (!a.isLoopback && !a.isLinkLocal) a.address,
      ];
    } catch (_) {
      return const [];
    }
  }
}
