import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/menu_bar.dart';
import 'package:flumael/navigation/router.dart';
import 'package:flumael/player/audio/core/playback_service.dart';
import 'package:flumael/player/audio/providers/output_device_provider.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/playback_reporter.dart';
import 'package:flumael/player/audio/services/queue_persistence.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/player/providers/network_wait_provider.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/widgets/album_tint_scope.dart';
import 'package:flumael/shared/providers/age_signal_provider.dart';
import 'package:flumael/shared/providers/discord_presence.dart';
import 'package:flumael/shared/providers/language_controller.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flumael/shared/providers/unsent_hearts_sender.dart';
import 'package:flumael/shared/services/app_licenses.dart';
import 'package:flumael/shared/services/desktop_window.dart';
import 'package:flumael/shared/services/device_name.dart';
import 'package:flumael/shared/services/discord/discord_presence_service.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/local_data.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/feature_data_caches.dart';
import 'package:flumael/views/library/widgets/download_questions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  // Required before any plugin or Flutter binding call.
  WidgetsFlutterBinding.ensureInitialized();
  // A cover drawn large takes about 9 MB decoded: on a computer there is room
  // for a few of them beside a screen of small ones.
  if (Platform.isLinux || Platform.isMacOS || Platform.isWindows) {
    PaintingBinding.instance.imageCache.maximumSizeBytes = 200 << 20;
  }

  // Install the global error handlers first, so that anything failing during
  // the rest of startup is recorded rather than silently swallowed.
  await ErrorReporter.install();

  // These lines name servers, addresses and tracks: they are for whoever
  // works on the app, never for a device's log.
  if (kReleaseMode) debugPrint = (_, {wrapWidth}) {};

  // Synchronous: initialise the MPV engine (must precede any playback).
  MpvAudioKit.ensureInitialized();

  // libsmb2 and the font on the licences page; libmpv's texts come with
  // MpvAudioKit.ensureInitialized.
  AppLicenses.register();

  final (sharedPrefs, deviceName) = await (
    SharedPreferences.getInstance(),
    readDeviceName(),
  ).wait;

  // Configure UI and window per platform (size, position, overlays).
  _setupPlatform(sharedPrefs);

  // Home's and For You's caches, so a server switch in
  // `MusicServiceController` (which may not import lib/views) clears them.
  registerFeatureDataCaches();

  final root = GlobalKey<FlumaelRootState>();
  Future<AppSession> open() => _EngineSession.open(
    sharedPrefs,
    deviceName,
    erase: () => root.currentState!.erase(),
  );
  // ignore: riverpod_lint/missing_provider_scope -- each session has its own scope
  runApp(FlumaelRoot(key: root, first: await open(), reopen: open));
}

/// What lives as long as the app does, or until its data is erased.
abstract interface class AppSession {
  /// The app over it.
  Widget get app;

  /// Closes all of it and deletes what the app keeps on this device; answers
  /// whether nothing is left. [app] is not on screen any more.
  Future<bool> closeAndErase();
}

/// The app, and the app started anew once its data is erased: nothing of the
/// session before may be left in memory, or it would be written again.
class FlumaelRoot extends StatefulWidget {
  const FlumaelRoot({super.key, required this.first, required this.reopen});

  final AppSession first;
  final Future<AppSession> Function() reopen;

  @override
  State<FlumaelRoot> createState() => FlumaelRootState();
}

class FlumaelRootState extends State<FlumaelRoot> {
  late AppSession? _session = widget.first;

  /// Something could not be deleted: said over the new session.
  bool _left = false;

  Future<void> erase() async {
    final session = _session;
    if (session == null) return;
    setState(() => _session = null);
    // The pages are gone before what they read is.
    await WidgetsBinding.instance.endOfFrame;
    var all = false;
    try {
      all = await session.closeAndErase();
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'storage', context: 'erasing all');
    }
    final next = await widget.reopen();
    if (!mounted) return;
    setState(() {
      _session = next;
      _left = !all;
    });
  }

  @override
  Widget build(BuildContext context) => switch (_session) {
    null => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: Center(child: FlumaelLoading())),
    ),
    final session => _LeftoversScope(
      key: ObjectKey(session),
      left: _left,
      child: session.app,
    ),
  };
}

/// Whether the last erasing left something behind, for [DownloadErrorListener]
/// to say.
class _LeftoversScope extends InheritedWidget {
  const _LeftoversScope({super.key, required this.left, required super.child});

  final bool left;

  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_LeftoversScope>()?.left ?? false;

  @override
  bool updateShouldNotify(_LeftoversScope old) => old.left != left;
}

class _EngineSession implements AppSession {
  _EngineSession(this._prefs, this._playback, this._container);

  final SharedPreferences _prefs;

  /// The one owner of the mpv Player; it publishes to the OS media session.
  final PlaybackService _playback;

