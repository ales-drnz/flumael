import 'dart:async';
import 'dart:ui';

import 'package:flumael/player/providers/player_field_color_provider.dart';
import 'package:flumael/shared/providers/cover_color_provider.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/providers/theme_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The colour the whole app takes from the playing cover, as it is in the
/// picture; null for the greys: with the setting off, nothing playing, and a
/// cover that has none to give.
///
/// The last one is remembered, and stands at launch until the saved queue is
/// back: the app opens in its colour instead of turning to it from grey.
class AlbumTint extends Notifier<Color?> {
  static const _key = 'album_tint_seed';

  /// How long a launch waits for the queue before it says nothing is playing.
  static const Duration restoring = Duration(seconds: 5);

  bool _launching = true;

  @override
  Color? build() {
    final on = ref.watch(
      themeControllerProvider.select((s) => s.coverField && s.albumTint),
    );
    if (!on) return null;
    final prefs = ref.read(sharedPreferencesProvider);
    final artwork = ref.watch(playingArtworkProvider);
    if (artwork == null) {
      if (!_launching) return null;
      final timer = Timer(restoring, () {
        _launching = false;
        ref.invalidateSelf();
      });
      ref.onDispose(timer.cancel);
      final saved = prefs.getInt(_key);
      return saved == null ? null : Color(saved);
    }
    final read = ref.watch(coverColorProvider(artwork));
    if (read.isLoading && !read.hasValue) {
      final saved = _launching ? prefs.getInt(_key) : null;
      return stateOrNull ?? (saved == null ? null : Color(saved));
    }
    _launching = false;
    final color = read.value;
    final argb = color?.toARGB32();
    if (argb != prefs.getInt(_key)) {
      unawaited(argb == null ? prefs.remove(_key) : prefs.setInt(_key, argb));
    }
    return color;
  }
}

final albumTintProvider = NotifierProvider<AlbumTint, Color?>(AlbumTint.new);

/// Whether the app is in the colour of what is playing, which a page then
/// takes too, whatever its own cover. A playing cover with no colour to give
/// counts: the app is grey for it. With nothing playing, or with the setting
/// off, there is no colour to agree with.
final appFollowsPlayingProvider = Provider<bool>((ref) {
  final on = ref.watch(
    themeControllerProvider.select((s) => s.coverField && s.albumTint),
  );
  if (!on) return false;
  if (ref.watch(albumTintProvider) != null) return true;
  final artwork = ref.watch(playingArtworkProvider);
  return artwork != null && ref.watch(coverColorProvider(artwork)).hasValue;
});
