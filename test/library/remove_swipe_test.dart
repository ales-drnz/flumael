// A row a finger takes out of its list: the pull, the way out, the question,
// and what stops it.
import 'dart:async';

import 'package:flumael/infrastructure/downloads/offline_songs_controller.dart';
import 'package:flumael/infrastructure/downloads/offline_songs_models.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/widgets/library/leaving_rows.dart';
import 'package:flumael/shared/widgets/library/remove_swipe.dart';
import 'package:flumael/shared/widgets/library/row_swipe.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/storage/offline_tracks_page.dart';
import 'package:flumael/views/settings/pages/storage/widgets/offline_rows.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'library_harness.dart';

/// Three rows, each of which a finger takes out.
class _List extends StatefulWidget {
  final Future<bool> Function()? confirm;
  final bool reduced;

  const _List({this.confirm, this.reduced = false});

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  final rows = ['a', 'b', 'c'];

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: widget.reduced),
    child: ListView(
      children: [
        for (final r in rows)
          RemoveSwipe(
            key: ValueKey(r),
            corners: BorderRadius.circular(FlumaelShape.l),
            gap: const EdgeInsets.only(bottom: FlumaelTokens.segmentGap),
            confirm: widget.confirm,
            onRemoved: () => setState(() => rows.remove(r)),
            child: ColoredBox(
              color: const Color(0xFFEEEEEE),
              child: SizedBox(
                height: 60,
                width: double.infinity,
                child: Text(r),
              ),
            ),
          ),
      ],
    ),
  );
}

