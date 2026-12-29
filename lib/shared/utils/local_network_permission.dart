import 'dart:async';
import 'dart:io';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/widgets.dart';

class LocalNetworkPermission {
  /// Requests permissions required for local network connectivity.
  ///
  /// On Android, plain HTTP/HTTPS to user-entered URLs (including LAN IPs) needs
  /// only the `INTERNET` manifest permission, with no runtime prompt, up to
  /// target API 36. From target 37 the local network needs
  /// `ACCESS_LOCAL_NETWORK`, declared and asked for at runtime.
  ///
  /// On iOS the first LAN access triggers the system "Local Network" prompt; we
  /// proactively send a broadcast UDP packet so the dialog appears on server
  /// entry rather than mid-request.
  static Future<void> requestNetworkPermission() async {
    if (Platform.isIOS) {
      // Prepare the observer BEFORE the trigger.
      final binding = WidgetsBinding.instance;
      final completer = Completer<void>();
      bool interactionDetected = false;

      final observer = _LifecycleObserver((state) {
        debugPrint('Lifecycle change detected: $state');
        if (state != AppLifecycleState.resumed) {
          // The app went to the background because of the system's popup.
          interactionDetected = true;
        } else if (interactionDetected && state == AppLifecycleState.resumed) {
          // The popup is gone.
          if (!completer.isCompleted) completer.complete();
        }
      });
      binding.addObserver(observer);

      // Trigger the popup: a broadcast packet does it.
      try {
        final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        socket.send([1], InternetAddress('255.255.255.255'), 4567);
        socket.close();
      } catch (e, s) {
        ErrorReporter.report(
          e,
          s,
          source: 'permissions',
          context: 'triggering the local network prompt',
        );
      }

      try {
        // The app still resumed after 800 ms means no popup: the permission was
        // already granted or denied.
        await completer.future.timeout(const Duration(milliseconds: 800));
      } catch (_) {
        // Not resumed: the popup is on screen, so wait for the answer (up to a
        // reasonable limit).
        if (binding.lifecycleState != AppLifecycleState.resumed) {
          await completer.future.timeout(const Duration(seconds: 45));
        }
      } finally {
        binding.removeObserver(observer);
      }
    }
  }
}

class _LifecycleObserver extends WidgetsBindingObserver {
  final Function(AppLifecycleState) onStateChanged;
  _LifecycleObserver(this.onStateChanged);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    onStateChanged(state);
  }
}
