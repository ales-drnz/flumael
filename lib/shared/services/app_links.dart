import 'dart:async';

import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What a link of the app is for: a friend to add, a room to join.
enum AppLinkKind { friend, join }

/// A `flumael://` link that the system gave the app to open. Anyone can write
/// one, so it only fills a form in: nothing is sent until the user does it.
class AppLink {
  final AppLinkKind kind;

  /// The link, for the field it goes in.
  final String text;

  const AppLink._(this.kind, this.text);

  /// Longer than any the app makes.
  static const int maxLength = 1024;

  /// [raw] if it is one of the app's own links, in its plain form.
  static AppLink? parse(String? raw) {
    if (raw == null || raw.length > maxLength) return null;
    // Printable ASCII alone: nothing that could show as something else.
    if (!RegExp(r'^[\x21-\x7e]+$').hasMatch(raw)) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'flumael') return null;
    final kind = AppLinkKind.values.where((k) => k.name == uri.host);
    if (kind.isEmpty || (uri.path.isNotEmpty && uri.path != '/')) return null;
    try {
      if ((uri.queryParameters['h'] ?? '').isEmpty) return null;
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
    // A system may add a slash after the host.
    return AppLink._(kind.first, 'flumael://${uri.host}?${uri.query}');
  }
}

/// The links the system opens the app with. The runner keeps the last one until
/// it is taken, so one that started the app is not lost.
class AppLinks {
  static const _channel = MethodChannel('flumael/links');

  /// Calls [onLink] with the link that waits, and with those that come later.
  void listen(void Function(AppLink link) onLink) {
    Future<void> take() async {
      try {
        final link = AppLink.parse(await _channel.invokeMethod<String>('take'));
        if (link != null) onLink(link);
      } on MissingPluginException {
        // A build without the runner's side: no links.
      } on PlatformException catch (e, s) {
        ErrorReporter.report(e, s, source: 'links', context: 'take');
      }
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'link') await take();
    });
    unawaited(take());
  }

  void stop() => _channel.setMethodCallHandler(null);
}

final appLinksProvider = Provider<AppLinks>((ref) => AppLinks());
