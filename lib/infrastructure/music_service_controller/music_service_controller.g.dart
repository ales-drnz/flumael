// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'music_service_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The central controller for managing the music service state
/// (e.g. configured servers, connections, active service).

@ProviderFor(MusicServiceController)
final musicServiceControllerProvider = MusicServiceControllerProvider._();

/// The central controller for managing the music service state
/// (e.g. configured servers, connections, active service).
final class MusicServiceControllerProvider
    extends
        $AsyncNotifierProvider<
          MusicServiceController,
          MusicServiceControllerState
        > {
  /// The central controller for managing the music service state
  /// (e.g. configured servers, connections, active service).
  MusicServiceControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'musicServiceControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$musicServiceControllerHash();

  @$internal
  @override
  MusicServiceController create() => MusicServiceController();
}

String _$musicServiceControllerHash() =>
    r'4ddca4caeb13908f23625d48b3149ee07ad24f08';

/// The central controller for managing the music service state
/// (e.g. configured servers, connections, active service).

abstract class _$MusicServiceController
    extends $AsyncNotifier<MusicServiceControllerState> {
  FutureOr<MusicServiceControllerState> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<MusicServiceControllerState>,
              MusicServiceControllerState
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<MusicServiceControllerState>,
                MusicServiceControllerState
              >,
              AsyncValue<MusicServiceControllerState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
