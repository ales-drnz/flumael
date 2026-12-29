// Taking one song out of a playlist on its page: only its row leaves, the
// header stays, and the playlist is read again behind it.
import 'dart:async';

import 'package:flumael/infrastructure/domain/service_capabilities.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/shared/widgets/detail/detail_actions.dart';
import 'package:flumael/shared/widgets/library/leaving_rows.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/views/library/pages/playlist_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_music_service.dart';
import 'library_harness.dart';

const _playlist = MediaEntity(
  id: 'pl',
  name: 'Evening',
  type: MediaItemType.playlist,
);

MediaEntity _song(String entry, String id) => MediaEntity(
  id: id,
  name: 'Song $id',
  type: MediaItemType.song,
  playlistItemId: entry,
);

class _Server extends FakeMusicService {
  _Server(this.tracks, {this.reorder = true});

  List<MediaEntity> tracks;
  final bool reorder;
  bool refuse = false;
  int reads = 0;

  /// While set, a read waits for it.
  Completer<void>? gate;

  @override
  ServiceCapabilities get capabilities =>
      ServiceCapabilities(playlistReorder: reorder);

  @override
  Future<MediaEntity?> getItem(String itemId) async => _playlist;

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async {
    reads++;
    await gate?.future;
    return [...tracks];
  }

  /// What a move waits for.
  Completer<void>? moving;

  @override
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  }) async {
    await moving?.future;
    final left = [
      for (final t in tracks)
        if (t.playlistItemId != entry.playlistItemId) t,
    ];
    final at = left.indexWhere(
      (t) => t.playlistItemId == after?.playlistItemId,
    );
    tracks = left..insert(at + 1, entry);
  }

  @override
  Future<void> removeFromPlaylist(
    String playlistId,
    List<MediaEntity> entries,
  ) async {
    if (refuse) throw Exception('server down');
    final gone = {for (final e in entries) e.playlistItemId};
    tracks = [
      for (final t in tracks)
        if (!gone.contains(t.playlistItemId)) t,
    ];
  }
}

