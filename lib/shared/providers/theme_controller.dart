import 'dart:async';

import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'theme_controller.g.dart';

@riverpod
class ThemeController extends _$ThemeController {
  static const _modeKey = 'theme_mode';
  static const _noCoverFieldKey = 'disable_dynamic_gradient';
  static const _noAlbumTintKey = 'disable_album_tint';
  static const _reduceMotionKey = 'reduce_motion';

  /// Keys nothing reads, written by versions that had the settings they name.
  /// They are dropped, or an install would carry them, a serialised style
  /// library among them, for ever.
  static const _retiredKeys = [
    'theme_style',
    // The app icon's colour.
    'theme_color',
    'theme_custom_style_name',
    'custom_styles',
    // The zoom of a cover into its page. Not carried over into reduce_motion:
    // turning off one flight is not asking for less motion everywhere.
    'disable_hero_animation',
    // Styles per widget, the panels left open, the library's "collection"
    // order.
    'custom_widget_styles',
    'sidebar_collapsed',
    'now_playing_panel_open',
    'library_order_collection',
    // The coloured lyrics page and album header.
    'disable_lyrics_gradient',
    'disable_album_gradient',
    // Hand-made orders of the favourites.
    'favorite_artists_order',
    'favorite_albums_order',
    // Numbers or covers in a list of tracks.
    'view_mode_album',
    'view_mode_playlist',
    'view_mode_mix',
  ];

  @override
  ThemeSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);

    // Fire-and-forget, and handed [prefs] rather than re-reading it, so the
    // cleanup cannot touch `ref` after this provider is gone.
    unawaited(_dropRetiredKeys(prefs));

    final modeIndex = prefs.getInt(_modeKey) ?? ThemeMode.system.index;
    return ThemeSettings(
      mode: ThemeMode.values[modeIndex],
      coverField: !(prefs.getBool(_noCoverFieldKey) ?? false),
      albumTint: !(prefs.getBool(_noAlbumTintKey) ?? false),
      reduceMotion: prefs.getBool(_reduceMotionKey) ?? false,
    );
  }

  static Future<void> _dropRetiredKeys(SharedPreferences prefs) async {
    for (final key in _retiredKeys) {
      if (prefs.containsKey(key)) await prefs.remove(key);
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(mode: mode);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_modeKey, mode.index);
  }

  /// Both halves of the choice in one change, so nothing passes through a
  /// third look on the way.
  Future<void> setAlbumColour(AlbumColour to) async {
    final cover = to != AlbumColour.off;
    // Off says nothing of how far it went: that is kept for when it is back.
    final tint = cover ? to == AlbumColour.everywhere : state.albumTint;
    state = state.copyWith(coverField: cover, albumTint: tint);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_noCoverFieldKey, !cover);
    await prefs.setBool(_noAlbumTintKey, !tint);
  }

  Future<void> setReduceMotion(bool reduce) async {
    state = state.copyWith(reduceMotion: reduce);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_reduceMotionKey, reduce);
  }
}

@immutable
class ThemeSettings {
  final ThemeMode mode;

  /// The player takes the playing cover's colour (stored as its inverse).
  final bool coverField;

  /// The whole app takes the playing cover's colour, with [coverField] on
  /// (stored as its inverse).
  final bool albumTint;

  /// "Reduce motion". Applied once, at the root, as
  /// `MediaQuery.disableAnimations` (together with the system's own setting),
  /// so everything reads one flag: `MediaQuery.disableAnimationsOf`.
  final bool reduceMotion;

  /// How far the playing album's colour goes.
  AlbumColour get albumColour => !coverField
      ? AlbumColour.off
      : albumTint
      ? AlbumColour.everywhere
      : AlbumColour.player;

  const ThemeSettings({
    required this.mode,
    this.coverField = true,
    this.albumTint = true,
    this.reduceMotion = false,
  });

  ThemeSettings copyWith({
    ThemeMode? mode,
    bool? coverField,
    bool? albumTint,
    bool? reduceMotion,
  }) => ThemeSettings(
    mode: mode ?? this.mode,
    coverField: coverField ?? this.coverField,
    albumTint: albumTint ?? this.albumTint,
    reduceMotion: reduceMotion ?? this.reduceMotion,
  );
}

/// How far the colour of the playing album goes: nowhere, to the player and what
/// belongs to a cover, or to the whole app.
enum AlbumColour { off, player, everywhere }
