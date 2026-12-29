import 'dart:async';
import 'dart:typed_data';

import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'spectrum_provider.g.dart';

/// Real-time FFT spectrum bands captured post-DSP from the mpv pipeline.
///
/// The mpv_audio_kit library exposes [Player.stream.fft], which emits an
/// [FftFrame] carrying log-spaced perceptual bands already smoothed with
/// asymmetric attack and release. The pipeline is **lazy**: mpv allocates FFT
/// memory and polls only while at least one listener is attached, so the
/// autoDispose semantics here double as the on/off switch.
///
/// Out of sight the app listens to none, whatever page it is on: on a phone with
/// the screen off the analysis would go on for as long as the music does.
///
/// Returns the current frame's `bands` as a [Float32List], as many as
/// `MpvPlayer.init` asks for in its `SpectrumSettings`: the three bars of
/// `MusicVisualizer`.
@Riverpod()
Stream<Float32List> spectrumBands(Ref ref) => whileInSight(
  ref,
  ref
      .watch(playbackServiceProvider)
      .player
      .stream
      .fft
      .map((frame) => frame.bands),
);

/// [source], listened to only while the app can be seen.
@visibleForTesting
Stream<T> whileInSight<T>(Ref ref, Stream<T> source) {
  final out = StreamController<T>();
  StreamSubscription<T>? heard;
  void listen() => heard ??= source.listen(out.add, onError: out.addError);
  void stop() {
    unawaited(heard?.cancel());
    heard = null;
  }

  final life = AppLifecycleListener(onShow: listen, onHide: stop);
  ref.onDispose(() {
    life.dispose();
    stop();
    unawaited(out.close());
  });
  final now = WidgetsBinding.instance.lifecycleState;
  if (now == null ||
      now == AppLifecycleState.resumed ||
      now == AppLifecycleState.inactive) {
    listen();
  }
  return out.stream;
}
