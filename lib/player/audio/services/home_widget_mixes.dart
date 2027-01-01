import 'dart:async';

import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed_store.dart';
import 'package:flumael/infrastructure/for_you/mix_art.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/player/audio/services/home_widget.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the home screen's second widget at the day's mixes, as they were last
/// saved ([ForYouFeedStore]): it makes none itself.
class HomeWidgetMixes {
  HomeWidgetMixes(this._ref, this._send) {
    _saved = ForYouFeedStore.saved.listen((_) => _changed(Duration.zero));
    _ref
      ..listen(ownServerIdProvider, (_, _) => _changed(Duration.zero))
      ..listen(
        themeControllerProvider.select((s) => s.coverField),
        (_, _) => _changed(Duration.zero),
      );
    _changed(launch);
  }

  /// After what the launch itself has to read.
  @visibleForTesting
  static Duration launch = const Duration(seconds: 3);

  /// What the largest widget has room for.
  static const _most = 7;

  final Ref _ref;
  final Future<void> Function(String method, [Object? arguments]) _send;
  late final StreamSubscription<ForYouFeed> _saved;
  Timer? _timer;
  int _turn = 0;

  void dispose() {
    _turn++;
    _timer?.cancel();
    unawaited(_saved.cancel());
  }

  void _changed(Duration after) {
    _timer?.cancel();
    _timer = Timer(after, () => unawaited(_tell()));
  }

  Future<void> _tell() async {
    final turn = ++_turn;
    bool over() => turn != _turn || !_ref.mounted;
    final server = _ref.read(ownServerIdProvider);
    // None in use: a server that was removed has taken its own away.
    if (server == null) return;
    final feed = await ForYouFeedStore(() => server).load();
    if (over()) return;
    final mixes = feed?.mixes.take(_most).toList() ?? const [];
    final art = [
      for (final id in stageCoverIds(mixes))
        id == null ? null : ArtworkRef(serverId: server, itemId: id),
    ];
    final container = _ref.container;
    final coloured = _ref.read(themeControllerProvider).coverField;
    final covers = await Future.wait([
      for (final a in art) HomeWidget.coverOf(container, a),
    ]);
    final colours = await Future.wait([
      for (final a in art) _colourOf(container, coloured ? a : null),
    ]);
    if (over()) return;
    await _send('mixes', {
      'server': server,
      'mixes': [
        for (final (i, mix) in mixes.indexed)
          {
            'id': mix.id,
            'title': mix.title,
            'artists': mix.artists.take(3).join(', '),
            'cover': covers[i],
            'colours': HomeWidget.coloursOf(
              covers[i] == null ? null : colours[i],
            ),
          },
      ],
    });
  }

  /// iOS draws nothing out of sight: there it comes once the app is seen, and
  /// the mixes with it.
  static Future<Color?> _colourOf(
    ProviderContainer container,
    ArtworkRef? art,
  ) async {
    if (art == null) return null;
    final sub = container.listen(coverColorProvider(art).future, (_, _) {});
    try {
      return await sub.read();
    } catch (_) {
      // The pipeline has said why.
      return null;
    } finally {
      sub.close();
    }
  }
}
