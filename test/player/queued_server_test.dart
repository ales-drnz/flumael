// After a change of server the queue goes on: what the player offers for a
// track of the other server is asked of that one, or is not offered.

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/favourites/unsent_hearts.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/services/queued_servers.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_queue.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/shared/providers/favorites_repository.dart';
import 'package:flumael/shared/widgets/app_menu/entity_menu_button.dart';
import 'package:flumael/shared/widgets/app_menu/menu_items.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/no_unsent_hearts.dart';
import 'player_harness.dart';

class _Servers implements QueuedServers {
  _Servers(this.old);

  final MusicService? old;

  @override
  MusicService? serviceFor(PlayableTrack track) =>
      track.serverId == 'old' ? old : null;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  final queue = [
    for (final id in ['1', '2', '3']) track(id).copyWith(serverId: 'old'),
  ];
  late PlayerLibrary old;
  late PlayerLibrary now;

  setUp(() {
    old = PlayerLibrary()..answer.complete();
    now = PlayerLibrary()..answer.complete();
  });

  Future<PlayerHarness> pump(
    WidgetTester tester,
    Widget child, {
    bool reachable = true,
    List<PlayableTrack>? tracks,
  }) => pumpPlayer(
    tester,
    child,
    current: (tracks ?? queue).first,
    queue: tracks ?? queue,
    library: now,
    server: 'new',
    overrides: [
      queuedServersProvider.overrideWithValue(_Servers(reachable ? old : null)),
      unsentHeartsProvider.overrideWithValue(NoUnsentHearts()),
    ],
  );

  testWidgets('the heart is told to the server of the track', (tester) async {
    final h = await pump(tester, const Center(child: PlayingHeart()));
    await tester.tap(find.byType(PlayingHeart));
    await tester.pump(const Duration(seconds: 1));
    expect(old.favorites, [('1', true)]);
    expect(now.favorites, isEmpty);
    expect(find.byTooltip('Remove from favourites'), findsOneWidget);
    // Another song of this server may have the same id.
    expect(
      h.container.read(favoritesRepositoryProvider).effectiveFavorite('1'),
      isFalse,
    );
    await tester.tap(find.byType(PlayingHeart));
    await tester.pump(const Duration(seconds: 1));
    expect(old.favorites, [('1', true), ('1', false)]);
    await unmount(tester);
  });

  testWidgets('with no way to ask it, there is no heart', (tester) async {
    await pump(tester, const Center(child: PlayingHeart()), reachable: false);
    expect(find.byTooltip('Add to favourites'), findsNothing);
    await unmount(tester);
  });

  testWidgets('its menu is only about the player, and its pages are not '
      'offered', (tester) async {
    await pump(
      tester,
      const Column(children: [PlayingMenu(), PlayingTitle(album: true)]),
    );
    expect(find.byType(EntityMenuButton), findsNothing);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(
      [
        for (final i in tester.widgetList<AppMenuItem>(
          find.byType(AppMenuItem),
        ))
          i.label,
      ],
      ['Stop the music', 'How you are listening', 'Speed'],
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Artist'), findsOneWidget);
    expect(
      tester.widgetList<TextLink>(find.byType(TextLink)).map((l) => l.onTap),
      everyElement(isNull),
    );
    await unmount(tester);
  });

  group('"Save as playlist"', () {
    final save = find.byTooltip('Save as playlist');

    testWidgets('makes it where the songs are', (tester) async {
      await pump(tester, const PlayerQueue());
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'Trip');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(old.playlists.single.$2, ['1', '2', '3']);
      expect(now.playlists, isEmpty);
      await unmount(tester);
    });

    testWidgets('is not offered for songs of two servers', (tester) async {
      await pump(
        tester,
        const PlayerQueue(),
        tracks: [
          queue[0],
          track('4').copyWith(serverId: 'new'),
        ],
      );
      expect(save, findsNothing);
      await unmount(tester);
    });

    testWidgets('nor when their server cannot be asked', (tester) async {
      await pump(tester, const PlayerQueue(), reachable: false);
      expect(save, findsNothing);
      await unmount(tester);
    });
  });

  testWidgets('each of the artists of a song can be opened', (tester) async {
    final opened = <String>[];
    await pumpPlayer(
      tester,
      PageOpener(
        open: (page) => opened.add('${page.runtimeType}'),
        child: const PlayingTitle(),
      ),
      current: const PlayableTrack(
        track: MediaEntity(
          id: '1',
          name: 'Duet',
          type: MediaItemType.song,
          artist: 'Ada, Bea',
          artistId: 'ada',
          artistNames: ['Ada', 'Bea'],
        ),
        mediaId: 'm1',
        playSessionId: 'p',
        playbackSource: 'Streaming',
      ),
    );
    await tester.tap(find.text('Ada, Bea'));
    await tester.pumpAndSettle();
    // The one with an id is there; the catalogue knows nothing of the other.
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('Bea'), findsNothing);
    await tester.tap(find.text('Ada'));
    await tester.pumpAndSettle();
    expect(opened, ['ArtistPage']);
    await unmount(tester);
  });
}