  /// Built by hand so that what the first frame needs is there before it.
  final ProviderContainer _container;

  static Future<AppSession> open(
    SharedPreferences prefs,
    DeviceName deviceName, {
    required Future<void> Function() erase,
  }) async {
    final playback = PlaybackService();
    final container = ProviderContainer(
      retry: appRetryPolicy,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        deviceNameProvider.overrideWithValue(deviceName),
        playbackServiceProvider.overrideWithValue(playback),
        eraseLocalDataProvider.overrideWithValue(erase),
      ],
    );

    // In parallel: pre-load the music service and initialise the audio engine.
    await (_warmupServices(container), playback.init()).wait;

    // Eagerly initialize the player controller so the audio output is
    // pre-warmed before the user presses play.
    container.read(playerControllerProvider);

    // Puts the last queue back (paused, at its position) and keeps saving it.
    container.read(queuePersistenceProvider);

    // The favourites the server was not told of.
    container.read(unsentHeartsSenderProvider);

    // Bound even when off, so switching it on in Settings works at once.
    startDiscordPresence(container, DiscordPlayerSource.of(playback));
    return _EngineSession(prefs, playback, container);
  }

  // UncontrolledProviderScope attaches the hand-built container to the tree.
  @override
  Widget get app => UncontrolledProviderScope(
    container: _container,
    child: FlumaelApp(playbackService: _playback, container: _container),
  );

  @override
  Future<bool> closeAndErase() async {
    final servers = [
      ...?_container.read(musicServiceControllerProvider).value?.servers,
    ];
    // The server and Discord hear of it if they answer; none is waited long.
    await Future.wait([
      _briefly(
        () => _container.read(musicServiceControllerProvider.notifier).logout(),
      ),
      _briefly(() => _container.read(discordPresenceServiceProvider).unlink()),
    ]);
    // Before the container, whose providers its closing still reads.
    await _briefly(_playback.dispose);
    await _briefly(() => _container.read(localMusicDatabaseProvider).close());
    _container.dispose();
    Future<bool> erase() =>
        LocalData.erase(_prefs, serverIds: [for (final s in servers) s.id]);
    await erase();
    // A download or a cover that was half way may have landed after it.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return erase();
  }

  static Future<void> _briefly(Future<void> Function() body) async {
    try {
      await body().timeout(const Duration(seconds: 3));
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'storage', context: 'closing');
    }
  }
}

void _setupPlatform(SharedPreferences prefs) {
  if (Platform.isAndroid || Platform.isIOS) {
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
      ),
    );
    // Which way it turns is the platforms' own: Info.plist and MainActivity
    // hold a phone upright and let a tablet turn.
  }

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    openDesktopWindow(prefs);
  }
}

Future<void> _warmupServices(ProviderContainer container) async {
  try {
    await container.read(musicServiceControllerProvider.future);
  } catch (e, s) {
    // Startup continues with no active service — the user lands on an empty
    // library rather than a crash. Recorded so that "the app opened empty"
    // leaves a diagnosable trace instead of a release-mode no-op.
    ErrorReporter.report(
      e,
      s,
      source: 'startup',
      context: 'music service warmup',
    );
  }
}

class FlumaelApp extends ConsumerStatefulWidget {
  const FlumaelApp({
    super.key,
    required this.playbackService,
    required this.container,
  });

  final PlaybackService playbackService;
  final ProviderContainer container;

  @override
  ConsumerState<FlumaelApp> createState() => _FlumaelAppState();
}

class _FlumaelAppState extends ConsumerState<FlumaelApp> {
  // The PlaybackService is a process-global singleton and the manual
  // ProviderContainer is never disposed at exit, so nothing tears the player
  // down on Quit. onExitRequested fires on the desktop terminate path
  // (Dock-Quit / ⌘Q) that bypasses widget teardown.
  late final AppLifecycleListener _exitGate;
  Future<void>? _inFlight;

  /// There has been a window. An app that the home screen's widget started has
  /// none yet, and its pages would be laid out in no room at all.
  bool _hasWindow = false;

  @override
  void initState() {
    super.initState();
    _exitGate = AppLifecycleListener(
      onExitRequested: _onExitRequested,
      onDetach: () => unawaited(_teardown()),
      // A phone may kill a backgrounded app without another word: the
      // queue's position is saved on the way out of the foreground.
      onHide: () {
        unawaited(_saveQueue());
        unawaited(_saveFriends());
      },
    );
    // Once turned on, the friends node starts with the app, not with the
    // Friends section: friends see this device (and can ask to listen with
    // it) wherever the user is, and the history counts from the first track.
    ref.read(friendsControllerProvider);
    // The law of some places wants it asked at launch, Discord or not.
    ref.read(deviceAgeProvider);
  }

