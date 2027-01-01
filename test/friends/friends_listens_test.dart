import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/friends/sharing_rules.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friend_fakes.dart';

class _Playback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  @override
  Stream<void> get seekCompletedStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Duration get position => Duration.zero;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);

  void hear(String title) {
    current.add(
      PlayableTrack(
        track: MediaEntity(
          id: title,
          name: title,
          type: MediaItemType.song,
          artist: 'Luca Brandi',
        ),
        mediaId: title,
        playSessionId: 's',
        playbackSource: 'Streaming',
      ),
    );
    snapshot.add(const PlaybackSnapshot(playing: true));
  }
}

class _Me extends RoomSettingsController {
  _Me(this.name);
  final String name;
  @override
  RoomSettings build() => RoomSettings(displayName: name);
}

Future<void> _until(bool Function() ok, String what) async {
  for (var i = 0; i < 200; i++) {
    if (ok()) return;
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  fail('timed out waiting for $what');
}

/// Its stream ends at the next change only, as the real one's does.
class _Network extends DeviceNetwork {
  final changes = StreamController<void>.broadcast();
  @override
  Stream<void> get connections async* {
    await for (final _ in changes.stream) {
      yield null;
    }
  }
}

/// Which songs friends are told of, live and afterwards.
void main() {
  late Directory dir;
  setUp(() async {
    FriendsController.listenAfter = const Duration(milliseconds: 100);
    dir = await Directory.systemTemp.createTemp('friends_listens');
  });
  tearDown(() async {
    FriendsController.listenAfter = const Duration(seconds: 30);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await dir.delete(recursive: true);
  });

  Future<(ProviderContainer, _Playback, RoomIdentity)> device(
    String name, {
    required FriendsSettings settings,
  }) async {
    SharedPreferences.setMockInitialValues({
      'friends_settings': jsonEncode(settings.toJson()),
      SharingRules.prefKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final id = await RoomIdentity.ephemeral();
    final player = _Playback();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackServiceProvider.overrideWithValue(player),
        roomIdentityProvider.overrideWith((ref) async => id),
        roomSettingsControllerProvider.overrideWith(() => _Me(name)),
        currentServerIdProvider.overrideWithValue('srv'),
        ownServerIdProvider.overrideWithValue('srv'),
        friendsStoreFileProvider.overrideWith(
          (ref) async => File('${dir.path}/$name.json'),
        ),
        deviceNetworkProvider.overrideWithValue(_Network()),
        roomGuestProvider.overrideWith(FakeRoomGuest.new),
        roomHostProvider.overrideWith(FakeRoomHost.new),
      ],
    );
    addTearDown(c.dispose);
    c.listen(friendsControllerProvider, (_, _) {});
    await _until(() => c.read(friendsControllerProvider).loaded, 'the store');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return (c, player, id);
  }

  List<FriendPlay> mine(ProviderContainer c) =>
      c.read(friendsControllerProvider).data.myHistory;

  Future<void> heard() =>
      Future<void>.delayed(const Duration(milliseconds: 200));
  Future<void> moment() =>
      Future<void>.delayed(const Duration(milliseconds: 40));
  List<String> titles(ProviderContainer c) => [
    for (final p in mine(c)) p.title,
  ];

  test('a song partly heard in a private session is told to nobody', () async {
    final (sara, player, saraId) = await device('Sara', settings: friendsOn);
    final (alex, _, alexId) = await device('Alex', settings: friendsOn);
    final s = sara.read(friendsControllerProvider.notifier);
    final a = alex.read(friendsControllerProvider.notifier);
    await _until(() => a.nodePort > 0 && s.nodePort > 0, 'nodes');
    await a.sendRequest(RoomAddress('127.0.0.1', s.nodePort));
    await _until(
      () => sara.read(friendsControllerProvider).data.incoming.isNotEmpty,
      'request',
    );
    await s.accept(alexId.id);
    final seen = <String?>{};
    alex.listen(friendsControllerProvider, (_, now) {
      seen
        ..add(now.online[saraId.id]?.nowPlaying?.title)
        ..addAll([
          for (final p
              in now.data.friend(saraId.id)?.history ?? const <FriendPlay>[])
            p.title,
        ]);
    });
    await _until(
      () => alex.read(friendsControllerProvider).online[saraId.id] != null,
      'friendship',
    );

    setPrivateSession(sara, true);
    await moment();
    player.hear('Begun in private');
    await heard();
    setPrivateSession(sara, false);
    expect(sara.read(friendsControllerProvider).hidesPlaying, isTrue);
    // Longer than a status waits to be sent.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    player.hear('For everyone');
    await _until(() => seen.contains('For everyone'), 'the next song, live');
    await heard();
    player.hear('Another');
    await _until(() => titles(sara).isNotEmpty, 'a listen');
    await _until(() => seen.contains('Another'), 'the last song');
    expect(titles(sara), ['For everyone']);
    expect(seen, isNot(contains('Begun in private')));
  });

  test('a private session turned on halfway hides the whole song', () async {
    final (c, player, _) = await device('Sara', settings: friendsOn);
    player.hear('Half');
    await heard();
    setPrivateSession(c, true);
    setPrivateSession(c, false);
    await heard();
    player.hear('Another');
    await moment();
    expect(titles(c), isEmpty);
  });

  test('a private session nothing was heard in hides nothing', () async {
    final (c, player, _) = await device('Sara', settings: friendsOn);
    setPrivateSession(c, true);
    setPrivateSession(c, false);
    player.hear('After');
    await heard();
    player.hear('Another');
    await moment();
    expect(titles(c), ['After']);
  });

  test('leaving the app tells the song under way, once', () async {
    final (c, player, _) = await device('Sara', settings: friendsOn);
    final friends = c.read(friendsControllerProvider.notifier);
    player.hear('The last one');
    await friends.flush();
    expect(titles(c), isEmpty, reason: 'only just begun');
    await heard();
    await friends.flush();
    expect(titles(c), ['The last one']);
    await friends.flush();
    player.hear('Another');
    await moment();
    expect(titles(c), ['The last one']);
  });

  test('leaving the app tells nothing of a private session', () async {
    final (c, player, _) = await device('Sara', settings: friendsOn);
    final friends = c.read(friendsControllerProvider.notifier);
    setPrivateSession(c, true);
    player.hear('Private');
    await heard();
    await friends.flush();
    setPrivateSession(c, false);
    await friends.flush();
    expect(titles(c), isEmpty);

    // Told already, then private before it ended.
    player.hear('Told');
    await heard();
    await friends.flush();
    expect(titles(c), ['Told']);
    setPrivateSession(c, true);
    expect(titles(c), isEmpty);
  });

  test('turning Friends off does not wait for the network', () async {
    final (c, _, _) = await device('Sara', settings: friendsOn);
    final friends = c.read(friendsControllerProvider.notifier);
    await _until(() => friends.nodePort > 0, 'node');
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await friends
        .updateSettings(const FriendsSettings())
        .timeout(const Duration(seconds: 3));
  });

  test(
    'what was played with Friends off is not sent once they are on',
    () async {
      final (sara, player, saraId) = await device(
        'Sara',
        settings: const FriendsSettings(),
      );
      player.hear('Played with friends off');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      player.hear('Another');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final (alex, _, alexId) = await device('Alex', settings: friendsOn);
      final s = sara.read(friendsControllerProvider.notifier);
      final a = alex.read(friendsControllerProvider.notifier);
      await s.updateSettings(friendsOn);
      await _until(() => a.nodePort > 0 && s.nodePort > 0, 'nodes');
      await a.sendRequest(RoomAddress('127.0.0.1', s.nodePort));
      await _until(
        () => sara.read(friendsControllerProvider).data.incoming.isNotEmpty,
        'request',
      );
      await s.accept(alexId.id);
      await _until(
        () =>
            alex.read(friendsControllerProvider).online.containsKey(saraId.id),
        'friendship',
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final seen = alex
          .read(friendsControllerProvider)
          .data
          .friend(saraId.id)!
          .history;
      expect([for (final p in seen) p.title], isEmpty);
      expect(mine(sara), isEmpty);
    },
  );

  test('turning Friends on again starts what they are told of anew', () async {
    final (c, player, _) = await device('Sara', settings: friendsOn);
    final friends = c.read(friendsControllerProvider.notifier);
    player.hear('Before');
    await heard();
    player.hear('Halfway');
    await heard();
    expect(titles(c), ['Before']);
    await friends.updateSettings(friendsOn.copyWith(enabled: false));
    await heard();
    await friends.updateSettings(friendsOn);
    expect(titles(c), isEmpty);
    // Only what is heard of it from here counts.
    final again = DateTime.now();
    await heard();
    player.hear('After');
    await moment();
    expect(titles(c), ['Halfway']);
    expect(
      mine(c).single.atMs,
      greaterThanOrEqualTo(again.millisecondsSinceEpoch - 1000),
    );
  });
}
