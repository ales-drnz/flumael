import 'dart:convert';

import 'package:flumael/infrastructure/music_service_controller/server_config_store.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'welcome_gate.g.dart';

/// Whether the first-run screen is still to be shown: once, and never to who
/// already has a server.
@Riverpod(keepAlive: true)
class WelcomeGate extends _$WelcomeGate {
  static const prefKey = 'welcome_done';

  @override
  bool build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return !(prefs.getBool(prefKey) ?? false) && !_hasServers(prefs);
  }

  /// `MusicServiceController` loads its servers asynchronously, and the first
  /// frame has to know: this reads what it reads.
  static bool _hasServers(SharedPreferences prefs) {
    final saved = prefs.getString(ServerConfigStore.prefKey);
    if (saved == null) return false;
    try {
      final config = jsonDecode(saved);
      return config is Map && (config['servers'] as List?)?.isNotEmpty == true;
    } catch (_) {
      return true; // Unreadable is not new: Home says what is wrong.
    }
  }

  Future<void> finish() async {
    state = false;
    await ref.read(sharedPreferencesProvider).setBool(prefKey, true);
  }
}