void main() {
  final b = find.byKey(const ValueKey('b'));
  double x(WidgetTester tester) => tester.getTopLeft(find.text('b')).dx;

  Future<void> pump(WidgetTester tester, Widget child) =>
      pumpLibrary(tester, child, size: const Size(390, 844));

  /// Pulled by [by] once past the slop, and still held.
  Future<TestGesture> pull(WidgetTester tester, double by) async {
    final g = await tester.startGesture(tester.getCenter(b));
    await g.moveBy(const Offset(-20, 0));
    await g.moveBy(Offset(-by, 0));
    await tester.pump();
    return g;
  }

  List<String> haptics(WidgetTester tester) {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add('${call.arguments}');
        }
        return null;
      },
    );
    return calls;
  }

  testWidgets('the ground is the error role, 2 from the row, with one tick', (
    tester,
  ) async {
    final ticks = haptics(tester);
    await pump(tester, const _List());
    final g = await pull(tester, 60);
    final t = FlumaelTokens.of(tester.element(b));
    PulledGround ground() => tester.widget(find.byType(PulledGround));
    expect(x(tester), -60);
    expect(ground().on, (t.error, t.onError));
    expect(ground().armed, isFalse);
    expect(ticks, isEmpty);
    final box = tester.getRect(find.byType(PulledGround));
    expect(box.left, 390 - 60 + FlumaelTokens.segmentGap);
    expect(box.right, 390);
    expect(ground().corners.topRight, const Radius.circular(FlumaelShape.l));
    expect(ground().corners.topLeft, const Radius.circular(FlumaelShape.xs));
    await g.moveBy(const Offset(-12, 0));
    await tester.pump();
    expect(ground().armed, isTrue);
    expect(ticks, hasLength(1));
    await g.moveBy(const Offset(-24, 0));
    await tester.pump();
    expect(x(tester), closeTo(-80, 0.01), reason: 'a third past it');
    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('b'), findsNothing);
  });

  testWidgets('let go before, it comes back; caught, it stays under the '
      'finger', (tester) async {
    await pump(tester, const _List());
    final g = await pull(tester, 60);
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final at = x(tester);
    expect(at, inExclusiveRange(-60, 0));
    final again = await tester.startGesture(tester.getCenter(b));
    await again.moveBy(const Offset(-20, 0));
    await again.moveBy(const Offset(-5, 0));
    await tester.pump();
    expect(x(tester), closeTo(at - 5, 0.01));
    await again.up();
    await tester.pumpAndSettle();
    expect(x(tester), 0);
  });

  testWidgets('let go after, it leaves to the left, then its place folds', (
    tester,
  ) async {
    await pump(tester, const _List());
    final c = tester.getTopLeft(find.text('c')).dy;
    final g = await pull(tester, 80);
    await g.up();
    await tester.pump();
    var before = x(tester);
    for (
      var i = 0;
      i < 200 && find.byType(LeavingRow).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.text('b').evaluate().isEmpty) break;
      expect(x(tester), lessThanOrEqualTo(before));
      before = x(tester);
      expect(tester.getTopLeft(find.text('c')).dy, c);
    }
    expect(before, lessThan(-300));
    await tester.pump(FlumaelMotion.swapOut ~/ 2);
    expect(tester.getTopLeft(find.text('c')).dy, inExclusiveRange(c - 62, c));
    await tester.pump(FlumaelMotion.swapOut);
    await tester.pump();
    expect(tester.getTopLeft(find.text('c')).dy, c - 62);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('to the right, up and down, or by a mouse it does nothing', (
    tester,
  ) async {
    await pump(tester, const _List());
    await tester.drag(b, const Offset(200, 0));
    await tester.pumpAndSettle();
    await tester.drag(b, const Offset(-10, 200));
    await tester.pumpAndSettle();
    await tester.drag(b, const Offset(-200, 0), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(x(tester), 0);
    expect(find.byType(RemoveSwipe), findsNWidgets(3));
  });

  testWidgets('it waits for the answer; a no sends it back, a yes away', (
    tester,
  ) async {
    var answer = Completer<bool>();
    await pump(tester, _List(confirm: () => answer.future));
    await (await pull(tester, 120)).up();
    await tester.pumpAndSettle();
    expect(x(tester), closeTo(-RowPull.threshold, 0.5));
    // Out of reach meanwhile.
    await tester.dragFrom(
      tester.getCenter(find.text('c')) - const Offset(0, 62),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    expect(x(tester), closeTo(-RowPull.threshold, 0.5));
    answer.complete(false);
    await tester.pumpAndSettle();
    expect(x(tester), 0);

    answer = Completer<bool>();
    await (await pull(tester, 120)).up();
    await tester.pumpAndSettle();
    answer.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('b'), findsNothing);
  });

  testWidgets('under reduce motion it follows the finger, then goes at once', (
    tester,
  ) async {
    await pump(tester, const _List(reduced: true));
    var g = await pull(tester, 50);
    expect(x(tester), -50);
    await g.up();
    await tester.pump();
    expect(x(tester), 0);
    g = await pull(tester, 90);
    await g.up();
    await tester.pump();
    expect(find.text('b'), findsNothing);
  });

  testWidgets('a downloaded song asks first', (tester) async {
    var deleted = 0;
    await pump(
      tester,
      ListView(
        children: [
          OfflineTrackRow(
            serverId: 's1',
            track: OfflineTrack(
              metadata: const MediaEntity(
                id: 't1',
                name: 'Undertow',
                type: MediaItemType.song,
                indexNumber: 1,
              ),
              sizeBytes: 1000,
            ),
            place: RowPlace.last,
            onDelete: () => deleted++,
          ),
        ],
      ),
    );
    final row = find.byType(OfflineTrackRow);
    await tester.drag(row, const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(deleted, 0);
    await tester.drag(row, const Offset(-150, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(deleted, 1);
  });

  testWidgets('on its page a deleted song folds once and is gone', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      const OfflineTracksPage(serverId: 's', serverName: 'Home'),
      size: const Size(390, 844),
      overrides: [offlineSongsControllerProvider('s').overrideWith(_Songs.new)],
    );
    await tester.tap(find.text('Glass'));
    await tester.pumpAndSettle();
    final below = tester.getTopLeft(find.text('Low Tide')).dy;
    await tester.drag(find.text('Undertow'), const Offset(-150, 0));
    await tester.pumpAndSettle();
    addTearDown(_Songs.deleted.clear);
    await tester.tap(find.text('Remove'));
    var y = below;
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = tester.getTopLeft(find.text('Low Tide')).dy;
      expect(now, lessThanOrEqualTo(y), reason: 'it only rises');
      y = now;
    }
    expect(y, lessThan(below - 40));
    expect(find.text('Undertow'), findsNothing);
  });

  testWidgets('closed during the fold, or before it, the page has deleted '
      'the song', (tester) async {
    for (final wait in [16, 480]) {
      final shown = ValueNotifier(true);
      await pumpLibrary(
        tester,
        ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, on, _) => on
              ? const OfflineTracksPage(serverId: 's', serverName: 'Home')
              : const SizedBox(),
        ),
        size: const Size(390, 844),
        overrides: [
          offlineSongsControllerProvider('s').overrideWith(_Songs.new),
        ],
      );
      await tester.tap(find.text('Glass'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Undertow'), const Offset(-150, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      for (var i = 0; i < wait ~/ 16; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (find.byType(LeavingRow).evaluate().isNotEmpty) break;
      }
      expect(_Songs.deleted, isEmpty);
      shown.value = false;
      await settle(tester);
      expect(_Songs.deleted, ['t1']);
      _Songs.deleted.clear();
      shown.dispose();
    }
  });
}

class _Songs extends OfflineSongsController {
  @override
  Future<List<ArtistGroup>> build(String serverId) async =>
      _with([('t1', 'Undertow'), ('t2', 'Low Tide')]);

  static final deleted = <String>[];

  static List<ArtistGroup> _with(List<(String, String)> songs) => [
    ArtistGroup(
      name: 'Neon Harbour',
      albums: [
        AlbumGroup(
          name: 'Glass',
          id: 'al',
          tracks: [
            for (final (id, name) in songs)
              OfflineTrack(
                metadata: MediaEntity(
                  id: id,
                  name: name,
                  type: MediaItemType.song,
                  indexNumber: 1,
                ),
                sizeBytes: 1000,
              ),
          ],
        ),
      ],
    ),
  ];

  @override
  Future<void> deleteTrack(String trackId) async {
    deleted.add(trackId);
    state = AsyncData(_with([('t2', 'Low Tide')]));
  }
}
