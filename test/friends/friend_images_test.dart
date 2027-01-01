// The pictures friends exchange: covers of what they play and
// their avatars, by an opaque key, on disk and bounded. Here: the store,
// the limits on what is accepted, the protocol fields, the thumbnail, and
// two real devices on localhost sending each other an avatar and covers —
// the one playing now and a listen in the history — which are still there
// after a restart with the friend gone.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flumael/infrastructure/friends/friend_images.dart';
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/room/room_client.dart';
import 'package:flumael/infrastructure/room/room_identity.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friend_pictures.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friend_fakes.dart';

class _FakePlayback implements PlaybackService {
  @override
  final current = ValueStream<PlayableTrack?>(null);
  @override
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());
  final _seeks = StreamController<void>.broadcast();
  @override
  Stream<void> get seekCompletedStream => _seeks.stream;
  final positions = StreamController<Duration>.broadcast();
  @override
  Stream<Duration> get positionStream => positions.stream;
  @override
  Duration get position => Duration.zero;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Me extends RoomSettingsController {
  _Me(this.name);
  final String name;
  @override
  RoomSettings build() => RoomSettings(displayName: name);
}

Future<void> _until(bool Function() ok, {String? what}) async {
  for (var i = 0; i < 200; i++) {
    if (ok()) return;
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  fail('timed out waiting for ${what ?? 'condition'}');
}

/// A JPEG-looking blob of [n] bytes.
Uint8List _jpeg(int n, {int fill = 7, int side = 256}) => Uint8List.fromList([
  0xFF, 0xD8, 0xFF, 0xC0, 0, 11, 8, side >> 8, side & 0xFF, //
  side >> 8, side & 0xFF, 1, 1, 0x11, 0, 0xFF, 0xDA, //
  for (var i = 17; i < n; i++) fill,
]);

/// The head of a PNG that says it is [side] pixels a side.
Uint8List _png(int side) {
  final b = Uint8List.fromList([...onePixelPng]);
  ByteData.sublistView(b)
    ..setUint32(16, side)
    ..setUint32(20, side);
  return b;
}

const _track = PlayableTrack(
  track: MediaEntity(
    id: 't1',
    name: 'Undertow',
    type: MediaItemType.song,
    artist: 'Luca Brandi',
    album: 'Sale',
  ),
  mediaId: 'x',
  playSessionId: 's',
  playbackSource: 'Streaming',
);

void main() {
  group('keys and limits', () {
    test('only 16 hex digits are keys (they become file names)', () {
      expect(isFriendImageKey('0123456789abcdef'), isTrue);
      expect(isFriendImageKey('../../etc/passwd'), isFalse);
      expect(isFriendImageKey('0123456789ABCDEF'), isFalse);
      expect(isFriendImageKey('0123456789abcde'), isFalse);
      expect(isFriendImageKey(42), isFalse);
      expect(friendImageKeyOfBytes([1, 2, 3]), hasLength(16));
    });

    test('a received picture must be small and a picture', () {
      expect(decodeFriendImage(base64Encode(_jpeg(1000))), isNotNull);
      expect(decodeFriendImage(base64Encode(onePixelPng)), isNotNull);
      // Too large.
      expect(
        decodeFriendImage(base64Encode(_jpeg(friendImageMaxBytes + 1))),
        isNull,
      );
      // Few bytes that say they are a wall of pixels, or do not say.
      expect(decodeFriendImage(base64Encode(_png(1024))), isNotNull);
      expect(decodeFriendImage(base64Encode(_png(16000))), isNull);
      expect(decodeFriendImage(base64Encode(_jpeg(900, side: 9000))), isNull);
      expect(
        decodeFriendImage(base64Encode([0xFF, 0xD8, 0xFF, 0xE0, 0, 2, 0, 0])),
        isNull,
      );
      // Not an image, not base64, not a string.
      expect(decodeFriendImage(base64Encode(utf8.encode('<html>…'))), isNull);
      expect(decodeFriendImage('%%%'), isNull);
      expect(decodeFriendImage(12), isNull);
    });

    test('protocol: covers on listens, the avatar on the status; bad keys '
        'dropped', () {
      const play = FriendPlay(
        title: 'A',
        atMs: 5,
        coverKey: '0123456789abcdef',
      );
      expect(FriendPlay.fromJson(play.toJson()), play);
      expect(
        FriendPlay.fromJson({'t': 'A', 'at': 5, 'cov': '../x'})!.coverKey,
        isNull,
      );
      const st = FriendStatus(name: 'S', avatarKey: 'fedcba9876543210');
      expect(FriendStatus.fromJson(st.toJson()), st);
      expect(
        FriendStatus.fromJson(const {'n': 'S', 'av': 'x/y'}).avatarKey,
        isNull,
      );
    });

    test('the store remembers avatar keys', () async {
      final dir = await Directory.systemTemp.createTemp('friend_av');
      addTearDown(() => dir.delete(recursive: true));
      final store = FriendStore(File('${dir.path}/friends.json'));
      await store.save(
        FriendData(
          friends: [
            Friend(
              publicKey: friendKey(1),
              name: 'M',
              avatarKey: '0123456789abcdef',
            ),
          ],
          myAvatarKey: 'fedcba9876543210',
        ),
      );
      final back = await store.load();
      expect(back.friends.single.avatarKey, '0123456789abcdef');
      expect(back.myAvatarKey, 'fedcba9876543210');
      expect(back.friends.single.copyWith(clearAvatar: true).avatarKey, isNull);
    });
  });

  group('the image store', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('fimg'));
    tearDown(() => dir.delete(recursive: true));

    test(
      'keeps, reads back after a restart, refuses bad keys and sizes',
      () async {
        final s = FriendImageStore(dir);
        expect(await s.put('0123456789abcdef', _jpeg(100)), isTrue);
        expect(await s.put('../escape', _jpeg(100)), isFalse);
        expect(
          await s.put('0123456789abcde0', _jpeg(friendImageMaxBytes + 1)),
          isFalse,
        );
        final again = FriendImageStore(dir);
        expect(again.peek('0123456789abcdef'), isNull);
        expect(await again.read('0123456789abcdef'), _jpeg(100));
        expect(again.peek('0123456789abcdef'), isNotNull);
        expect(await again.read('0123456789abcde0'), isNull);
        expect(dir.listSync().map((e) => e.uri.pathSegments.last), [
          '0123456789abcdef.jpg',
        ]);
      },
    );

    test('at most maxFiles: the least recently used go', () async {
      final s = FriendImageStore(dir, maxFiles: 3);
      String key(int i) => i.toRadixString(16).padLeft(16, '0');
      for (var i = 0; i < 3; i++) {
        await s.put(key(i), _jpeg(50, fill: i));
        await File(
          '${dir.path}/${key(i)}.jpg',
        ).setLastModified(DateTime(2026, 1, 1 + i));
      }
      await s.put(key(9), _jpeg(50, fill: 9));
      final left = dir.listSync().map((e) => e.uri.pathSegments.last).toSet();
      expect(left, hasLength(3));
      expect(left, isNot(contains('${key(0)}.jpg')));
      expect(left, contains('${key(9)}.jpg'));
    });
  });

  testWidgets('the thumbnail is a 256 px square JPEG', (tester) async {
    final cover = File('test/fixtures/audio/cover.jpg').readAsBytesSync();
    // A wide picture: 600 × 300 PNG made by the engine.
    final wide = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(
        recorder,
      ).drawColor(const ui.Color(0xFF336699), ui.BlendMode.src);
      final image = await recorder.endRecording().toImage(600, 300);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      return png!.buffer.asUint8List();
    });
    for (final source in [cover, wide!]) {
      final thumb = await tester.runAsync(
        () => transcodeSquareThumbnail(source),
      );
      expect(thumb, isNotNull);
      expect(thumb!.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
      expect(thumb.length, lessThan(friendImageMaxBytes));
      final size = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(thumb);
        final f = (await codec.getNextFrame()).image;
        return (f.width, f.height);
      });
      // Never upscaled (the fixture cover is 16²); the wide one is cut to
      // its middle.
      expect(size, identical(source, cover) ? (16, 16) : (256, 256));
    }
    expect(
      await tester.runAsync(
        () => transcodeSquareThumbnail(Uint8List.fromList([1, 2, 3, 4])),
      ),
      isNull,
    );
  });

  group('two devices', () {
    late Directory dir;
    late SharedPreferences prefs;
    final coverBytes = _jpeg(3000, fill: 3);
    final saraHistoryCover = _jpeg(2000, fill: 4);
    final historyKey = friendImageKeyOf('a listen of yesterday');

    setUp(() async {
      SharedPreferences.setMockInitialValues(friendsOnPrefs);
      prefs = await SharedPreferences.getInstance();
      dir = await Directory.systemTemp.createTemp('friend_pics');
      // The test binding answers every request itself: these are real ones.
      final overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = overrides);
      // Pictures as they are: no engine in a plain test.
      FriendPictures.makeThumbnail = (b) async => b;
    });
    tearDown(() async {
      FriendPictures.makeThumbnail = transcodeSquareThumbnail;
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // A picture was still being written: the system empties the folder.
      }
    });

    Future<(ProviderContainer, _FakePlayback, RoomIdentity)> device(
      String name, {
      RoomIdentity? identity,
    }) async {
      final id = identity ?? await RoomIdentity.ephemeral();
      final playback = _FakePlayback();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackServiceProvider.overrideWithValue(playback),
          roomIdentityProvider.overrideWith((ref) async => id),
          roomSettingsControllerProvider.overrideWith(() => _Me(name)),
          currentServerIdProvider.overrideWithValue('srv'),
          ownServerIdProvider.overrideWithValue('srv'),
          friendsStoreFileProvider.overrideWith(
            (ref) async => File('${dir.path}/$name.json'),
          ),
          artworkBytesProvider(
            _track.track.toArtworkRef('srv')!,
          ).overrideWith((ref) async => coverBytes),
        ],
      );
      c.listen(friendsControllerProvider, (_, _) {});
      return (c, playback, id);
    }

    test('avatar and covers travel, and stay after a restart', () async {
      // Sara listened to something yesterday; its cover is in her store.
      final yesterday =
          DateTime.now().millisecondsSinceEpoch - Duration.millisecondsPerDay;
      await FriendStore(File('${dir.path}/Sara.json')).save(
        FriendData(
          myHistory: [
            FriendPlay(title: 'Ieri', atMs: yesterday, coverKey: historyKey),
          ],
        ),
      );
      await FriendImageStore(
        Directory('${dir.path}/Sara_images/covers'),
      ).put(historyKey, saraHistoryCover);

      final alexId = await RoomIdentity.ephemeral();
      final (alex, _, _) = await device('Alex', identity: alexId);
      final (sara, saraPlayer, saraId) = await device('Sara');
      FriendsController ctl(ProviderContainer c) =>
          c.read(friendsControllerProvider.notifier);
      FriendsState st(ProviderContainer c) => c.read(friendsControllerProvider);
      await _until(() => ctl(alex).nodePort > 0 && ctl(sara).nodePort > 0);
      await ctl(
        alex,
      ).sendRequest(RoomAddress('127.0.0.1', ctl(sara).nodePort), name: 'S');
      await _until(() => st(sara).data.incoming.isNotEmpty, what: 'request');
      await ctl(sara).accept(alexId.id);
      await _until(
        () =>
            st(alex).online.containsKey(saraId.id) &&
            st(sara).online.containsKey(alexId.id),
        what: 'friendship',
      );

      // Her history arrives with its cover key, and the cover follows.
      await _until(
        () => st(alex).data.friend(saraId.id)!.history.isNotEmpty,
        what: 'history',
      );
      expect(
        st(alex).data.friend(saraId.id)!.history.single.coverKey,
        historyKey,
      );
      Uint8List? historyCover;
      await _until(() {
        unawaited(
          ctl(alex).loadCover(historyKey).then((b) => historyCover = b),
        );
        return historyCover != null;
      }, what: 'history cover');
      expect(historyCover, saraHistoryCover);

      // She picks a picture: Alex gets its key and, once, its bytes.
      final picture = _jpeg(5000, fill: 9);
      await ctl(sara).setMyAvatar(picture);
      final avatarKey = friendImageKeyOfBytes(picture);
      expect(st(sara).data.myAvatarKey, avatarKey);
      await _until(
        () => st(alex).data.friend(saraId.id)!.avatarKey == avatarKey,
        what: 'avatar key',
      );
      Uint8List? avatar;
      await _until(() {
        unawaited(ctl(alex).loadAvatar(avatarKey).then((b) => avatar = b));
        return avatar != null;
      }, what: 'avatar bytes');
      expect(avatar, picture);

      // She plays a track: its cover (made from her artwork cache) follows.
      saraPlayer.current.add(_track);
      await _until(
        () => st(alex).online[saraId.id]?.nowPlaying?.coverKey != null,
        what: 'now playing',
      );
      final nowKey = st(alex).online[saraId.id]!.nowPlaying!.coverKey!;
      Uint8List? nowCover;
      await _until(() {
        unawaited(ctl(alex).loadCover(nowKey).then((b) => nowCover = b));
        return nowCover != null;
      }, what: 'now cover');
      expect(nowCover, coverBytes);

      // A picture too large to be one is never set.
      FriendPictures.makeThumbnail = (b) async =>
          _jpeg(friendImageMaxBytes + 10);
      await expectLater(
        ctl(sara).setMyAvatar(picture),
        throwsA(isA<FormatException>()),
      );
      expect(st(sara).data.myAvatarKey, avatarKey);
      FriendPictures.makeThumbnail = (b) async => b;

      // Both gone; Alex starts again alone: everything is on his disk.
      sara.dispose();
      // What changed a moment ago is written on the way out.
      await ctl(alex).flush();
      alex.dispose();
      final (alex2, _, _) = await device('Alex', identity: alexId);
      addTearDown(alex2.dispose);
      await _until(
        () => st(alex2).loaded && st(alex2).data.friends.isNotEmpty,
        what: 'reload',
      );
      final sara2 = st(alex2).data.friend(saraId.id)!;
      expect(sara2.avatarKey, avatarKey);
      expect(sara2.lastNowPlaying?.coverKey, nowKey);
      expect(await ctl(alex2).loadAvatar(avatarKey), picture);
      expect(await ctl(alex2).loadCover(nowKey), coverBytes);
      expect(await ctl(alex2).loadCover(historyKey), saraHistoryCover);
    });

    test('a removed picture is removed for friends too', () async {
      final alexId = await RoomIdentity.ephemeral();
      final (alex, _, _) = await device('Alex', identity: alexId);
      final (sara, _, saraId) = await device('Sara');
      addTearDown(alex.dispose);
      addTearDown(sara.dispose);
      FriendsController ctl(ProviderContainer c) =>
          c.read(friendsControllerProvider.notifier);
      FriendsState st(ProviderContainer c) => c.read(friendsControllerProvider);
      await _until(() => ctl(alex).nodePort > 0 && ctl(sara).nodePort > 0);
      await ctl(
        alex,
      ).sendRequest(RoomAddress('127.0.0.1', ctl(sara).nodePort), name: 'S');
      await _until(() => st(sara).data.incoming.isNotEmpty);
      await ctl(sara).accept(alexId.id);
      await _until(() => st(alex).online.containsKey(saraId.id));

      await ctl(sara).setMyAvatar(_jpeg(800));
      await _until(
        () => st(alex).data.friend(saraId.id)!.avatarKey != null,
        what: 'avatar',
      );
      await ctl(sara).removeMyAvatar();
      expect(st(sara).data.myAvatarKey, isNull);
      await _until(
        () => st(alex).data.friend(saraId.id)!.avatarKey == null,
        what: 'avatar removed',
      );
    });
  });
}
