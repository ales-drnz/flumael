// Profiling harness: drives the REAL app (real server, real window) in
// profile mode and records numbers, not impressions.
//
//   flutter drive --profile -d linux \
//     --driver=test_driver/perf_driver.dart \
//     --target=integration_test/perf_test.dart \
//     --dart-define=PERF_OUT=/abs/path/results.json
//
// Per scenario it records:
//   * FrameTiming of every frame (build / raster), summarised
//   * UI-isolate stall, via a 1 ms periodic timer (the method described in
//     artwork_transcoder.dart): the largest gap between two ticks is the
//     longest time the UI isolate could not run anything
//   * dart:io HTTP requests (count + per-endpoint), read from the VM
//     service's HTTP profile by connecting to our own isolate
//   * ImageCache entry growth (a proxy for decodes)
//
// It never starts playback: the queue-build scenario runs
// `PlayerController.buildQueue` — what `playAlbum` runs — without handing the
// result to mpv, so it neither plays audio nor writes PlayEvents into the
// listening history.
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flumael/infrastructure/domain/music_service.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/main.dart' as app;
import 'package:flumael/navigation/router.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'perf_recorder.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.benchmarkLive;

  testWidgets('perf', (tester) async {
    HttpClient.enableTimelineLogging = true;
    final http = PerfVm();
    await http.connect();
    if (waitForGo) {
      final dir = File(perfOut).parent.path;
      final info = await developer.Service.getInfo();
      File('$dir/vmuri').writeAsStringSync('${info.serverUri}');
      while (!File('$dir/go').existsSync()) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    if (enhanceTracing) {
      debugProfileBuildsEnabled = true;
      debugProfilePaintsEnabled = true;
      debugProfileLayoutsEnabled = true;
    }

    // ── Startup: main() → Home settled ─────────────────────────────────
    await scenario('startup_to_home', http, () async {
      final sw = Stopwatch()..start();
      app.main();
      // main() awaits the service warmup + mpv init before runApp; record
      // how long that really takes instead of guessing.
      while (find.byType(app.FlumaelApp).evaluate().isEmpty) {
        if (sw.elapsed > const Duration(seconds: 60)) {
          throw StateError('app did not mount within 60 s');
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      final mountedMs = sw.elapsedMilliseconds;
      // Then give the Home sections time to load from the server.
      await settle(8000);
      final view = tester.view;
      return {
        'window_logical':
            '${view.physicalSize.width / view.devicePixelRatio}x'
            '${view.physicalSize.height / view.devicePixelRatio}',
        'dpr': view.devicePixelRatio,
        'runApp_after_ms': mountedMs,
      };
    });

    final container = ProviderScope.containerOf(
      tester.element(find.byType(app.FlumaelApp)),
    );
    final router = container.read(routerProvider);
    final MusicService service = container.read(musicServiceProvider);

    // ── Idle on Home: anything animating for nothing? ───────────────────
    await scenario('home_idle_5s', http, () async {
      await settle(5000);
      return null;
    });

    // ── Home scroll ─────────────────────────────────────────────────────
    await scenario('home_scroll', http, () async {
      await wheel(tester, 2400);
      await settle(800);
      await wheel(tester, -2400);
      await settle(800);
      return null;
    });

    // ── Library → Albums grid: load, scroll down, scroll back ───────────
    await scenario('albums_open', http, () async {
      router.go('/library/albums');
      await settle(4000);
      return null;
    });
    await scenario('albums_scroll_down', http, () async {
      await wheel(tester, 6000, step: 80);
      await settle(3000);
      return null;
    });
    await scenario('albums_scroll_back_up', http, () async {
      await wheel(tester, -6000, step: 80);
      await settle(3000);
      return null;
    });
    // Same again: now every cover of the range has been decoded at least
    // once, so a well-behaved cache adds nothing.
    await scenario('albums_scroll_down_again', http, () async {
      await wheel(tester, 6000, step: 80);
      await settle(3000);
      return null;
    });

    // ── Library → Artists (Plex: one children-count call per artist) ────
    await scenario('artists_open', http, () async {
      router.go('/library/artists');
      await settle(4000);
      return null;
    });

    // ── Library → Favorites landing ─────────────────────────────────────
    await scenario('favorites_open', http, () async {
      router.go('/library/favorites');
      await settle(4000);
      return null;
    });

    // ── Album detail: app bar under scroll ──────────────────────────────
    final albums = await service.getAlbums(limit: 200);
    albums.sort((a, b) => (b.childCount ?? 0).compareTo(a.childCount ?? 0));
    if (albums.isNotEmpty) {
      final album = albums.first;
      await scenario('album_detail_open', http, () async {
        router.go('/library/albums/detail/${album.id}', extra: album);
        await settle(3000);
        return {'album_tracks': album.childCount};
      });
      await scenario('album_detail_scroll', http, () async {
        await wheel(tester, 1500, step: 30);
        await wheel(tester, -1500, step: 30);
        await settle(500);
        return null;
      });
    }

    // ── Queue build for 500 tracks, exactly as playAlbum does it ────────
    router.go('/');
    await settle(2000);
    final songs = await service.getSongs(limit: 500);
    // The real queue build — the code playAlbum runs — minus the hand-off
    // to mpv, so nothing plays and nothing lands in PlayEvents.
    await scenario('queue_build_${songs.length}', http, () async {
      final sw = Stopwatch()..start();
      final queue = await container
          .read(playerControllerProvider.notifier)
          .buildQueue(songs);
      return {
        'time_to_queue_ms': sw.elapsedMilliseconds,
        'queued': queue.length,
      };
    });

    flush();
  }, timeout: Timeout.none);
}
