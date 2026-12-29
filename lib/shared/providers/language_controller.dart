import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'language_controller.g.dart';

/// The language the user picked, or null: the system's, which falls back to
/// English where the app does not speak it.
@Riverpod(keepAlive: true)
class LanguageController extends _$LanguageController {
  static const prefKey = 'language';

  /// Each in its own words, whatever language the app is in.
  static const names = {'en': 'English', 'it': 'Italiano'};

  @override
  Locale? build() {
    final code = ref.watch(sharedPreferencesProvider).getString(prefKey);
    return names.containsKey(code) ? Locale(code!) : null;
  }

  Future<void> set(Locale? locale) async {
    state = locale;
    final prefs = ref.read(sharedPreferencesProvider);
    if (locale == null) {
      await prefs.remove(prefKey);
    } else {
      await prefs.setString(prefKey, locale.languageCode);
    }
  }
}
