// The docked column between its cover and a page: one transport that goes from
// one place to the other, and pages that end in the surface's colour.

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/room/room_protocol.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_controls.dart';
import 'package:flumael/player/widgets/player/more_below.dart';
import 'package:flumael/player/widgets/player/player_column.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/player/widgets/player/player_progress.dart';
import 'package:flumael/player/widgets/player/player_queue.dart';
import 'package:flumael/player/widgets/player/player_track.dart';
import 'package:flumael/player/widgets/player/queue_drop.dart';
import 'package:flumael/player/widgets/player/queue_row.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/selectable_track_row.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/rebuilds.dart';
import '../helpers/turned_round.dart';
import 'player_harness.dart';

final _queue = [for (var i = 1; i <= 30; i++) track('$i')];

class _Held extends StatefulWidget {
  const _Held();

  @override
  State<_Held> createState() => _HeldState();
}

class _HeldState extends State<_Held> {
  PlayerView view = PlayerView.cover;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topRight,
    child: SizedBox(
      width: 380,
      child: PlayerColumn(
        view: view,
        onOpen: (_) {},
        onView: (v) => setState(() => view = v),
      ),
    ),
  );
}

Future<PlayerHarness> _pump(WidgetTester tester, {bool reduceMotion = false}) =>
    pumpPlayer(
      tester,
      const _Held(),
      current: _queue[0],
      queue: _queue,
      size: const Size(1280, 900),
      reduceMotion: reduceMotion,
    );

