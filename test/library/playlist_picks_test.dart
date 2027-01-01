// Picking songs on a playlist's and an album's page: what they can do, the
// way back after they are taken out, and the field that finds one.
import 'package:flumael/infrastructure/domain/service_capabilities.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/track_selection.dart';
import 'package:flumael/shared/widgets/flumael/search_pill.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flumael/views/library/pages/playlist_page.dart';
import 'package:flumael/views/library/widgets/reorderable_track_list.dart';
import 'package:flumael/views/library/widgets/selection_bar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_music_service.dart';
import '../helpers/real_fonts.dart';
import 'library_harness.dart';

const _list = MediaEntity(id: 'pl', name: 'Sera', type: MediaItemType.playlist);
const _album = MediaEntity(id: 'al', name: 'Mare', type: MediaItemType.album);

MediaEntity _song(int i, {String? name}) => MediaEntity(
  id: 's$i',
  name: name ?? 'Song $i',
  type: MediaItemType.song,
  artist: i.isEven ? 'Nora' : 'Élan',
  indexNumber: i + 1,
  playlistItemId: 'e$i',
);

class _Server extends FakeMusicService {
  _Server(int count, {this.reorder = true})
    : tracks = [for (var i = 0; i < count; i++) _song(i)];

  List<MediaEntity> tracks;
  final bool reorder;
  bool refuse = false;
  MediaEntity item = _list;
  int _next = 1000;

  List<String> get order => [for (final t in tracks) t.id];

  @override
  ServiceCapabilities get capabilities =>
      ServiceCapabilities(playlistReorder: reorder);

  @override
  Future<MediaEntity?> getItem(String itemId) async =>
      itemId == 'pl' ? item : _album;

  @override
  Future<List<MediaEntity>> getPlaylistTracks(String playlistId) async => [
    ...tracks,
  ];

  @override
  Future<List<MediaEntity>> getAlbumTracks(String albumId) async => [...tracks];

  @override
  Future<void> removeFromPlaylist(
    String playlistId,
    List<MediaEntity> entries,
  ) async {
    if (refuse) throw Exception('errno = 5');
    final gone = {for (final e in entries) e.playlistItemId};
    tracks = [
      for (final t in tracks)
        if (!gone.contains(t.playlistItemId)) t,
    ];
  }

  @override
  Future<void> addToPlaylist(String playlistId, List<String> itemIds) async {
    if (refuse) throw Exception('errno = 5');
    tracks = [
      ...tracks,
      for (final id in itemIds)
        MediaEntity(
          id: id,
          name: 'Song ${id.substring(1)}',
          type: MediaItemType.song,
          playlistItemId: 'e${_next++}',
        ),
    ];
  }

  @override
  Future<void> movePlaylistItem(
    String playlistId,
    MediaEntity entry,
    int newIndex, {
    MediaEntity? after,
  }) async {
    if (refuse) throw Exception('errno = 5');
    tracks = [
      for (final t in tracks)
        if (t.playlistItemId != entry.playlistItemId) t,
    ]..insert(newIndex, entry);
  }
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    await loadRealFonts();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Future<LibraryRig> pump(
    WidgetTester tester,
    _Server server, {
    Widget page = const PlaylistPage(id: 'pl', playlist: _list),
    Size size = const Size(1000, 1000),
  }) => pumpLibrary(tester, page, service: server, size: size);

  List<String> picked(WidgetTester tester) => [
    for (final t in ProviderScope.containerOf(
      tester.element(find.byType(TrackRow).first),
    ).read(trackSelectionProvider).tracks)
      t.id,
  ];

  Future<void> press(
    WidgetTester tester,
    int i, [
    LogicalKeyboardKey? key,
  ]) async {
    if (key != null) await tester.sendKeyDownEvent(key);
    await tester.tap(find.text('Song $i'), kind: PointerDeviceKind.mouse);
    if (key != null) await tester.sendKeyUpEvent(key);
    await settle(tester);
  }

  Future<void> act(WidgetTester tester, String label) async {
    final words = find.descendant(
      of: find.byType(SelectionBar),
      matching: find.text(label),
    );
    await tester.tap(words.evaluate().isEmpty ? find.byTooltip(label) : words);
    await settle(tester);
  }

  const ctrl = LogicalKeyboardKey.controlLeft;
  const shift = LogicalKeyboardKey.shiftLeft;

