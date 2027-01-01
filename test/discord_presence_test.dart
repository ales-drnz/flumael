// What Flumael shows on Discord, against a Discord that is not there, that
// answers late, and that signs in with a linked account.

import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/services/discord/discord_account.dart';
import 'package:flumael/shared/services/discord/discord_activity.dart';
import 'package:flumael/shared/services/discord/discord_client.dart';
import 'package:flumael/shared/services/discord/discord_presence_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

PlayableTrack _track(String title, {String artist = 'Neon Harbour'}) =>
    PlayableTrack(
      track: MediaEntity(
        id: title,
        name: title,
        type: MediaItemType.song,
        artist: artist,
        durationTicks: 180 * 10000000,
      ),
      mediaId: 'm$title',
      playSessionId: 'p',
      playbackSource: 'Streaming',
    );

class _Player {
  final current = ValueStream<PlayableTrack?>(null);
  final snapshot = ValueStream<PlaybackSnapshot>(const PlaybackSnapshot());

  DiscordPlayerSource get source => DiscordPlayerSource(
    current: current,
    snapshot: snapshot,
    position: () => const Duration(seconds: 10),
  );

  void play(PlayableTrack t) {
    current.add(t);
    snapshot.add(const PlaybackSnapshot(playing: true));
  }
}

/// A Discord that takes what it is told, or is not there.
class _FakeClient implements DiscordClient {
  bool there = true;
  bool refusesAccount = false;
  bool refusesImages = false;
  Duration answersIn = Duration.zero;

  /// What reached Discord, null for a clear.
  final shown = <DiscordActivity?>[];
  final revoked = <String>[];
  int refreshed = 0;
  bool closed = false;
  Completer<DiscordTokens>? linking;

  @override
  bool signedIn = false;

  DiscordTokens tokens({Duration last = const Duration(days: 7)}) =>
      DiscordTokens(
        access: 'access$refreshed',
        refresh: 'refresh$refreshed',
        expires: DateTime.now().add(last),
      );

  @override
  Future<void> show(DiscordActivity activity) async {
    if (!there && !signedIn) throw const DiscordUnreachableException('away');
    if (refusesImages && activity.largeImage != null) {
      throw const DiscordException('Unable to resolve large image asset');
    }
    shown.add(activity);
    await Future<void>.delayed(answersIn);
  }

  @override
  void clear() => shown.add(null);

  @override
  Future<DiscordTokens> link() => (linking = Completer()).future;

  @override
  void cancelLink() {
    if (linking?.isCompleted ?? true) return;
    linking!.completeError(const DiscordException('aborted', cancelled: true));
  }

  @override
  Future<DiscordTokens> refresh(String refreshToken) async {
    if (refusesAccount) throw const DiscordException('no', refused: true);
    refreshed++;
    return tokens();
  }

  @override
  Future<void> revoke(String token) async => revoked.add(token);

  @override
  Future<void> signIn(String accessToken) async => signedIn = true;

  @override
  void signOut() => signedIn = false;

  @override
  void close() => closed = true;
}