  // Order is load-bearing: dispose the service (which awaits the mpv Player's
  // dispose) BEFORE the container — disposing the container first would tear
  // down providers the dispose path still reads. Cached + bounded so it runs at
  // most once and can never itself block quit.
  Future<void> _teardown() => _inFlight ??= Future(() async {
    await _closeListen();
    await widget.playbackService.dispose();
    widget.container.dispose();
  }).timeout(const Duration(seconds: 3), onTimeout: () {});

  // onExitRequested is a DECISION point, not a teardown hook: return
  // AppExitResponse.exit promptly so the engine answers the OS quit Apple
  // Event with .exit instead of NSTerminateCancel-then-re-terminate. Awaiting
  // the teardown is what holds this Future pending and trips macOS's "App is
  // preventing your computer from shutting down" panel — the mpv core +
  // CoreAudio device are pure resource reclamation the OS frees on process
  // exit, so the teardown runs best-effort (also fired from onDetach).
  Future<AppExitResponse> _onExitRequested() async {
    // A small file write, bounded: the next launch puts the queue back
    // where it was (see QueuePersistence).
    // The friends too: what changed in the last half second is not there yet.
    // And the last play, which no other track comes to close.
    await Future.wait([_saveQueue(), _saveFriends(), _closeListen()]);
    unawaited(_teardown());
    return AppExitResponse.exit;
  }

  Future<void> _saveQueue() => widget.container
      .read(queuePersistenceProvider)
      .flush()
      .timeout(const Duration(milliseconds: 500), onTimeout: () {});

  Future<void> _closeListen() async {
    try {
      await widget.container
          .read(playbackReporterProvider)
          .close()
          .timeout(const Duration(milliseconds: 500), onTimeout: () {});
    } catch (e, s) {
      ErrorReporter.report(e, s, source: 'player', context: 'closing a play');
    }
  }

  Future<void> _saveFriends() => widget.container
      .read(friendsControllerProvider.notifier)
      .flush()
      .timeout(const Duration(milliseconds: 500), onTimeout: () {});

  @override
  void dispose() {
    _exitGate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _hasWindow = _hasWindow || !MediaQuery.sizeOf(context).isEmpty;
    if (!_hasWindow) return const SizedBox.shrink();
    final mode = ref.watch(themeControllerProvider.select((s) => s.mode));
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Flumael',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      routerConfig: router,
      scrollBehavior: const AppScrollBehavior(),
      // Null: the system's, or English where the app does not speak it.
      locale: ref.watch(languageControllerProvider),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => _ReduceMotion(
        child: MenuBarWords(
          child: AlbumTintScope(child: DownloadErrorListener(child: child!)),
        ),
      ),
    );
  }
}

/// "Reduce motion" (Settings → Appearance) joins the system's own
/// reduce-motion flag here, once, so every animation asks one question:
/// `MediaQuery.disableAnimationsOf(context)`.
class _ReduceMotion extends ConsumerWidget {
  final Widget child;

  const _ReduceMotion({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reduce = ref.watch(
      themeControllerProvider.select((s) => s.reduceMotion),
    );
    final mq = MediaQuery.of(context);
    // Always the same structure: returning the bare child when the flag is off
    // would re-parent the whole app each time the setting is switched.
    return MediaQuery(
      data: mq.copyWith(disableAnimations: reduce || mq.disableAnimations),
      child: child,
    );
  }
}

/// Shows a download failure exactly once, from a single place.
///
/// Downloads are started with `unawaited(...)` from several call sites
/// (`EntityMenuHandler`, `DetailDownloadButton`, …), so a thrown error has
/// nowhere to propagate to. `DownloadService` stages a message on its state
/// instead; this listener is mounted under `MaterialApp` (so it has a
/// `Navigator`) and turns that into the app's standard [ErrorDialog].
class DownloadErrorListener extends ConsumerStatefulWidget {
  final Widget child;

  const DownloadErrorListener({super.key, required this.child});