void main() {
  List<MediaEntity> songs() => [
    for (final id in ['a', 'b', 'c', 'd']) _song('e$id', id),
  ];

  Future<void> pump(
    WidgetTester tester,
    _Server server, {
    bool reduced = false,
  }) => pumpLibrary(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: const PlaylistPage(id: 'pl', playlist: _playlist),
      ),
    ),
    service: server,
  );

  /// As its menu does, once the server has answered.
  Future<void> remove(WidgetTester tester, _Server server, Finder row) async {
    final r = tester.widget<TrackRow>(row);
    await server.removeFromPlaylist('pl', [r.track]);
    r.onRemovedFromPlaylist!(r.track.id);
    await tester.pump();
  }

  Finder rowOf(String id) =>
      find.ancestor(of: find.text('Song $id'), matching: find.byType(TrackRow));
  double y(WidgetTester tester, String id) =>
      tester.getTopLeft(find.text('Song $id')).dy;
  bool canPlay(WidgetTester tester) =>
      tester.widget<DetailPlayButton>(find.byType(DetailPlayButton)).tracks !=
      null;
  double dim(WidgetTester tester) => tester
      .widget<SliverAnimatedOpacity>(find.byType(SliverAnimatedOpacity))
      .opacity;

  for (final reorder in [true, false]) {
    group(reorder ? 'an order to change' : 'a fixed order', () {
      testWidgets('only the row leaves, and the header only counts', (
        tester,
      ) async {
        final server = _Server(songs(), reorder: reorder);
        await pump(tester, server);
        expect(find.textContaining('4 songs'), findsOneWidget);
        final c = y(tester, 'c');
        final step = c - y(tester, 'b');
        server.gate = Completer();
        await remove(tester, server, rowOf('b'));
        expect(server.reads, 2, reason: 'read again behind it');
        expect(find.textContaining('3 songs'), findsOneWidget);
        expect(canPlay(tester), isTrue);
        expect(dim(tester), 1);
        expect(y(tester, 'c'), c);
        await tester.pump(FlumaelMotion.swapOut ~/ 2);
        expect(y(tester, 'c'), inExclusiveRange(c - step, c));
        // The answer lands meanwhile: the same list.
        server.gate!.complete();
        await tester.pump();
        expect(find.byType(LeavingRow), findsOneWidget);
        expect(dim(tester), 1);
        await tester.pump(FlumaelMotion.swapOut);
        await tester.pump();
        expect(find.text('Song b'), findsNothing);
        expect(y(tester, 'c'), closeTo(c - step, 0.5));
      });

      testWidgets('a second starts while the first goes on', (tester) async {
        final server = _Server(songs(), reorder: reorder);
        await pump(tester, server);
        final top = y(tester, 'a');
        await remove(tester, server, rowOf('a'));
        await tester.pump(const Duration(milliseconds: 120));
        await remove(tester, server, rowOf('c'));
        expect(find.byType(LeavingRow), findsNWidgets(2));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump();
        expect(find.text('Song a'), findsNothing);
        final fade = tester.widget<FadeTransition>(
          find
              .ancestor(
                of: find.text('Song c'),
                matching: find.byType(FadeTransition),
              )
              .first,
        );
        expect(fade.opacity.value, inExclusiveRange(0, 0.7));
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pump();
        expect(find.text('Song c'), findsNothing);
        expect(y(tester, 'b'), top);
        expect(tester.widget<TrackRow>(rowOf('b')).place, RowPlace.first);
        expect(tester.widget<TrackRow>(rowOf('d')).place, RowPlace.last);
      });

      testWidgets('under reduce motion it goes at once, with no blink', (
        tester,
      ) async {
        final server = _Server(songs(), reorder: reorder);
        await pump(tester, server, reduced: true);
        server.gate = Completer();
        await remove(tester, server, rowOf('b'));
        expect(find.text('Song b'), findsNothing);
        expect(canPlay(tester), isTrue);
        expect(dim(tester), 1);
        server.gate!.complete();
        await settle(tester);
      });

      testWidgets('of the same song twice, the copy chosen leaves', (
        tester,
      ) async {
        final server = _Server([
          _song('e1', 'a'),
          _song('e2', 'b'),
          _song('e3', 'a'),
        ], reorder: reorder);
        await pump(tester, server);
        await remove(tester, server, rowOf('a').first);
        expect(
          find.descendant(
            of: find.byType(LeavingRow),
            matching: find.text('Song a'),
          ),
          findsOneWidget,
        );
        await settle(tester);
        expect(y(tester, 'b'), lessThan(y(tester, 'a')));
      });

      testWidgets('the last of all folds before the page is empty', (
        tester,
      ) async {
        final server = _Server([_song('e1', 'a')], reorder: reorder);
        await pump(tester, server);
        await remove(tester, server, rowOf('a'));
        expect(find.byType(LeavingRow), findsOneWidget);
        expect(find.byType(PageMessage), findsNothing);
        await settle(tester);
        expect(find.byType(LeavingRow), findsNothing);
        expect(find.byType(PageMessage), findsOneWidget);
      });
    });
  }

  for (final refused in [false, true]) {
    testWidgets('one taken out while a move is on its way stays out'
        '${refused ? ', the move refused' : ''}', (tester) async {
      final server = _Server(songs())..moving = Completer();
      await pump(tester, server);
      Focus.of(tester.element(find.text('Song a'))).requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump();
      expect(y(tester, 'b'), lessThan(y(tester, 'a')));
      await remove(tester, server, rowOf('c'));
      await settle(tester);
      // Nothing more is read while the move answers.
      server.gate = Completer();
      refused
          ? server.moving!.completeError(Exception('no'))
          : server.moving!.complete();
      for (var i = 0; i < 5; i++) {
        await tester.pump();
        expect(find.text('Song c'), findsNothing);
      }
      await settle(tester);
      expect(find.text('Song c'), findsNothing);
      expect(find.textContaining('3 songs'), findsOneWidget);
      server.gate!.complete();
      await settle(tester);
      expect(find.text('Song c'), findsNothing);
      expect(find.textContaining('3 songs'), findsOneWidget);
      expect(
        y(tester, 'b'),
        refused ? greaterThan(y(tester, 'a')) : lessThan(y(tester, 'a')),
      );
    });
  }

  testWidgets('taken out as the page closes, it is not there on the way '
      'back', (tester) async {
    final server = _Server(songs());
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await pumpLibrary(
      tester,
      ValueListenableBuilder(
        valueListenable: shown,
        builder: (_, on, _) => on
            ? const PlaylistPage(id: 'pl', playlist: _playlist)
            : const SizedBox(),
      ),
      service: server,
    );
    final b = tester.widget<TrackRow>(rowOf('b'));
    shown.value = false;
    await settle(tester);
    await server.removeFromPlaylist('pl', [b.track]);
    b.onRemovedFromPlaylist!('b');
    shown.value = true;
    await settle(tester);
    expect(find.text('Song a'), findsOneWidget);
    expect(find.text('Song b'), findsNothing);
  });

  testWidgets('a row out of sight goes with no fold', (tester) async {
    final server = _Server([for (var i = 0; i < 200; i++) _song('e$i', '$i')]);
    await pump(tester, server);
    final r = tester.widget<TrackRow>(rowOf('0'));
    await tester.drag(find.text('Song 3'), const Offset(0, -6000));
    await settle(tester);
    expect(rowOf('0'), findsNothing);
    await server.removeFromPlaylist('pl', [r.track]);
    r.onRemovedFromPlaylist!('0');
    await tester.pump();
    await tester.pump();
    expect(find.byType(LeavingRow), findsNothing);
    expect(find.textContaining('199 songs'), findsNothing);
    await settle(tester);
  });

  testWidgets('a refusal moves nothing, and is said', (tester) async {
    final server = _Server(songs())..refuse = true;
    await pump(tester, server);
    final b = y(tester, 'b');
    await tester.tap(find.byTooltip('More options for Song b'));
    await settle(tester);
    await tester.tap(find.text('Remove from playlist'));
    await settle(tester);
    expect(find.textContaining("wasn't removed"), findsOneWidget);
    expect(find.byType(LeavingRow), findsNothing);
    expect(y(tester, 'b'), b);
    expect(server.reads, 1);
  });
}
