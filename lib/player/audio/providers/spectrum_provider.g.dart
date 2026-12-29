// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'spectrum_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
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

@ProviderFor(spectrumBands)
final spectrumBandsProvider = SpectrumBandsProvider._();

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

final class SpectrumBandsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Float32List>,
          Float32List,
          Stream<Float32List>
        >
    with $FutureModifier<Float32List>, $StreamProvider<Float32List> {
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
  SpectrumBandsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'spectrumBandsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$spectrumBandsHash();

  @$internal
  @override
  $StreamProviderElement<Float32List> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Float32List> create(Ref ref) {
    return spectrumBands(ref);
  }
}

String _$spectrumBandsHash() => r'34b07a36269f7391edc0cb159d511b93ba1323c5';
