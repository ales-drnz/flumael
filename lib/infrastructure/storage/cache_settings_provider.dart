import 'dart:io';

import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'cache_settings_provider.g.dart';

/// How much the app may save by itself of what is played ("Auto download"), in
/// GB; 0 is nothing. What the user asks for has no limit but the disk.
///
/// `DownloadService` listens: a smaller choice lets go at once what is beyond
/// it. Ask first, with `CacheController.autoSaveOver`.
@Riverpod(keepAlive: true)
class AutoSaveGb extends _$AutoSaveGb {
  static const String prefKey = 'auto_save_gb';

  /// What there is to choose from.
  static const steps = [0, 2, 8, 32];

  /// The switch and the limit this replaces, and the covers' own limit.
  static const String oldSwitchKey = 'auto_download_enabled';
  static const String oldLimitKey = 'offline_songs_limit_gb';
  static const String oldCoversKey = 'image_cache_limit_mb';

  @override
  int build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return prefs.getInt(prefKey) ?? fromOld(prefs);
  }

  Future<void> set(int gb) async {
    state = gb;
    await ref.read(sharedPreferencesProvider).setInt(prefKey, gb);
  }

  /// What the old switch and limit come to: nothing where it was off, else the
  /// first choice that holds the old limit.
  static int fromOld(SharedPreferences prefs) {
    if (!(prefs.getBool(oldSwitchKey) ?? false)) return 0;
    final limit = prefs.getInt(oldLimitKey) ?? 4;
    if (limit <= 0) return steps.last;
    return steps.firstWhere((gb) => gb >= limit, orElse: () => steps.last);
  }
}

/// How much the covers may take, in MB: the app's own choice, since they come
/// back from the server by themselves.
@Riverpod(keepAlive: true)
int coversLimitMb(Ref ref) => Platform.isAndroid || Platform.isIOS ? 512 : 1024;
