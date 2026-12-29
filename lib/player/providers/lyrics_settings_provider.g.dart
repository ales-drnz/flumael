// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lyrics_settings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(LyricsSettings)
final lyricsSettingsProvider = LyricsSettingsProvider._();

final class LyricsSettingsProvider
    extends $NotifierProvider<LyricsSettings, LyricsTranslationMode> {
  LyricsSettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lyricsSettingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lyricsSettingsHash();

  @$internal
  @override
  LyricsSettings create() => LyricsSettings();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LyricsTranslationMode value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LyricsTranslationMode>(value),
    );
  }
}

String _$lyricsSettingsHash() => r'0546fc589d2e012903191cddec165694ca3e3b94';

abstract class _$LyricsSettings extends $Notifier<LyricsTranslationMode> {
  LyricsTranslationMode build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LyricsTranslationMode, LyricsTranslationMode>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LyricsTranslationMode, LyricsTranslationMode>,
              LyricsTranslationMode,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
