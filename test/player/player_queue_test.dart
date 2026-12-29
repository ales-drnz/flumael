// The queue, driven with a stub player: reordered by drag, keys and a
// screen reader, removed from, cleared and saved as a playlist, with the
// rows that leave folding away.

import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/widgets/player/player_queue.dart';
import 'package:flumael/player/widgets/player/queue_from.dart';
import 'package:flumael/player/widgets/player/queue_row.dart';
import 'package:flumael/player/widgets/player/upcoming_row.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flumael/shared/providers/library_playlists.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/remove_swipe.dart';
import 'package:flumael/shared/widgets/library/row_swipe.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/rebuilds.dart';
import 'player_harness.dart';

void main() {
  group('queue editing', () {
    final queue = [for (var i = 0; i < 6; i++) track('$i')];

    Future<PlayerHarness> pump(
      WidgetTester tester, {
      int index = 0,
      bool reduceMotion = false,
      PlayerLibrary? library,
    }) => pumpPlayer(
      tester,
      const PlayerQueue(),
      current: queue[index],
      queue: queue,
      snapshot: PlaybackSnapshot(queueIndex: index),
      reduceMotion: reduceMotion,
      library: library,
    );

    Finder rowOf(String id) => find.ancestor(
      of: find.text('Song $id'),
      matching: find.byType(RemoveSwipe),
    );

    /// Presses a row's × with a mouse, which is what shows it.
    Future<void> cross(WidgetTester tester, String id) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(rowOf(id)));
      await tester.pump();
      await tester.pump(FlumaelMotion.micro);
      final remove = find.descendant(
        of: rowOf(id),
        matching: find.byTooltip('Remove from queue'),
      );
      await mouse.moveTo(tester.getCenter(remove));
      await mouse.down(tester.getCenter(remove));
      await mouse.up();
      await mouse.removePointer();
    }

    testWidgets('for a finger a row has its handle, and no ×', (tester) async {
      await pump(tester);
      expect(find.byTooltip('Remove from queue'), findsNothing);
      final row = rowOf('2');
      final handle = find.descendant(
        of: row,
        matching: find.byIcon(AppIcons.drag_handle),
      );
      expect(tester.getRect(handle).right, tester.getRect(row).right - 16);
      expect(
        find.descendant(of: row, matching: find.text('3:20')),
        findsOneWidget,
      );
    });

    testWidgets('with a mouse the length gives its place to the × and the '
        'handle, and the name stands still', (tester) async {
      await pumpPlayer(
        tester,
        const PlayerQueue(),
        current: queue[0],
        queue: [
          queue[0],
          track('1', title: 'A name ' * 20),
          queue[2],
        ],
      );
      final row = find.byType(RemoveSwipe).first;
      Finder part(Finder what) => find.descendant(of: row, matching: what);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(4, 4));
      await tester.pumpAndSettle();
      final name = tester.getRect(part(find.textContaining('A name')));
      final length = part(find.text('3:20'));
      expect(tester.getRect(length).right, tester.getRect(row).right - 16);
      expect(find.byIcon(AppIcons.drag_handle), findsNothing);
      expect(find.byTooltip('Remove from queue'), findsNothing);

      double shown(Finder what) => tester
          .widget<Opacity>(
            find.ancestor(of: part(what), matching: find.byType(Opacity)).first,
          )
          .opacity;
      await mouse.moveTo(tester.getCenter(row));
      await tester.pumpAndSettle();
      expect(shown(find.byIcon(AppIcons.drag_handle)), 1);
      expect(shown(find.byIcon(AppIcons.close)), 1);
      expect(shown(find.text('3:20')), 0);
      expect(
        tester.getRect(part(find.byIcon(AppIcons.drag_handle))).right,
        tester.getRect(row).right - 16,
      );
      expect(tester.getRect(part(find.textContaining('A name'))), name);

      await mouse.moveTo(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(shown(find.text('3:20')), 1);
      expect(shown(find.byIcon(AppIcons.close)), 0);
      expect(find.byIcon(AppIcons.close).hitTestable(), findsNothing);

      // The keyboard's row shows them too.
      Focus.of(
        tester.element(part(find.textContaining('A name'))),
      ).requestFocus();
      await tester.pumpAndSettle();
      expect(shown(find.byIcon(AppIcons.close)), 1);
    });

    testWidgets('Alt+↓ keeps the focus on the moved row, press after press', (
      tester,
    ) async {
      final h = await pump(tester);
      // Focus the row of "Song 2" (the second upcoming track).
      // The row reads its title, artist and length (no label of its own).
      final row = find.descendant(
        of: rowOf('2'),
        matching: find.bySemanticsLabel(RegExp('^Song 2')),
      );
      Focus.of(tester.element(find.text('Song 2'))).requestFocus();
      await tester.pump();
      expect(row, findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pump();
      }
      // Three moves of the same track, each one slot further down (mpv's
      // pre-removal target: from q to q + 2).
      expect(h.player.calls, ['move 2 4', 'move 3 5', 'move 4 6']);
      // Shown where it went, before the player answered.
      final ys = [
        for (final id in ['1', '3', '4', '5', '2'])
          tester.getTopLeft(find.text('Song $id')).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      // And the focus is still on it.
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(
        find.descendant(
          of: rowOf('2'),
          matching: find.byWidget(focused.widget),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a colour on its way rebuilds no queue and no row of it', (
      tester,
    ) async {
      final field = ValueNotifier(const Color(0xFF1D3557));
      addTearDown(field.dispose);
      await pumpPlayer(
        tester,
        ValueListenableBuilder(
          valueListenable: field,
          builder: (_, color, child) =>
              TokenScope(tokens: FlumaelTokens.onField(color), child: child!),
          child: const PlayerQueue(),
        ),
        current: queue[0],
        queue: queue,
      );
      final builds = await rebuildsDuring(() async {
        field.value = const Color(0xFF39B8B0);
        await tester.pump();
      });
      expect(builds[QueueRow], greaterThan(0));
      expect(builds[PlayerQueue], isNull);
      expect(builds[UpcomingRow], isNull);
      expect(
        tester.widget<Text>(find.text('Song 2')).style!.color,
        FlumaelTokens.onField(field.value).ink,
      );
    });

    testWidgets('× removes a row at once; Delete removes the focused one', (
      tester,
    ) async {
      final h = await pump(tester);
      await cross(tester, '3');
      await tester.pump();
      expect(h.player.calls, ['remove 3']);
      // It folds away (see 'leaving rows'), then is gone.
      expect(rowOf('3'), findsNothing, reason: 'no longer a control');
      await tester.pumpAndSettle();
      expect(find.text('Song 3'), findsNothing);

      Focus.of(tester.element(find.text('Song 1'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect(h.player.calls, ['remove 3', 'remove 1']);
      await tester.pumpAndSettle();
      expect(find.text('Song 1'), findsNothing);
    });

    group('leaving rows fold away', () {
      double y(WidgetTester tester, String id) =>
          tester.getTopLeft(find.text('Song $id')).dy;

      testWidgets('×: the row shrinks and fades, the rows below follow', (
        tester,
      ) async {
        await pump(tester);
        final rowH = tester.getSize(rowOf('3')).height;
        final y4 = y(tester, '4');
        final y3 = y(tester, '3');
        await cross(tester, '3');
        await tester.pump();
        // Still drawn where it was, but out of reach.
        expect(find.text('Song 3'), findsOneWidget);
        expect(y(tester, '3'), y3);
        expect(find.bySemanticsLabel(RegExp('^Song 3')), findsNothing);

        await tester.pump(FlumaelMotion.swapOut ~/ 2);
        final mid = y(tester, '4');
        expect(mid, lessThan(y4), reason: 'the row below rises');
        expect(mid, greaterThan(y4 - rowH), reason: 'not in one jump');
        final fade = tester.widget<FadeTransition>(
          find
              .ancestor(
                of: find.text('Song 3'),
                matching: find.byType(FadeTransition),
              )
              .first,
        );
        expect(fade.opacity.value, inExclusiveRange(0, 1));

        await tester.pump(FlumaelMotion.swapOut);
        await tester.pump();
        expect(find.text('Song 3'), findsNothing);
        expect(y(tester, '4'), closeTo(y4 - rowH, 0.5));
        expect(tester.binding.hasScheduledFrame, isFalse);
      });

      testWidgets('the current track moving on leaves "up next" the same way', (
        tester,
      ) async {
        final h = await pump(tester);
        final y1 = tester.getTopLeft(rowOf('1')).dy;
        final y2 = y(tester, '2');
        h.player.publish(const PlaybackSnapshot(queueIndex: 1));
        await tester.pump();
        await tester.pump(FlumaelMotion.swapOut ~/ 2);
        // Song 1 is playing now: its row is folding, and Song 2 rises.
        expect(find.text('Song 1'), findsOneWidget);
        expect(y(tester, '2'), lessThan(y2));
        await tester.pump(FlumaelMotion.swapOut);
        await tester.pump();
        expect(find.text('Song 1'), findsNothing);
        expect(tester.getTopLeft(rowOf('2')).dy, y1);
      });

      testWidgets('reordering while a row leaves still moves the right one', (
        tester,
      ) async {
        final h = await pump(tester);
        await cross(tester, '1');
        await tester.pump();
        // Alt+↓ on Song 3 while Song 1 is still folding away: it is queue
        // entry 2 now (1 is gone), and moves one slot down.
        Focus.of(tester.element(find.text('Song 3'))).requestFocus();
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pump();
        expect(h.player.calls, ['remove 1', 'move 2 4']);
        await tester.pump(FlumaelMotion.swapOut);
        await tester.pump();
        final ys = [
          for (final id in ['2', '4', '3', '5']) y(tester, id),
        ];
        expect(ys, orderedEquals([...ys]..sort()));
      });

      testWidgets('a drag while a row leaves counts only the rows shown', (
        tester,
      ) async {
        final h = await pump(tester);
        final rowH = tester.getSize(rowOf('3')).height;
        await cross(tester, '1');
        await tester.pump();
        // Song 2 (queue entry 2) dragged by its handle below Song 3.
        final handle = find.descendant(
          of: rowOf('2'),
          matching: find.byIcon(AppIcons.drag_handle),
        );
        final g = await tester.startGesture(tester.getCenter(handle));
        await tester.pump(const Duration(milliseconds: 16));
        for (var i = 0; i < 10; i++) {
          await g.moveBy(Offset(0, rowH * 0.15));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
        await tester.pumpAndSettle();
        // Song 1 folded away above it while it was dragged, so the pointer
        // ended past Song 4: Song 2 (entry 1 once Song 1 is gone) goes
        // after it — mpv's pre-removal target 4 — and is shown there.
        expect(h.player.calls, ['remove 1', 'move 1 4']);
        expect(find.text('Song 1'), findsNothing);
        final ys = [
          for (final id in ['3', '4', '2', '5'])
            tester.getTopLeft(find.text('Song $id')).dy,
        ];
        expect(ys, orderedEquals([...ys]..sort()));
      });

      testWidgets('under reduce motion a row goes at once', (tester) async {
        final h = await pump(tester, reduceMotion: true);
        await cross(tester, '3');
        await tester.pump();
        expect(find.text('Song 3'), findsNothing);
        expect(h.player.calls, ['remove 3']);
      });
    });

    testWidgets('"Clear up next" clears at once, and can be undone', (
      tester,
    ) async {
      final h = await pump(tester);
      await tester.tap(find.byTooltip('Clear upcoming'));
      await tester.pump();
      expect(h.player.calls, ['clear']);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Undo'));
      await tester.pump();
      expect(h.player.calls, ['clear', 'restore m1,m2,m3,m4,m5 at 1 after m0']);
    });

    testWidgets('a guest is asked before clearing, and has no undo', (
      tester,
    ) async {
      final h = await pump(tester);
      h.player.beGuest();
      await tester.tap(find.byTooltip('Clear upcoming'));
      await tester.pumpAndSettle();
      expect(find.text('Clear upcoming songs?'), findsOneWidget);
      expect(h.player.calls, isEmpty);
      await tester.tap(find.text('Clear upcoming'));
      await tester.pumpAndSettle();
      expect(h.player.calls, ['clear']);
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('a guest that removes a row has no undo', (tester) async {
      final h = await pump(tester);
      h.player.beGuest();
      await cross(tester, '3');
      await tester.pumpAndSettle();
      expect(h.player.calls, ['remove 3']);
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('a removed row can be put back where it was', (tester) async {
      final h = await pump(tester);
      await cross(tester, '3');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Undo'));
      await tester.pump();
      expect(h.player.calls, ['remove 3', 'restore m3 at 3 after m2']);
    });

    testWidgets('a swipe removes a row', (tester) async {
      final h = await pump(tester);
      await tester.drag(rowOf('3'), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(h.player.calls, ['remove 3']);
      expect(find.text('Song 3'), findsNothing);
      expect(find.text('Song 4'), findsOneWidget);
    });

    group('a swipe', () {
      Future<TestGesture> pull(
        WidgetTester tester,
        String id,
        double by,
      ) async {
        final g = await tester.startGesture(tester.getCenter(rowOf(id)));
        // Past the slop, then the pull itself.
        await g.moveBy(const Offset(-20, 0));
        await g.moveBy(Offset(-by, 0));
        await tester.pump();
        return g;
      }

      testWidgets('two at once each fold, whatever goes above them', (
        tester,
      ) async {
        final h = await pump(tester);
        final a = await pull(tester, '2', 90);
        final b = await pull(tester, '4', 90);
        await a.up();
        await tester.pump();
        for (var i = 0; i < 80 && h.player.calls.isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(h.player.calls, ['remove 2']);
        await tester.pump();
        // Still under its finger, one place higher.
        expect(
          tester.widget<PulledGround>(find.byType(PulledGround)).armed,
          isTrue,
        );
        await b.up();
        await tester.pumpAndSettle();
        expect(h.player.calls, ['remove 2', 'remove 3']);
        expect(find.text('Song 4'), findsNothing);
        expect(find.text('Song 5'), findsOneWidget);
      });

      testWidgets('closed before its place has, the row is taken out all '
          'the same', (tester) async {
        final shown = ValueNotifier(true);
        addTearDown(shown.dispose);
        final h = await pumpPlayer(
          tester,
          ValueListenableBuilder(
            valueListenable: shown,
            builder: (_, on, _) => on ? const PlayerQueue() : const SizedBox(),
          ),
          current: queue[0],
          queue: queue,
        );
        await (await pull(tester, '3', 90)).up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(h.player.calls, isEmpty);
        shown.value = false;
        await tester.pump();
        expect(h.player.calls, ['remove m3 at 3']);
        await unmount(tester);
      });

      testWidgets('starting to play meanwhile, it is taken out too', (
        tester,
      ) async {
        final h = await pump(tester);
        await (await pull(tester, '1', 90)).up();
        await tester.pump();
        h.player.publish(const PlaybackSnapshot(queueIndex: 1));
        await tester.pumpAndSettle();
        expect(h.player.calls, ['remove m1 at 1']);
      });

      testWidgets('of a song queued twice leaves the other copy whole', (
        tester,
      ) async {
        await pumpPlayer(
          tester,
          const PlayerQueue(),
          current: queue[0],
          queue: [queue[0], queue[1], queue[2], queue[1]],
        );
        await tester.drag(rowOf('1').first, const Offset(-200, 0));
        await tester.pumpAndSettle();
        expect(find.text('Song 1'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Song 2')).dy,
          lessThan(tester.getTopLeft(find.text('Song 1')).dy),
        );
        expect(tester.getTopLeft(find.text('Song 1')).dx, greaterThan(0));
      });

      testWidgets('a drag by the handle keeps the swipe of the row', (
        tester,
      ) async {
        final h = await pump(tester);
        final handle = find.descendant(
          of: rowOf('2'),
          matching: find.byIcon(AppIcons.drag_handle),
        );
        final g = await tester.startGesture(tester.getCenter(handle));
        for (var i = 0; i < 6; i++) {
          await g.moveBy(const Offset(0, 14));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
        await tester.pumpAndSettle();
        expect(h.player.calls, hasLength(1));
        expect(h.player.calls.single, startsWith('move 2'));
        await tester.drag(rowOf('2'), const Offset(-200, 0));
        await tester.pumpAndSettle();
        expect(h.player.calls.last, startsWith('remove'));
        expect(find.text('Song 2'), findsNothing);
      });
    });

    testWidgets('a second × folds from the start to the end, once', (
      tester,
    ) async {
      await pump(tester);
      Future<void> remove(String id) => cross(tester, id);
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.text('Song 4'),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      await remove('2');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await remove('4');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump();
      // The first is gone, and the second went on from where it was.
      expect(find.text('Song 2'), findsNothing);
      expect(opacity(), lessThan(0.6));
      await tester.pumpAndSettle();
      expect(find.text('Song 4'), findsNothing);
    });

    group('a screen reader', () {
      Iterable<String?> actionsOf(SemanticsNode node) =>
          (node.getSemanticsData().customSemanticsActionIds ?? const []).map(
            (id) => CustomSemanticsAction.getAction(id)!.label,
          );

      /// The node with the row's own actions: the labelled one, or the
      /// nearest above it.
      SemanticsNode nodeOf(WidgetTester tester, String id) {
        SemanticsNode? node = tester.getSemantics(
          find.bySemanticsLabel(RegExp('^Song $id')),
        );
        while (!actionsOf(node!).contains('Remove from queue')) {
          node = node.parent;
        }
        return node;
      }

      testWidgets('moves and removes a row', (tester) async {
        final handle = tester.ensureSemantics();
        final h = await pump(tester);
        Future<void> act(String id, String action) async {
          final node = nodeOf(tester, id);
          node.owner!.performAction(
            node.id,
            SemanticsAction.customAction,
            CustomSemanticsAction.getIdentifier(
              CustomSemanticsAction(label: action),
            ),
          );
          await tester.pump();
        }

        await act('2', 'Move down');
        await act('4', 'Move up');
        await act('5', 'Remove from queue');
        // Song 2 went under Song 3, Song 4 then above it again.
        expect(h.player.calls, ['move 2 4', 'move 4 3', 'remove 5']);
        await tester.pumpAndSettle();
        handle.dispose();
      });

      testWidgets('is offered only the moves there is room for', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pump(tester);
        expect(actionsOf(nodeOf(tester, '1')), isNot(contains('Move up')));
        expect(actionsOf(nodeOf(tester, '1')), contains('Move down'));
        expect(actionsOf(nodeOf(tester, '5')), contains('Move up'));
        expect(actionsOf(nodeOf(tester, '5')), isNot(contains('Move down')));
        handle.dispose();
      });
    });

    testWidgets('a tap plays from a row, played or to come', (tester) async {
      final h = await pump(tester, index: 2);
      await tester.tap(find.text('Song 4'));
      expect(h.player.calls, ['skip 4']);
      // What already played is above the current track, one scroll away.
      expect(find.text('Song 1').hitTestable(), findsNothing);
      await tester.drag(find.text('Song 4'), const Offset(0, 300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Song 1'));
      expect(h.player.calls, ['skip 4', 'skip 1']);
    });

    testWidgets('opens on what comes next, the playing track left out', (
      tester,
    ) async {
      await pump(tester, index: 3);
      expect(tester.getTopLeft(find.text('Up next')).dy, lessThan(12));
      expect(find.text('Song 3'), findsNothing);
      expect(find.text('Song 4').hitTestable(), findsOneWidget);
      await tester.drag(find.text('Song 4'), const Offset(0, 400));
      await tester.pumpAndSettle();
      // The last one played stands nearest.
      final ys = [
        for (final s in ['Played', 'Song 0', 'Song 1', 'Song 2', 'Up next'])
          tester.getTopLeft(find.text(s).hitTestable()).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
    });

    testWidgets('on the last track it says nothing follows', (tester) async {
      await pump(tester, index: 5);
      expect(find.text('Up next'), findsOneWidget);
      expect(find.text('Nothing else'), findsOneWidget);
      expect(find.byTooltip('Clear upcoming'), findsNothing);
      expect(find.byTooltip('Save as playlist'), findsOneWidget);
    });

    testWidgets('what is done to it all stands at the end of its heading', (
      tester,
    ) async {
      await pump(tester);
      final title = tester.getRect(find.text('Up next'));
      final note = tester.getRect(find.textContaining('5 songs'));
      expect(note.left, closeTo(title.right + 12, 1));
      final save = tester.getRect(find.byTooltip('Save as playlist'));
      final clear = tester.getRect(find.byTooltip('Clear upcoming'));
      expect(save.right, lessThanOrEqualTo(clear.left));
      expect(clear.center.dy, closeTo(title.center.dy, 4));
      // The last glyph, not its box, ends where the rows do.
      final glyph = tester.getRect(find.byIcon(AppIcons.clear_all));
      expect(
        glyph.right,
        closeTo(tester.getRect(find.byType(QueueRow).first).right, 0.5),
      );
    });

    group('what it was started from', () {
      final album = QueueSource.of(
        const MediaEntity(
          id: 'al',
          name: 'Night drive',
          type: MediaItemType.playlist,
        ),
      )!;

      testWidgets('a finger opens it from the whole heading', (tester) async {
        final opened = <Widget>[];
        final h = await pumpPlayer(
          tester,
          PageOpener(open: opened.add, child: const PlayerQueue()),
          current: queue[0],
          queue: queue,
        );
        expect(find.byType(QueueFrom), findsNothing);
        h.container.read(queueSourceProvider.notifier).set(album);
        await tester.pump();
        expect(find.text('From Night drive'), findsOneWidget);
        final heading = tester.getRect(
          find
              .ancestor(
                of: find.byType(QueueFrom),
                matching: find.byType(GestureDetector),
              )
              .first,
        );
        expect(heading.height, greaterThanOrEqualTo(48));
        await tester.tapAt(tester.getCenter(find.text('Up next')));
        await tester.pump();
        expect(opened, hasLength(1));
        await unmount(tester);
      });

      testWidgets('is not said of another server, or once deleted', (
        tester,
      ) async {
        final h = await pump(tester);
        final source = h.container.read(queueSourceProvider.notifier);
        source.set(album.on('other'));
        await tester.pump();
        expect(find.byType(QueueFrom), findsNothing);
        source.set(album);
        await tester.pump();
        expect(find.byType(QueueFrom), findsOneWidget);
        h.container.read(deletedEntityIdsProvider.notifier).delete('al');
        await tester.pump();
        expect(find.byType(QueueFrom), findsNothing);
      });
    });

    group('save as playlist', () {
      Future<void> save(WidgetTester tester, String name) async {
        await tester.tap(find.byTooltip('Save as playlist'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText), name);
        await tester.pump();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
      }

      testWidgets('keeps the whole queue, in order', (tester) async {
        final library = PlayerLibrary();
        await pump(tester, library: library, index: 2);
        await save(tester, 'Evening');
        expect(library.playlists.single.$1, 'Evening');
        expect(library.playlists.single.$2, ['0', '1', '2', '3', '4', '5']);
        expect(find.textContaining('Evening'), findsOneWidget);
        expect(find.byType(EditableText), findsNothing);
      });

      testWidgets('the sidebar reads its playlists again', (tester) async {
        final library = _ListedLibrary();
        final h = await pumpPlayer(
          tester,
          const PlayerQueue(),
          current: queue.first,
          queue: queue,
          library: library,
          overrides: [isAuthenticatedProvider.overrideWithValue(true)],
        );
        // As the sidebar holds it.
        h.container.listen(libraryPlaylistsProvider, (_, _) {});
        await tester.pumpAndSettle();
        List<String> names() => [
          for (final p in h.container.read(libraryPlaylistsProvider).value!)
            p.name,
        ];
        expect(names(), isEmpty);
        await save(tester, 'Evening');
        expect(names(), ['Evening']);
      });

      testWidgets('a refusal is said under the field, which stays', (
        tester,
      ) async {
        await pump(tester, library: PlayerLibrary(fail: true));
        await save(tester, 'Evening');
        expect(find.textContaining('server down'), findsNothing);
        expect(
          find.textContaining("Couldn't create the playlist"),
          findsOneWidget,
        );
        expect(find.byType(EditableText), findsOneWidget);
      });
    });
  });
}

/// Lists the playlists made in it.
class _ListedLibrary extends PlayerLibrary {
  @override
  Future<List<MediaEntity>> getPlaylists({
    int startIndex = 0,
    int limit = 50,
    String? searchTerm,
    SortField? sortBy,
    bool descending = false,
    bool favoritesOnly = false,
  }) async => [
    if (startIndex == 0)
      for (final (name, _) in playlists)
        MediaEntity(id: name, name: name, type: MediaItemType.playlist),
  ];
}