void main() {
  group('songs held over it', () {
    const songs = [
      MediaEntity(id: 'x', name: 'X', type: MediaItemType.song),
      MediaEntity(id: 'y', name: 'Y', type: MediaItemType.song),
    ];

    /// Holds [data] over the player, at [at] of the row [title].
    Future<(PlayerHarness, TestGesture)> hold(
      WidgetTester tester,
      Object data,
      String title, {
      double at = -8,
      bool paged = false,
      RoomControls room = const RoomControls(),
    }) async {
      final h = await pumpPlayer(
        tester,
        Stack(
          children: [
            const _Held(),
            Align(
              alignment: Alignment.topLeft,
              child: Draggable<Object>(
                data: data,
                dragAnchorStrategy: pointerDragAnchorStrategy,
                feedback: const SizedBox(),
                child: const Text('songs'),
              ),
            ),
          ],
        ),
        current: _queue[0],
        queue: _queue,
        size: const Size(1280, 900),
        overrides: [roomControlsProvider.overrideWithValue(room)],
      );
      if (paged) {
        await tester.tap(find.byTooltip('Queue'));
        await tester.pumpAndSettle();
      }
      final drag = await tester.startGesture(
        tester.getCenter(find.text('songs')),
      );
      await drag.moveBy(const Offset(30, 0));
      await drag.moveTo(tester.getCenter(find.text(title)) + Offset(0, at));
      await tester.pumpAndSettle();
      return (h, drag);
    }

    for (final paged in [false, true]) {
      testWidgets('open a gap where they land, and can be taken back'
          '${paged ? ', on the page too' : ''}', (tester) async {
        final (h, drag) = await hold(
          tester,
          const DraggedTracks(songs),
          'Song 3',
          paged: paged,
        );
        if (!paged) expect(find.text('Add to queue'), findsOneWidget);
        // Held still, the gap stays under the pointer.
        expect(h.container.read(queueDropProvider), 1);
        final second = tester.getRect(find.byType(QueueSlot).at(0));
        final third = tester.getRect(find.byType(QueueSlot).at(1));
        expect(third.height - second.height, closeTo(QueueSlot.gap, 1));
        await drag.up();
        await tester.pumpAndSettle();
        expect(h.player.calls, ['next x,y after m2']);
        expect(h.container.read(queueDropProvider), isNull);
        await tester.tap(find.text('Undo'));
        expect(h.player.calls.last, 'take back x,y after m2');
        await tester.pumpAndSettle();
        await unmount(tester);
      });
    }

    testWidgets('over the cover they come next', (tester) async {
      final (h, drag) = await hold(
        tester,
        const DraggedTracks(songs),
        'Song 3',
      );
      await drag.moveTo(tester.getCenter(find.byType(PlayingCover)));
      await tester.pumpAndSettle();
      expect(h.container.read(queueDropProvider), 0);
      await drag.up();
      await tester.pumpAndSettle();
      expect(h.player.calls, ['next x,y']);
      await unmount(tester);
    });

    testWidgets("in someone's room only its own, from who may add, and to the "
        'end', (tester) async {
      const may = RoomControls(guest: true);
      for (final (data, room, place) in [
        (const DraggedTracks(songs), may, null),
        (
          const DraggedTracks(songs, host: true),
          const RoomControls(
            guest: true,
            permissions: RoomPermissions.listenOnly,
          ),
          null,
        ),
        (const DraggedTracks(songs, host: true), may, 29),
      ]) {
        final (h, drag) = await hold(tester, data, 'Song 3', room: room);
        expect(h.container.read(queueDropProvider), place);
        await drag.up();
        await tester.pumpAndSettle();
        expect(h.player.calls, [if (place != null) 'last x,y']);
        expect(find.text('Undo'), findsNothing);
        await unmount(tester);
      }
    });
  });

  testWidgets('one transport and one bar all the way, there and back', (
    tester,
  ) async {
    final h = await _pump(tester);
    final transport = find.byType(PlayerTransport);
    final open = tester.getRect(transport);
    for (final down in [true, false]) {
      await tester.tap(find.byTooltip('Queue'));
      await tester.pump();
      var last = tester.getRect(transport).top;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byType(PlayerProgress), findsOneWidget);
        final top = tester.getRect(transport).top;
        expect(down ? top - last : last - top, greaterThanOrEqualTo(-1));
        last = top;
      }
      // On the way it answers where it is.
      await tester.tap(find.byTooltip('Next song'));
      await tester.pumpAndSettle();
      expect(find.byType(PlayerQueue), down ? findsOneWidget : findsNothing);
    }
    expect(h.player.calls, ['next', 'next']);
    expect(tester.getRect(transport), open);
    await unmount(tester);
  });

  testWidgets('the cover is never over a name that shows', (tester) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Queue'));
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final names = find.byWidgetPredicate(
        (w) => w is PlayingTitle && w.centred,
      );
      final fade = tester.widget<FadeTransition>(
        find.ancestor(of: names, matching: find.byType(FadeTransition)).first,
      );
      if (fade.opacity.value == 0) continue;
      expect(
        tester.getRect(find.byType(PlayingCover)).right,
        lessThanOrEqualTo(tester.getRect(names).left),
      );
    }
    await tester.pumpAndSettle();
    await unmount(tester);
  });

  testWidgets('beside the small cover a long title stays in its height', (
    tester,
  ) async {
    final h = await _pump(tester);
    h.current.value = track(
      'long',
      title: 'A Very Long Title That Does Not Fit On One Line Beside It',
    );
    await tester.tap(find.byTooltip('Queue'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final names = find.byWidgetPredicate((w) => w is PlayingTitle && w.centred);
    final byline = find.descendant(
      of: names,
      matching: find.byType(TrackByline),
    );
    expect(
      tester.getRect(byline).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(PlayingCover)).bottom + 0.5),
    );
    await unmount(tester);
  });

  testWidgets('under reduce motion everything is there at once', (
    tester,
  ) async {
    await _pump(tester, reduceMotion: true);
    await tester.tap(find.byTooltip('Queue'));
    await tester.pump();
    final there = tester.getRect(find.byType(PlayerTransport));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(PlayerTransport)), there);
    await unmount(tester);
  });

  testWidgets('a held row keeps the player\'s colours, one tone nearer', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Queue'));
    await tester.pumpAndSettle();
    final tokens = FlumaelTokens.read(tester.element(find.byType(PlayerQueue)));
    final g = await tester.startGesture(
      tester.getCenter(find.byIcon(AppIcons.drag_handle).at(1)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await g.moveBy(const Offset(0, 40));
    await tester.pump(const Duration(milliseconds: 200));
    final held = tester
        .widgetList<QueueRow>(find.byType(QueueRow))
        .where((r) => r.color != null);
    expect(held.single.color, tokens.surfaceContainerHighest);
    await g.up();
    await tester.pumpAndSettle();
    await unmount(tester);
  });

  testWidgets('a page fades at its foot only while more follows', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Queue'));
    await tester.pumpAndSettle();
    double foot() {
      final box = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(MoreBelow),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    (w.decoration as BoxDecoration?)?.gradient != null,
              ),
            )
            .last,
      );
      return (box.decoration! as BoxDecoration).gradient!.colors.first.a;
    }

    expect(foot(), 1);
    await tester.drag(find.byType(PlayerQueue), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(foot(), 0);
    await unmount(tester);
  });

  testWidgets('the cover is one picture on its way, and small at its end', (
    tester,
  ) async {
    await _pump(tester);
    await tester.pumpAndSettle();
    final cover = find.descendant(
      of: find.byType(PlayingCover),
      matching: find.byType(TrackCover),
    );
    double made() => tester.widget<TrackCover>(cover).size;
    double shown() => tester.getRect(find.byType(PlayingCover)).width;
    final (open, full) = (made(), shown());
    expect(full, open);
    await tester.tap(find.byTooltip('Queue'));
    await tester.pump();
    final builds = await rebuildsDuring(
      () => pumpFrames(tester, const Duration(milliseconds: 100)),
    );
    expect(builds[PlayingCover], isNull);
    expect(made(), open);
    expect(shown(), inExclusiveRange(56, full));
    await tester.pumpAndSettle();
    expect((made(), shown()), (56, 56));
    await unmount(tester);
  });

  testWidgets('called back half way, the turn keeps its speed', (tester) async {
    await _pump(tester);
    double top() => tester.getRect(find.byType(PlayerTransport)).top;
    final open = top();
    await tester.tap(find.byTooltip('Queue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await expectKeepsItsSpeed(
      tester,
      top,
      () => tester.tap(find.byTooltip('Queue')),
    );
    await tester.pumpAndSettle();
    expect(top(), open);
    await unmount(tester);
  });
}
