import 'dart:async';
import 'dart:io';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/language_controller.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the system was asked to keep the downloads going with the app out of
/// sight. Watched by the shell (`AppNavigation`).
final backgroundDownloadsProvider = NotifierProvider<BackgroundDownloads, bool>(
  BackgroundDownloads.new,
);

/// Keeps going, on a phone, the downloads the user asked for when the app is no
/// longer in sight: Android 14 and iOS 26 have a way made for it, which shows
/// how far they are and lets them be stopped. On older ones they wait for the
/// app to come back.
///
/// The songs are fetched here, by [DownloadService]: the platform's side only
/// holds the process and shows what it is told (`BackgroundDownloads.kt`,
/// `ios/Runner/BackgroundDownloads.swift`).
class BackgroundDownloads extends Notifier<bool> {
  static const _channel = MethodChannel('flumael/background_downloads');

  @visibleForTesting
  static bool? debugSupported;

  static bool get supported =>
      debugSupported ?? (Platform.isAndroid || Platform.isIOS);

  /// A download that ends sooner needs nobody. Leaving the app asks at once.
  @visibleForTesting
  static Duration settle = const Duration(seconds: 2);

  /// Between one thing said and the next: a system drops what comes too often.
  @visibleForTesting
  static Duration every = const Duration(seconds: 1);

  /// How long it is held for a server that does not answer.
  @visibleForTesting
  static Duration patience = const Duration(minutes: 10);

  /// All there was to do since it began, what has come included.
  final Set<String> _all = {};

  bool _inFront = true;

  /// The system is running it now.
  bool _held = false;

  /// Not again until the app comes back, or the downloads move.
  bool _givenUp = false;

  bool _looking = false;
  bool _lookAgain = false;
  Timer? _timer;
  Timer? _tired;
  Map<String, Object?>? _told;

  DownloadService get _downloads => ref.read(downloadServiceProvider.notifier);

  @override
  bool build() {
    if (!supported) return false;
    final now = WidgetsBinding.instance.lifecycleState;
    _inFront =
        now == null ||
        now == AppLifecycleState.resumed ||
        now == AppLifecycleState.inactive;
    _channel.setMethodCallHandler(_heard);
    ref.listen(downloadServiceProvider, (_, _) => _changed());
    final life = AppLifecycleListener(
      onResume: () {
        _inFront = true;
        _givenUp = false;
        _changed();
      },
      // Still in sight: the last moment in which a system takes it.
      onInactive: () {
        if (_inFront) unawaited(_look());
      },
      onHide: () => _inFront = false,
    );
    ref.onDispose(() {
      life.dispose();
      _timer?.cancel();
      _tired?.cancel();
      _channel.setMethodCallHandler(null);
      unawaited(_ask('end'));
    });
    // Those left from the last time go on at launch.
    _timer = Timer(settle, () => unawaited(_look()));
    return false;
  }

  void _changed() {
    if (_timer?.isActive ?? false) return;
    _timer = Timer(state ? every : settle, () => unawaited(_look()));
  }

  Future<void> _look() async {
    if (_looking) {
      _lookAgain = true;
      return;
    }
    _looking = true;
    try {
      do {
        _lookAgain = false;
        await _follow();
      } while (_lookAgain && ref.mounted);
    } finally {
      _looking = false;
    }
  }

  Future<void> _follow() async {
    final asked = _downloads.askedDownloads();
    final downloads = ref.read(downloadServiceProvider);
    final waiting = downloads.waiting;
    // Only the user makes room.
    if (asked.ids.isEmpty || waiting == DownloadWait.room) {
      _givenUp = false;
      return _end();
    }
    if (waiting == null) _givenUp = false;
    _all
      ..retainWhere(
        (id) =>
            asked.ids.contains(id) || downloads.fullyDownloadedIds.contains(id),
      )
      ..addAll(asked.ids);

    if (!_held || waiting == null || waiting == DownloadWait.wifi) {
      _tired?.cancel();
      _tired = null;
    } else {
      _tired ??= Timer(patience, () {
        _tired = null;
        _givenUp = true;
        unawaited(_end());
      });
    }

    final words = _words(asked, downloads);
    if (state) {
      if (mapEquals(words, _told)) return;
      _told = words;
      await _ask('update', words);
      return;
    }
    if (!_inFront || _givenUp) return;
    final mobile =
        asked.mobile ||
        waiting == null && await ref.read(deviceNetworkProvider).onMobileData();
    if (!ref.mounted) return;
    _told = words;
    final begun = await _ask('begin', {
      ...words,
      'bytes': asked.bytes,
      'mobile': mobile,
    });
    if (!ref.mounted) return;
    if (begun ?? false) {
      state = true;
    } else {
      _givenUp = true;
    }
  }

  Map<String, Object?> _words(AskedDownloads asked, DownloadState downloads) {
    final l10n = _l10n();
    final total = _all.length;
    final done = total - asked.ids.length;
    var share = 0.0;
    for (final id in asked.ids) {
      share += (downloads.progress[id] ?? 0).clamp(0.0, 1.0);
    }
    return {
      'title': l10n.downloadsBatchProgress((done + 1).clamp(1, total), total),
      'text': switch (downloads.waiting) {
        DownloadWait.network => l10n.downloadsWaitNetwork,
        DownloadWait.wifi => l10n.downloadsWaitWifi,
        DownloadWait.server => l10n.downloadsWaitServer,
        DownloadWait.room => l10n.downloadsWaitSpace,
        null => asked.name ?? '',
      },
      'percent': ((done + share) / total * 100).floor(),
      'stop': l10n.downloadsStop,
      'channel': l10n.navDownloads,
    };
  }

  /// There is no page to take the words from when the app is out of sight.
  AppLocalizations _l10n() => lookupAppLocalizations(
    ref.read(languageControllerProvider) ??
        basicLocaleListResolution(
          WidgetsBinding.instance.platformDispatcher.locales,
          AppLocalizations.supportedLocales,
        ),
  );

  Future<void> _end() async {
    _tired?.cancel();
    _tired = null;
    _all.clear();
    _told = null;
    if (!state) return;
    state = false;
    _hold(false);
    await _ask('end');
  }

  void _hold(bool held) {
    _held = held;
    _downloads.heldBySystem(held: held);
  }

  /// What the system says, and what is pressed on what it shows.
  Future<void> _heard(MethodCall call) async {
    if (!ref.mounted) return;
    switch (call.method) {
      case 'started':
        if (!state) return;
        _hold(true);
      // Android runs it again by itself, when the network is back.
      case 'paused':
        _hold(false);
      // iOS does not, nor says whether the user or the system ended it: what
      // is left waits for the app, or a download would be lost.
      case 'ended':
        _givenUp = true;
        _all.clear();
        _told = null;
        state = false;
        _hold(false);
      case 'stop':
        _downloads.stopAsked();
        await _end();
    }
    _changed();
  }

  Future<bool?> _ask(String method, [Map<String, Object?>? words]) async {
    try {
      return await _channel.invokeMethod<bool>(method, words);
    } on Exception catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'downloads',
        key: 'background-$method',
        context: 'downloads with the app out of sight',
      );
      return false;
    }
  }
}
