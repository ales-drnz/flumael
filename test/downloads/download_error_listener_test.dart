// The message of a failed download, over the app's own structure: the
// listener stands above the router's navigator, and must reach it. The same
// for an output device that is gone, and for music that stopped.
import 'dart:async';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/main.dart';
import 'package:flumael/navigation/router.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

int _retried = 0;
final List<bool> _answers = [];
int _closed = 0;

class _Downloads extends DownloadService {
  @override
  DownloadState build() => DownloadState(progress: const {});

  void fail(
    String name, {
    DownloadProblem problem = DownloadProblem.notMusic,
    int count = 1,
  }) => state = DownloadState(
    progress: const {},
    lastError: DownloadFailure(
      problem: problem,
      name: name,
      count: count,
      detail: 'HttpException: errno 111',
    ),
  );

  void noRoom(String name) => state = DownloadState(
    progress: const {},
    noRoom: (name: name, neededBytes: 9, freeBytes: 1),
  );

  void askMobile() => state = DownloadState(
    progress: const {},
    askMobile: (name: 'Sera', bytes: 9),
  );

  @override
  void closeNoRoom() {
    _closed++;
    state = DownloadState(progress: const {});
  }

  @override
  void retryFailed() => _retried++;

  @override
  void answerMobile({required bool now}) {
    _answers.add(now);
    state = DownloadState(progress: const {});
  }

  @override
  void clearLastError() => state = DownloadState(progress: const {});
}

class _Playback implements PlaybackService {
  _Playback(this.missingDevice);

  @override
  final ValueNotifier<String?> missingDevice;

  final gaveUp = StreamController<bool>.broadcast();
  @override
  Stream<bool> get gaveUpOnNetwork => gaveUp.stream;

  final failed = StreamController<int>.broadcast();
  @override
  Stream<int> get couldNotPlay => failed.stream;
  @override
  bool playWhenReady = false;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

var _played = 0;

class _Controller extends PlayerController {
  @override
  Stream<PlaybackSnapshot> build() => const Stream.empty();
  @override
  void play() => _played++;
}

void main() {
  late _Downloads downloads;
  late GoRouter router;
  late _Playback playback;

  Future<void> pump(
    WidgetTester tester, {
    Locale? locale,
    ValueNotifier<String?>? missingDevice,
  }) async {
    downloads = _Downloads();
    playback = _Playback(missingDevice ?? ValueNotifier(null));
    addTearDown(playback.gaveUp.close);
    addTearDown(playback.failed.close);
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: SizedBox()),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          downloadServiceProvider.overrideWith(() => downloads),
          routerProvider.overrideWithValue(router),
          playbackServiceProvider.overrideWithValue(playback),
          playerControllerProvider.overrideWith(_Controller.new),
        ],
        child: MaterialApp.router(
          locale: locale,
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) => DownloadErrorListener(child: child!),
        ),
      ),
    );
  }

  testWidgets('a failed download says so once, however many follow', (
    tester,
  ) async {
    await pump(tester);
    downloads.fail('first');
    await tester.pumpAndSettle();
    expect(find.text('“first” was not downloaded'), findsOneWidget);

    downloads.fail('second');
    await tester.pumpAndSettle();
    expect(find.textContaining('second'), findsNothing);

    // Once it is closed, the next failure speaks again.
    router.routerDelegate.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    downloads.fail('third');
    await tester.pumpAndSettle();
    expect(find.textContaining('third'), findsOneWidget);
  });

  testWidgets('it speaks the language of the app, with no technical text, and '
      'tries again', (tester) async {
    await pump(tester, locale: const Locale('it'));
    downloads.fail('Undertow', count: 3);
    await tester.pumpAndSettle();
    expect(find.text('3 brani non sono stati scaricati'), findsOneWidget);
    expect(find.textContaining('errno'), findsNothing);
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    expect(_retried, 1);

    // Asking again for what is gone would change nothing.
    downloads.fail('Undertow', problem: DownloadProblem.missing);
    await tester.pumpAndSettle();
    expect(find.text('“Undertow” non è stato scaricato'), findsOneWidget);
    expect(find.text('Riprova'), findsNothing);
  });

  testWidgets('an output that is gone is said each time it goes, also at '
      'launch', (tester) async {
    final missing = ValueNotifier<String?>('usb');
    await pump(tester, missingDevice: missing);
    await tester.pumpAndSettle();
    final words = find.textContaining('is not connected');
    expect(words, findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(words, findsNothing);
    missing.value = null;
    await tester.pumpAndSettle();
    expect(words, findsNothing);
    missing.value = 'usb';
    await tester.pumpAndSettle();
    expect(words, findsOneWidget);
  });

  testWidgets('music that stopped for the network says so, and tries again', (
    tester,
  ) async {
    _played = 0;
    await pump(tester, locale: const Locale('it'));
    playback.gaveUp.add(true);
    await tester.pumpAndSettle();
    expect(find.text('La musica si è fermata'), findsOneWidget);
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    expect(_played, 1);
    expect(find.text('La musica si è fermata'), findsNothing);

    // It plays again before anybody looks.
    playback.gaveUp
      ..add(false)
      ..add(true)
      ..add(false);
    await tester.pumpAndSettle();
    expect(find.text('La musica si è fermata'), findsNothing);
  });

  testWidgets('a song that did not open says so, and tries again', (
    tester,
  ) async {
    _played = 0;
    await pump(tester, locale: const Locale('it'));
    final words = find.text('Impossibile riprodurre il brano');
    playback.failed.add(1);
    await tester.pumpAndSettle();
    expect(words, findsOneWidget);
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    expect(_played, 1);
    expect(words, findsNothing);

    // Something else plays before anybody looks.
    playback
      ..playWhenReady = true
      ..failed.add(2);
    await tester.pumpAndSettle();
    expect(words, findsNothing);
  });

  testWidgets('what has no room is said, once', (tester) async {
    await pump(tester);
    downloads.noRoom('Sera');
    await tester.pumpAndSettle();
    expect(find.text('“Sera” does not fit'), findsOneWidget);
    expect(_closed, 1);
  });

  testWidgets('mobile data is asked for, also behind another message', (
    tester,
  ) async {
    _answers.clear();
    await pump(tester);
    downloads.fail('first');
    await tester.pumpAndSettle();
    downloads.askMobile();
    await tester.pumpAndSettle();
    expect(find.text('Download on mobile data?'), findsNothing);

    router.routerDelegate.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Download now'));
    await tester.pumpAndSettle();
    expect(_answers, [true]);

    // Closed without an answer, it waits for Wi-Fi.
    downloads.askMobile();
    await tester.pumpAndSettle();
    router.routerDelegate.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(_answers, [true, false]);
  });
}