  testWidgets('three songs leave a playlist in one go, and come back to '
      'their places', (tester) async {
    final server = _Server(8);
    final rig = await pump(tester, server);
    await press(tester, 1, ctrl);
    await press(tester, 3);
    await press(tester, 5);
    expect(rig.plays, isEmpty);
    expect(picked(tester), ['s1', 's3', 's5']);
    await act(tester, l10n.menuRemoveFromPlaylist);
    expect(server.order, ['s0', 's2', 's4', 's6', 's7']);
    expect(find.text('Song 3'), findsNothing);
    expect(find.byTooltip('Clear selection'), findsNothing);
    expect(find.text(l10n.playlistRemoved(3, 'Song 1')), findsOneWidget);

    await tester.tap(find.text(l10n.commonUndo));
    await settle(tester);
    expect(server.order, [for (var i = 0; i < 8; i++) 's$i']);
    expect(find.text('Song 3'), findsOneWidget);
  });

  testWidgets('one is named, and its Undo outlives the page', (tester) async {
    final server = _Server(4);
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await pump(
      tester,
      server,
      page: Scaffold(
        body: ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, on, _) => on
              ? const PlaylistPage(id: 'pl', playlist: _list)
              : const SizedBox(),
        ),
      ),
    );
    await press(tester, 1, ctrl);
    await act(tester, l10n.menuRemoveFromPlaylist);
    expect(find.text(l10n.playlistRemoved(1, 'Song 1')), findsOneWidget);
    shown.value = false;
    await tester.pump();
    await tester.tap(find.text(l10n.commonUndo));
    await settle(tester);
    expect(server.order, ['s0', 's1', 's2', 's3']);
    shown.value = true;
    await settle(tester);
    expect(find.text('Song 1'), findsOneWidget);
  });

  testWidgets('an Undo the server refuses is said, and tried again', (
    tester,
  ) async {
    final server = _Server(4);
    await pump(tester, server);
    await press(tester, 1, ctrl);
    await act(tester, l10n.menuRemoveFromPlaylist);
    server.refuse = true;
    await tester.tap(find.text(l10n.commonUndo));
    await settle(tester);
    expect(find.text(l10n.playlistRestoreFailed(1)), findsOneWidget);
    expect(find.textContaining('errno'), findsNothing);
    server.refuse = false;
    await tester.tap(find.text(l10n.commonTryAgain));
    await settle(tester);
    expect(server.order, ['s0', 's1', 's2', 's3']);
  });

  testWidgets('where a song cannot be moved there is no Undo', (tester) async {
    await pump(tester, _Server(4, reorder: false));
    await press(tester, 1, ctrl);
    await act(tester, l10n.menuRemoveFromPlaylist);
    expect(find.text(l10n.playlistRemoved(1, 'Song 1')), findsOneWidget);
    expect(find.text(l10n.commonUndo), findsNothing);
  });

  testWidgets('a smart playlist is only listened to, and says so', (
    tester,
  ) async {
    final server = _Server(3)..item = _list.copyWith(smart: true);
    await pump(tester, server);
    expect(find.text('This playlist updates by itself'), findsOneWidget);
    expect(find.byType(ReorderableTrackList), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.tap(find.text('Song 0'));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Clear selection'), findsOneWidget);
    expect(find.text('Remove from playlist'), findsNothing);

    await tester.tap(find.byTooltip(l10n.menuMoreOptionsFor(_list.name)).first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.menuRemoveFromPlaylist), findsNothing);
  });

  testWidgets('a refusal takes nothing out, and says it', (tester) async {
    final server = _Server(4)..refuse = true;
    await pump(tester, server);
    await press(tester, 1, ctrl);
    await press(tester, 2);
    await act(tester, l10n.menuRemoveFromPlaylist);
    expect(find.text(l10n.menuRemoveFromPlaylistFailed(2)), findsOneWidget);
    expect(find.text('Song 1'), findsOneWidget);
  });

  testWidgets('a picked song that is moved stays picked, in its new place', (
    tester,
  ) async {
    final server = _Server(6);
    await pump(tester, server);
    await press(tester, 1, ctrl);
    await press(tester, 2);
    // Dragged under the fourth, as without a choice.
    final step =
        tester.getCenter(find.text('Song 1')).dy -
        tester.getCenter(find.text('Song 0')).dy;
    final drag = await tester.startGesture(
      tester.getCenter(find.text('Song 1')),
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(Offset(0, step * 0.32));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await drag.up();
    await settle(tester);
    expect(server.order.indexOf('s1'), greaterThan(2));
    // In the order of the list.
    expect(picked(tester), ['s2', 's1']);
    // And one more press lets it go.
    await press(tester, 1);
    expect(picked(tester), ['s2']);
  });

  testWidgets('a song that is there twice is picked once', (tester) async {
    final server = _Server(3);
    server.tracks = [
      ...server.tracks,
      const MediaEntity(
        id: 's0',
        name: 'Song 0',
        type: MediaItemType.song,
        playlistItemId: 'again',
      ),
    ];
    await pump(tester, server);
    await tester.sendKeyDownEvent(ctrl);
    await tester.tap(find.text('Song 0').last);
    await tester.sendKeyUpEvent(ctrl);
    await settle(tester);
    expect(
      [
        for (final r in tester.widgetList<TrackRow>(find.byType(TrackRow)))
          r.chosen,
      ],
      [false, false, false, true],
    );
    await act(tester, l10n.menuRemoveFromPlaylist);
    expect(server.order, ['s0', 's1', 's2']);
  });

  testWidgets('an album\'s songs are picked too, with nothing to take out', (
    tester,
  ) async {
    final rig = await pump(
      tester,
      _Server(6),
      page: const AlbumPage(id: 'al', album: _album),
    );
    await press(tester, 4, ctrl);
    await press(tester, 2, shift);
    expect(picked(tester), ['s2', 's3', 's4']);
    expect(find.text(l10n.menuRemoveFromPlaylist), findsNothing);
    await act(tester, l10n.play);
    expect(rig.plays.single.$1, ['s2', 's3', 's4']);
  });

  testWidgets('a long playlist is looked at and played in another order, and '
      'stays as it is', (tester) async {
    final server = _Server(60);
    final rig = await pump(tester, server);
    Future<void> order(String label) async {
      await tester.tap(find.byIcon(AppIcons.sort));
      await settle(tester);
      await tester.tap(find.text(label).last);
      await settle(tester);
    }

    String first() =>
        tester.widget<TrackRow>(find.byType(TrackRow).first).track.id;
    await order(l10n.songOrderAddedLast);
    expect(first(), 's59');
    // Not while it is in another order.
    expect(find.byType(ReorderableTrackList), findsNothing);
    await press(tester, 58);
    expect(rig.plays.single.$1, server.order.reversed);
    expect(rig.plays.single.$2, 1);
    await order(l10n.songOrderTitle);
    expect(first(), 's0');
    await order(l10n.songOrderOwn);
    expect(find.byType(ReorderableTrackList), findsOneWidget);
    expect(server.order.first, 's0');
  });

  group('the field', () {
    testWidgets('is there only over fifty songs', (tester) async {
      await pump(tester, _Server(50));
      expect(find.byType(SearchPill), findsNothing);
      await pump(tester, _Server(51));
      expect(find.byType(SearchPill), findsOneWidget);
    });

    testWidgets('finds by name and artist, plays from there, and Shift picks '
        'only what is shown', (tester) async {
      final server = _Server(80);
      final rig = await pump(tester, server);
      Future<void> type(String words) async {
        await tester.enterText(find.byType(TextField), words);
        await settle(tester);
      }

      await type('song 7');
      expect(find.byType(TrackRow), findsNWidgets(11));
      await press(tester, 7, ctrl);
      await press(tester, 72, shift);
      expect(picked(tester), ['s7', 's70', 's71', 's72']);
      // All of the list is what is shown of it.
      final all = ProviderScope.containerOf(
        tester.element(find.byType(TrackRow).first),
      ).read(trackSelectionProvider.notifier);
      await all.pickAll();
      expect(picked(tester), ['s7', for (var i = 70; i < 80; i++) 's$i']);
      await press(tester, 7, shift);
      all.clear();
      await press(tester, 7, ctrl);
      await press(tester, 72, shift);
      await act(tester, l10n.menuRemoveFromPlaylist);
      expect(server.tracks, hasLength(76));
      expect(find.byType(TrackRow), findsNWidgets(7));

      await type('song 75');
      await press(tester, 75);
      expect(rig.plays.single.$1, server.order);
      expect(rig.plays.single.$1[rig.plays.single.$2!], 's75');

      // Without its accent.
      await type('elan');
      expect(find.text('Song 1'), findsOneWidget);
      expect(find.text('Song 0'), findsNothing);

      await type('zzz');
      expect(find.text(l10n.libraryAddTracksNone('zzz')), findsOneWidget);
      await type('');
      expect(find.text('Song 0'), findsOneWidget);
    });
  });
}
