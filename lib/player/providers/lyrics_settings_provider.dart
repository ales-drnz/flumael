import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'lyrics_settings_provider.g.dart';

/// How the lyrics screen treats a bilingual file.
///
/// Only ever applies to lines the parser actually found a translation for
/// — a monolingual file renders the same whatever this says.
///
/// The names are the persistence keys, so they are stable. There is no `label`
/// here: a literal on an enum cannot be translated. Labels are resolved through
/// the ARB strings (`lyricsTranslation*`) in the settings UI.
enum LyricsTranslationMode {
  /// Never show it. The file's own words only.
  hidden,

  /// Under each line, smaller and dimmer — the default.
  below,

  /// In place of the original. For someone reading the meaning rather
  /// than singing along; word-level highlighting is lost, because the
  /// cues describe the original's words, not the translation's.
  replace,
}

@Riverpod(keepAlive: true)
class LyricsSettings extends _$LyricsSettings {
  static const _translationKey = 'lyrics_translation_mode';

  @override
  LyricsTranslationMode build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final stored = prefs.getString(_translationKey);
    return LyricsTranslationMode.values
            .where((m) => m.name == stored)
            .firstOrNull ??
        LyricsTranslationMode.below;
  }

  Future<void> setTranslationMode(LyricsTranslationMode mode) async {
    state = mode;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_translationKey, mode.name);
  }
}
