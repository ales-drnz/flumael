import 'dart:math' as math;

import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/models/playback_enums.dart';
import 'package:flutter/foundation.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';

/// What the engine knows about the track playing for loudness
/// normalisation: the server's measured gains (`MediaEntity.trackGain` and
/// co.) and whether it is heard as part of its album, in order.
@immutable
class ReplayGainContext {
  const ReplayGainContext({
    this.trackGain,
    this.albumGain,
    this.trackPeak,
    this.albumPeak,
    this.albumInOrder = false,
  });

  /// Nothing playing, or nothing known about it.
  static const none = ReplayGainContext();

  final double? trackGain;
  final double? albumGain;
  final double? trackPeak;
  final double? albumPeak;

  /// The track is heard among its album's tracks, in order: shuffle off and
  /// the entry before or after it in the queue is from the same album.
  final bool albumInOrder;

  /// The context of [current], the entry at [index] of [queue] (shuffle on or
  /// off).
  static ReplayGainContext of(
    PlayableTrack? current,
    List<PlayableTrack> queue, {
    required int index,
    required bool shuffle,
  }) {
    if (current == null) return none;
    final entity = current.track;
    var inOrder = false;
    final albumId = entity.albumId;
    if (!shuffle && albumId != null) {
      bool sameAlbum(int j) =>
          j >= 0 && j < queue.length && queue[j].track.albumId == albumId;
      inOrder = index >= 0 && (sameAlbum(index - 1) || sameAlbum(index + 1));
    }
    return ReplayGainContext(
      trackGain: entity.trackGain,
      albumGain: entity.albumGain,
      trackPeak: entity.trackPeak,
      albumPeak: entity.albumPeak,
      albumInOrder: inOrder,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReplayGainContext &&
      other.trackGain == trackGain &&
      other.albumGain == albumGain &&
      other.trackPeak == trackPeak &&
      other.albumPeak == albumPeak &&
      other.albumInOrder == albumInOrder;

  @override
  int get hashCode =>
      Object.hash(trackGain, albumGain, trackPeak, albumPeak, albumInOrder);
}

/// The ReplayGain settings mpv gets for the track in [context].
///
/// mpv normalises a file by its own ReplayGain tags, and applies
/// `replaygain-fallback` to a file **without** any — which is what a
/// transcoded stream usually is. So the server's measured gain goes in as
/// the fallback: a tagged file keeps its tags, an untagged one gets the
/// server's figure, and the app never has to know which one mpv opened.
///
/// - [ReplayGainMode.auto] is album gain when [ReplayGainContext.albumInOrder],
///   track gain otherwise.
/// - The server's gain gets the user's [preamp] and, unless [clip] allows
///   clipping, is held under its peak — what mpv does with tags (it adds
///   neither to the fallback itself). Album mode takes the album gain and
///   falls back to the track's, and the other way round.
/// - With no server gain the fallback is the user's own.
/// - **Off sends a fallback of 0**: mpv applies the fallback whenever its
///   ReplayGain logic is inactive, the mode "no" included, so the user's
///   fallback would change the volume of every track with the feature off.
ReplayGainSettings effectiveReplayGain({
  required ReplayGainMode mode,
  required double preamp,
  required double fallback,
  required bool clip,
  ReplayGainContext context = ReplayGainContext.none,
}) {
  final resolved = switch (mode) {
    ReplayGainMode.auto =>
      context.albumInOrder ? ReplayGainMode.album : ReplayGainMode.track,
    _ => mode,
  };
  final pre = preamp.clamp(-15.0, 15.0);
  if (resolved == ReplayGainMode.none) {
    return ReplayGainSettings(preamp: pre, clip: clip);
  }
  final album = resolved == ReplayGainMode.album;
  final gain = album
      ? context.albumGain ?? context.trackGain
      : context.trackGain ?? context.albumGain;
  final peak = album
      ? (context.albumGain != null ? context.albumPeak : context.trackPeak)
      : (context.trackGain != null ? context.trackPeak : context.albumPeak);
  var applied = fallback;
  if (gain != null) {
    applied = gain + pre;
    if (!clip && peak != null && peak > 0) {
      applied = math.min(applied, -20 * math.log(peak) / math.ln10);
    }
  }
  return ReplayGainSettings(
    mode: album ? ReplayGain.album : ReplayGain.track,
    preamp: pre,
    clip: clip,
    // mpv's own bounds for the option.
    fallback: applied.clamp(-200.0, 60.0),
  );
}
