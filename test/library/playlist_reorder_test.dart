// Reordering a playlist on its page: a move shows at once, keeps the
// keyboard on the row that moved, reaches the service with the index the
// entry ends up at, and goes back if the server refuses.
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/library/leaving_rows.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/library/widgets/reorderable_track_list.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_database.dart';
import '../helpers/recording_player.dart';

const _tracks = [
  MediaEntity(id: 'a', name: 'Alpha', type: MediaItemType.song),
  MediaEntity(id: 'b', name: 'Bravo', type: MediaItemType.song),
  MediaEntity(id: 'c', name: 'Charlie', type: MediaItemType.song),
];

Future<List<(String, int)>> _pump(
  WidgetTester tester, {
  Object? failWith,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final moves = <(String, int)>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localMusicDatabaseProvider.overrideWithValue(memoryDatabase()),
        playerControllerProvider.overrideWith(RecordingPlayer.new),
        currentTrackProvider.overrideWith(
          (ref) => Stream<PlayableTrack?>.value(null),
        ),
        currentServerIdProvider.overrideWithValue(null),
        ownServerIdProvider.overrideWithValue(null),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              ReorderableTrackList(
                tracks: _tracks,
                playlistId: 'pl',
                leaving: LeavingRows(() {}),
                onPlay: (_, _) {},
                onMove: (track, to, _) async {
                  moves.add((track.id, to));
                  if (failWith != null) throw failWith;
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return moves;
}

List<String> _shownOrder(WidgetTester tester) {
  final tiles = tester.widgetList<TrackRow>(find.byType(TrackRow)).toList()
    ..sort(
      (a, b) => tester
          .getTopLeft(find.byWidget(a))
          .dy
          .compareTo(tester.getTopLeft(find.byWidget(b)).dy),
    );
  return [for (final t in tiles) t.track.id];
}

void main() {
  testWidgets('Alt+↓ moves the row, sends its new index, keeps the focus', (
    tester,
  ) async {
    final moves = await _pump(tester);
    // Tab lands on the first row, as a keyboard user gets there.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(moves, [('a', 1)]);
    expect(_shownOrder(tester), ['b', 'a', 'c']);

    // Still on "Alpha": a second press moves it again.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(moves, [('a', 1), ('a', 2)]);
    expect(_shownOrder(tester), ['b', 'c', 'a']);
  });

  testWidgets('a refused move goes back and says why', (tester) async {
    await _pump(tester, failWith: Exception('nope'));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();

    expect(_shownOrder(tester), ['a', 'b', 'c']);
    expect(find.text("The song wasn't moved"), findsOneWidget);
    expect(find.textContaining('nope'), findsNothing);
  });

  testWidgets('a mouse drags at once, a finger after holding the row', (
    tester,
  ) async {
    for (final (kind, hold) in const [
      (PointerDeviceKind.mouse, Duration.zero),
      (PointerDeviceKind.touch, Duration(milliseconds: 600)),
    ]) {
      await tester.pumpWidget(const SizedBox());
      final moves = await _pump(tester);
      final rows = tester.widgetList<TrackRow>(find.byType(TrackRow)).toList();
      final height = tester.getSize(find.byWidget(rows.first)).height;
      final drag = await tester.startGesture(
        tester.getTopLeft(find.byWidget(rows.first)) + Offset(150, height / 2),
        kind: kind,
      );
      await tester.pump(hold);
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(Offset(0, height * 0.13));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(moves, [('a', 1)], reason: '$kind');
      expect(_shownOrder(tester), ['b', 'a', 'c']);
    }
  });
}
