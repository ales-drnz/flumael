import 'package:flumael/l10n/app_localizations.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';

/// How playback repeats. Maps 1:1 onto mpv's [Loop].
enum TrackRepeatMode {
  off,
  one,
  all;

  /// The mpv loop policy for this mode.
  Loop get loop => switch (this) {
    TrackRepeatMode.off => Loop.off,
    TrackRepeatMode.one => Loop.file,
    TrackRepeatMode.all => Loop.playlist,
  };

  /// The mode for an mpv loop policy.
  static TrackRepeatMode fromLoop(Loop loop) => switch (loop) {
    Loop.off => TrackRepeatMode.off,
    Loop.file => TrackRepeatMode.one,
    Loop.playlist => TrackRepeatMode.all,
  };

  /// What the repeat control announces to a screen reader in this mode.
  /// What the repeat control announces to a screen reader in this mode.
  ///
  /// It names the state, not the action, because the control is a three-way
  /// cycle: "Repeat" alone tells a user who cannot see the filled glyph nothing
  /// at all, and there is no other cue that the button is on. Defined here so
  /// that every repeat button says the same.
  String accessibilityLabel(AppLocalizations l10n) => switch (this) {
    TrackRepeatMode.off => l10n.repeatOff,
    TrackRepeatMode.one => l10n.repeatOne,
    TrackRepeatMode.all => l10n.repeatAll,
  };

  /// The next mode when cycling (off → all → one → off).
  TrackRepeatMode get next => switch (this) {
    TrackRepeatMode.off => TrackRepeatMode.all,
    TrackRepeatMode.all => TrackRepeatMode.one,
    TrackRepeatMode.one => TrackRepeatMode.off,
  };
}