  @override
  ConsumerState<DownloadErrorListener> createState() =>
      _DownloadErrorListenerState();
}

class _DownloadErrorListenerState extends ConsumerState<DownloadErrorListener> {
  /// An album that cannot be downloaded fails once for every track: while one
  /// message is open the others say nothing new, and stay in the log.
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    if (!_LeftoversScope.of(context)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      _open(
        (page) => ErrorDialog.show(
          page,
          l10n.eraseAllIncompleteTitle,
          l10n.eraseAllIncomplete,
        ),
      );
    });
  }

  /// The page's own context: this widget stands above the router's navigator,
  /// which opens sheets.
  BuildContext? get _page =>
      ref.read(routerProvider).routerDelegate.navigatorKey.currentContext;

  void _open(Future<void> Function(BuildContext page) sheet) {
    final page = _page;
    if (_showing || page == null) return;
    _showing = true;
    unawaited(
      sheet(page).whenComplete(() {
        _showing = false;
        _askWhatWaits();
      }),
    );
  }

  void _showFailure(DownloadFailure failure) {
    final downloads = ref.read(downloadServiceProvider.notifier);
    _open((page) {
      final l10n = AppLocalizations.of(page);
      if (failure.problem == DownloadProblem.diskFull) {
        return ErrorDialog.explained(
          page,
          title: l10n.downloadNoSpaceTitle,
          message: l10n.downloadNoSpaceMessage,
          details: failure.detail,
        );
      }
      return ErrorDialog.explained(
        page,
        title: l10n.downloadFailedTitle(failure.count, failure.name),
        message: switch (failure.problem) {
          DownloadProblem.away =>
            '${l10n.noConnection}. ${l10n.noConnectionMessage}',
          DownloadProblem.notMusic => l10n.downloadFailedNotMusic,
          DownloadProblem.busy => l10n.downloadFailedBusy,
          DownloadProblem.missing => l10n.downloadFailedMissing,
          DownloadProblem.refused => l10n.downloadFailedRefused,
          _ => l10n.downloadFailedOther,
        },
        details: failure.detail,
        onRetry: switch (failure.problem) {
          DownloadProblem.missing || DownloadProblem.refused => null,
          _ => downloads.retryFailed,
        },
      );
    });
  }

  /// What the downloads have to say or ask, as soon as no other message is
  /// open: a question not asked would leave its download waiting for ever.
  void _askWhatWaits() {
    if (!mounted || _showing) return;
    final waiting = ref.read(downloadServiceProvider);
    if (waiting.noRoom == null && waiting.askMobile == null) return;
    if (_page == null) {
      // Known already at launch, before there is a page to ask on.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _askWhatWaits())
        ..ensureVisualUpdate();
      return;
    }
    final downloads = ref.read(downloadServiceProvider.notifier);
    if (waiting.noRoom case final noRoom?) {
      downloads.closeNoRoom();
      _open((page) async {
        if (await showNoRoom(page, noRoom)) {
          ref.read(routerProvider).go('/downloads');
        }
      });
    } else {
      // Closed without an answer it waits: nothing is spent.
      _open(
        (page) async =>
            downloads.answerMobile(now: await showAskMobile(page) ?? false),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(downloadServiceProvider.select((s) => s.lastError), (_, error) {
      if (error == null) return;
      // Clear first: showing the dialog is async, and leaving the message on
      // the state would re-trigger this listener on the next notify.
      ref.read(downloadServiceProvider.notifier).clearLastError();
      _showFailure(error);
    });
    ref.listen(
      downloadServiceProvider.select((s) => (s.noRoom, s.askMobile)),
      (_, _) => _askWhatWaits(),
    );
    ref.listen(missingOutputProvider, (before, now) {
      if (now.value == null || before?.value != null) return;
      // Known already at launch, before there is a page to say it on.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          final page = mounted ? _page : null;
          if (page == null) return;
          showAppMessage(
            ScaffoldMessenger.maybeOf(page),
            AppLocalizations.of(page).outputDeviceGone,
          );
        })
        ..ensureVisualUpdate();
    });
    ref.listen(gaveUpOnNetworkProvider, (before, now) {
      if (now.value != true || before?.value == true) return;
      // A guest plays when the room does: Play there would be asked of the host.
      if (ref.read(roomGuestProvider) != null) return;
      // Out of sight it waits for the app, whose music may play again by then.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (!mounted || ref.read(gaveUpOnNetworkProvider).value != true) {
            return;
          }
          _open((page) {
            final l10n = AppLocalizations.of(page);
            return ErrorDialog.explained(
              page,
              title: l10n.playerGaveUpTitle,
              message: l10n.playerGaveUpMessage,
              details: l10n.playerGaveUpMessage,
              onRetry: () => ref.read(playerControllerProvider.notifier).play(),
            );
          });
        })
        ..ensureVisualUpdate();
    });
    ref.listen(couldNotPlayProvider, (_, now) {
      final failure = now.value;
      if (failure == null) return;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          // Out of sight more may have failed: only the last is said, and not
          // over music that plays by then.
          if (!mounted ||
              ref.read(couldNotPlayProvider).value != failure ||
              ref.read(playbackServiceProvider).playWhenReady) {
            return;
          }
          _open((page) {
            final l10n = AppLocalizations.of(page);
            return ErrorDialog.explained(
              page,
              title: l10n.playerNotOpenedTitle,
              message: l10n.playerNotOpenedMessage,
              details: l10n.playerNotOpenedMessage,
              onRetry: () => ref.read(playerControllerProvider.notifier).play(),
            );
          });
        })
        ..ensureVisualUpdate();
    });
    return widget.child;
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
