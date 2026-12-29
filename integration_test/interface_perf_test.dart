// Profiles the interface alone: the real app in a real window, over the
// showcase's invented library, with no server, no engine and no stored data.
//
//   flutter build linux --profile -t integration_test/interface_perf_test.dart \
//     --dart-define=PERF_OUT=/abs/path/results.json
//
// Then run the bundle. It writes the numbers of `perf_recorder.dart` and
// stays open for DevTools.
import 'dart:async';

import 'package:flumael/navigation/pane_size.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/showcase/showcase_app.dart';
import '../test/showcase/showcase_library.dart';
import '../test/showcase/showcase_player.dart';
import '../tool/showcase/showcase.dart';
import 'perf_recorder.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.benchmarkLive;

  testWidgets(
    'interface',
    (tester) async {
      final vm = PerfVm();
      await vm.connect();
      if (enhanceTracing) {
        debugProfileBuildsEnabled = true;
        debugProfilePaintsEnabled = true;
        debugProfileLayoutsEnabled = true;
      }
      final player = ShowcasePlayer(tracksOf(albums[0]));
      final scene = Scene(tester);
      final view = tester.view;
      final app = await pumpShowcaseApp(
        tester,
        player,
        scene: scene,
        size: view.physicalSize,
      );
      // The playhead of a real engine: its position reaches the app a few
      // times a second.
      const tick = Duration(milliseconds: 200);
      final clock = Timer.periodic(tick, (_) => player.advance(tick));
      await settle();

      await scenario(
        'home_playing_5s',
        vm,
        () => settle(5000).then((_) => null),
      );
      await scenario('home_scroll', vm, () async {
        await wheel(tester, 2400);
        await settle(500);
        await wheel(tester, -2400);
        return null;
      });
      player.setPlaying(false);
      await settle();
      await scenario('home_paused_5s', vm, () async {
        await settle(5000);
        // The test's own binding asks for a frame after every frame, so their
        // number says nothing here: what must be none is the running tickers.
        return {'tickers': SchedulerBinding.instance.transientCallbackCount};
      });
      player.setPlaying(true);
      await scenario('albums_open', vm, () async {
        app.router.go('/library/albums');
        await settle();
        return null;
      });
      await scenario('albums_scroll', vm, () async {
        await wheel(tester, 2400, step: 80);
        await wheel(tester, -2400, step: 80);
        return null;
      });
      await scenario('songs_scroll', vm, () async {
        app.router.go('/library/songs');
        await settle();
        await wheel(tester, 6000, step: 80);
        await wheel(tester, -6000, step: 80);
        return null;
      });
      // The columns fold and open over a page full of covers.
      await scenario('columns_fold', vm, () async {
        app.router.go('/library/albums');
        await settle(2000);
        for (var i = 0; i < 4; i++) {
          for (final edge in tester.elementList(find.byType(PaneEdge))) {
            (edge.widget as PaneEdge).size.toggle(edge);
            await settle(700);
          }
        }
        return null;
      });
      await scenario('player_open_close', vm, () async {
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.byIcon(AppIcons.open_in_full));
          await settle(1000);
          await tester.tap(find.byIcon(AppIcons.close_fullscreen));
          await settle(1000);
        }
        return null;
      });
      // Another album plays: the whole app turns to its colour.
      for (final i in [1, 2, 3]) {
        await scenario('colour_change_$i', vm, () async {
          player.playList(tracksOf(albums[i]), 0);
          await settle(2500);
          return null;
        });
      }
      // The pills of the sidebar and of the docked player, from place to place.
      await scenario('sections', vm, () async {
        for (final path in ['/', '/friends', '/downloads', '/']) {
          app.router.go(path);
          await settle(900);
        }
        return null;
      });
      await scenario('player_pages', vm, () async {
        for (final icon in [
          AppIcons.lyrics,
          AppIcons.queue_music,
          AppIcons.group,
          AppIcons.group,
        ]) {
          await tester.tap(find.byIcon(icon).last);
          await settle(900);
        }
        return null;
      });
      await scenario('player_open_lyrics_5s', vm, () async {
        await tester.tap(find.byIcon(AppIcons.open_in_full));
        await settle(5000);
        return null;
      });
      clock.cancel();
      flush();
      debugPrint('interface perf: done');
      await Completer<void>().future;
    },
    timeout: Timeout.none,
    semanticsEnabled: false,
  );
}