Future<void> _until(bool Function() ok, {String? reason}) async {
  final end = DateTime.now().add(const Duration(seconds: 5));
  while (!ok()) {
    if (DateTime.now().isAfter(end)) fail('timed out: ${reason ?? ''}');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 80));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeClient discord;
  late int opened;
  late _Player player;
  late SharedPreferences prefs;
  late DiscordPresenceService service;

  DiscordPresenceService build({
    bool needsAccount = false,
    Duration renewEvery = const Duration(minutes: 1),
  }) => DiscordPresenceService(
    account: DiscordAccount(prefs, storage: const FlutterSecureStorage()),
    supported: true,
    needsAccount: needsAccount,
    open: (_) async {
      opened++;
      return discord;
    },
    retryDelays: const [Duration(milliseconds: 20)],
    renewEvery: renewEvery,
    debounce: const Duration(milliseconds: 5),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    discord = _FakeClient();
    opened = 0;
    player = _Player();
    service = build();
  });

  tearDown(() => service.dispose());

  test('a private session is private with no window too', () async {
    final container = ProviderContainer(
      overrides: [
        discordPresenceServiceProvider.overrideWithValue(service),
        discordSettingsControllerProvider.overrideWithBuild(
          (_, _) => const DiscordSettings(
            enabled: true,
            roomNames: false,
            age: DiscordAge.oldEnough,
          ),
        ),
        friendsControllerProvider.overrideWithBuild(
          (_, _) => const FriendsState(
            settings: FriendsSettings(privateSession: true),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    startDiscordPresence(container, player.source);
    player.play(_track('Undertow'));
    await _wait();
    expect([for (final a in discord.shown) ?a?.details], isEmpty);
  });

  test('off, Discord is not even looked for; switched on, it shows the track '
      'at once', () async {
    service.attach(player.source, enabled: false);
    player.play(_track('Undertow'));
    await _wait();
    expect(opened, 0);

    service.enable();
    await _until(() => discord.shown.isNotEmpty, reason: 'activity');
    expect(discord.shown.last!.details, 'Undertow');
  });

  test('a Discord opened after Flumael is found without a restart', () async {
    discord.there = false;
    service.attach(player.source, enabled: true);
    player.play(_track('Undertow'));
    await _wait();
    expect(discord.shown, isEmpty);

    discord.there = true;
    await _until(() => discord.shown.isNotEmpty, reason: 'activity');
    expect(opened, 1);
  });

  test('the same activity is not sent twice, but renewed in a while', () async {
    service.attach(player.source, enabled: true);
    player.play(_track('Undertow'));
    await _until(() => discord.shown.isNotEmpty);
    player.snapshot.add(const PlaybackSnapshot(playing: true, hasNext: true));
    await _wait();
    expect(discord.shown, hasLength(1));
    await service.dispose();

    discord = _FakeClient();
    service = build(renewEvery: const Duration(milliseconds: 30))
      ..attach(player.source, enabled: true);
    await _until(() => discord.shown.length > 2, reason: 'renewed');
  });

  test('a picture Discord does not find leaves the track showing, and is '
      'tried again', () async {
    discord.refusesImages = true;
    service = build(renewEvery: const Duration(milliseconds: 30))
      ..attach(player.source, enabled: true);
    player.play(_track('Undertow'));
    await _until(() => discord.shown.isNotEmpty, reason: 'without it');
    expect(discord.shown.last!.details, 'Undertow');
    expect(discord.shown.last!.largeImage, isNull);

    discord.refusesImages = false;
    await _until(() => discord.shown.last!.largeImage != null);
  });

  test(
    'turned off and on again during a write, it shows the track again',
    () async {
      discord.answersIn = const Duration(milliseconds: 60);
      service.attach(player.source, enabled: true);
      player.play(_track('Undertow'));
      await _until(() => discord.shown.isNotEmpty);
      await service.disable();
      service.enable();
      await _until(
        () => discord.shown.last != null,
        reason: 'shown after the clear',
      );
      expect(discord.shown.where((a) => a == null), isNotEmpty);
    },
  );

  test('a track change during a write is shown, not dropped', () async {
    discord.answersIn = const Duration(milliseconds: 60);
    service.attach(player.source, enabled: true);
    player.play(_track('First'));
    await _until(() => discord.shown.isNotEmpty);
    player.play(_track('Second'));
    await _until(() => discord.shown.last!.details == 'Second');
  });

  test('a private session clears the presence, the room goes after the '
      'title', () async {
    service.attach(player.source, enabled: true);
    player.play(_track('Undertow'));
    service.setExtras(const DiscordPresenceExtras(roomLine: 'con Marco'));
    await _until(() => discord.shown.isNotEmpty);
    expect(discord.shown.last!.details, 'Undertow, con Marco');
    expect(discord.shown.last!.state, 'Neon Harbour');

    service.setExtras(const DiscordPresenceExtras(hidden: true));
    await _until(() => discord.shown.last == null, reason: 'cleared');
  });

  test(
    'switched off, it takes the activity away and lets Discord go',
    () async {
      service.attach(player.source, enabled: true);
      player.play(_track('Undertow'));
      await _until(() => discord.shown.isNotEmpty);
      await service.disable();
      expect(discord.shown.last, isNull);
      expect(discord.closed, isTrue);
    },
  );

  group('the linked account', () {
    Future<void> linked() async {
      final done = service.link();
      await _until(() => discord.linking != null);
      discord.linking!.complete(discord.tokens());
      await done;
    }

    test('where it is needed, nothing shows before it', () async {
      service = build(needsAccount: true)..attach(player.source, enabled: true);
      player.play(_track('Undertow'));
      await _wait();
      expect(discord.shown, isEmpty);

      await linked();
      expect(service.account.state.value, DiscordLink.linked);
      await _until(() => discord.shown.isNotEmpty);
      expect(discord.signedIn, isTrue);
    });

    test('elsewhere the Discord of the device serves while it is linked, and '
        'giving up leaves none', () async {
      service.attach(player.source, enabled: true);
      final done = expectLater(
        service.link(),
        throwsA(isA<DiscordException>().having((e) => e.cancelled, '', isTrue)),
      );
      await _until(() => discord.linking != null);
      player.play(_track('Undertow'));
      await _until(() => discord.shown.isNotEmpty);
      await service.cancelLink();
      await done;
      expect(service.account.state.value, DiscordLink.none);
    });

    test(
      'it is kept for the next launch, and old tokens are renewed',
      () async {
        service.attach(player.source, enabled: true);
        final done = service.link();
        await _until(() => discord.linking != null);
        discord.linking!.complete(
          discord.tokens(last: const Duration(hours: 2)),
        );
        await done;
        await service.dispose();

        discord = _FakeClient();
        service = build()..attach(player.source, enabled: true);
        player.play(_track('Undertow'));
        await _until(() => discord.shown.isNotEmpty);
        expect(discord.refreshed, 1);
        final kept = await const FlutterSecureStorage().readAll();
        expect(kept.values.single, contains('refresh1'));
      },
    );

    test('withdrawn at Discord, it is forgotten here', () async {
      service.attach(player.source, enabled: true);
      final done = service.link();
      await _until(() => discord.linking != null);
      discord.linking!.complete(discord.tokens(last: Duration.zero));
      discord.refusesAccount = true;
      await done;
      player.play(_track('Undertow'));
      await _until(() => service.account.state.value == DiscordLink.none);
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
      await _until(() => discord.shown.isNotEmpty, reason: 'shown locally');
    });

    test('unlinked, nothing of it stays', () async {
      service.attach(player.source, enabled: true);
      await linked();
      await service.unlink();
      expect(discord.signedIn, isFalse);
      expect(discord.revoked, ['refresh0']);
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
      expect(prefs.getBool(DiscordAccount.linkedPrefKey), isNull);
    });

    test('it can be taken away with the presence off', () async {
      service.attach(player.source, enabled: true);
      await linked();
      await service.disable();
      discord.closed = false;
      await service.unlink();
      expect(discord.revoked, ['refresh0']);
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
      expect(service.account.state.value, DiscordLink.none);
      expect(discord.closed, isTrue);
    });

    test('its tokens stay out of a log', () {
      expect('${discord.tokens()}', isNot(contains('access0')));
    });
  });

  group('activityFor', () {
    final t = _track('Undertow');
    test('nothing while paused or without a track', () {
      expect(
        DiscordPresenceService.activityFor(
          item: t,
          playing: false,
          position: Duration.zero,
          extras: DiscordPresenceExtras.none,
        ),
        isNull,
      );
      expect(
        DiscordPresenceService.activityFor(
          item: null,
          playing: true,
          position: Duration.zero,
          extras: DiscordPresenceExtras.none,
        ),
        isNull,
      );
    });

    test('nothing in a private session', () {
      expect(
        DiscordPresenceService.activityFor(
          item: t,
          playing: true,
          position: Duration.zero,
          extras: const DiscordPresenceExtras(hidden: true, roomLine: 'x'),
        ),
        isNull,
      );
    });

    test('times from the position and the duration', () {
      final now = DateTime(2026, 10, 6, 12);
      final a = DiscordPresenceService.activityFor(
        item: t,
        playing: true,
        position: const Duration(seconds: 30),
        extras: DiscordPresenceExtras.none,
        now: now,
      )!;
      expect(a.start, now.subtract(const Duration(seconds: 30)));
      expect(a.end, a.start.add(const Duration(minutes: 3)));
      expect(a.state, 'Neon Harbour');
      // Flumael's icon on the card, the album on hover.
      expect(a.largeImage, DiscordPresenceService.iconKey);
      expect(a.largeText, 'Flumael');
    });
  });

  group('badge and button', () {
    final t = _track('Undertow');
    DiscordActivity show(DiscordPresenceExtras e) =>
        DiscordPresenceService.activityFor(
          item: t,
          playing: true,
          position: Duration.zero,
          extras: e,
        )!;

    test('the source badge and the button to the project reach Discord', () {
      final a = show(
        const DiscordPresenceExtras(
          badge: 'plex',
          badgeText: 'Plex',
          repoButton: 'Flumael su GitHub',
        ),
      );
      expect(a.smallImage, 'plex');
      expect(a.smallText, 'Plex');
      expect(a.buttons, [
        (label: 'Flumael su GitHub', url: DiscordPresenceService.repoUrl),
      ]);
    });

    test('in the dark theme both pictures are the dark ones', () {
      final a = show(const DiscordPresenceExtras(badge: 'room', dark: true));
      expect(a.largeImage, 'flumael_dark');
      expect(a.smallImage, 'room_dark');
      expect(
        show(
          const DiscordPresenceExtras(dark: true),
        ).showsSameAs(show(DiscordPresenceExtras.none)),
        isFalse,
      );
    });

    test('a badge that is not an uploaded asset is not sent', () {
      expect(show(const DiscordPresenceExtras(badge: 'x')).smallImage, isNull);
      expect(show(DiscordPresenceExtras.none).buttons, isEmpty);
    });

    test('texts keep to the lengths Discord takes, two buttons at most', () {
      final a = DiscordActivity(
        details: 'x',
        state: 'y' * 200,
        start: DateTime(2026),
        buttons: [
          for (var i = 0; i < 3; i++) (label: 'L' * 40, url: 'https://a.b'),
        ],
      );
      expect(a.details.runes, hasLength(2));
      expect(a.state.runes, hasLength(128));
      expect(a.buttons, hasLength(2));
      expect(a.buttons.first.label, 'L' * 32);
    });

    test('every server type has its asset, the local folder in words', () {
      final it = lookupAppLocalizations(const Locale('it'));
      for (final type in ['plex', 'jellyfin', 'samba', 'local']) {
        final (key, text) = discordSourceBadge(it, type);
        expect(DiscordPresenceService.assetKeys, contains(key), reason: type);
        expect(text, isNotEmpty);
      }
      expect(discordSourceBadge(it, 'local').$2, 'Cartella locale');
      expect(discordSourceBadge(it, null), (null, null));
      expect(DiscordPresenceService.assetKeys, contains('room'));
    });

    test('every asset key has its PNG to upload, named by the key', () {
      for (final key in [
        ...DiscordPresenceService.assetKeys,
        DiscordPresenceService.iconKey,
      ]) {
        for (final look in ['', DiscordPresenceService.darkSuffix]) {
          expect(
            File('tool/discord-assets/$key$look.png').existsSync(),
            isTrue,
            reason: '$key$look',
          );
        }
      }
    });
  });

  group('the room line', () {
    final it = lookupAppLocalizations(const Locale('it'));
    RoomMember m(String id, String name, {bool host = false}) =>
        RoomMember(id: id, name: name, color: 0, device: 'PC', isHost: host);

    test('nothing outside a room or alone in one', () {
      expect(discordRoomLine(it, null, names: true), isNull);
      final alone = discordRoomPeople(
        hostMembers: [m('a', 'Alex', host: true)],
        guestMembers: null,
        guestMemberId: null,
      );
      expect(discordRoomLine(it, alone, names: false), isNull);
    });

    test('a host counts everyone, itself included; names only on request', () {
      final p = discordRoomPeople(
        hostMembers: [
          m('a', 'Alex', host: true),
          m('m', 'Marco'),
          m('g', 'Giulia'),
        ],
        guestMembers: null,
        guestMemberId: null,
      );
      expect(discordRoomLine(it, p, names: false), 'in stanza, 3 persone');
      expect(discordRoomLine(it, p, names: true), 'con Marco e Giulia');
    });

    test('a guest names the others, the host included, never itself', () {
      final p = discordRoomPeople(
        hostMembers: null,
        guestMembers: [
          m('g', 'Giulia', host: true),
          m('me', 'Alex'),
          m('s', 'Sara'),
          m('l', 'Luca'),
          m('k', 'Kai'),
        ],
        guestMemberId: 'me',
      );
      expect(discordRoomLine(it, p, names: true), 'con Giulia, Sara e altri 2');
      expect(discordRoomLine(it, p, names: false), 'in stanza, 5 persone');
    });
  });
}
