// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'player_controller_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(PlayerController)
final playerControllerProvider = PlayerControllerProvider._();

final class PlayerControllerProvider
    extends $StreamNotifierProvider<PlayerController, PlaybackSnapshot> {
  PlayerControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'playerControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$playerControllerHash();

  @$internal
  @override
  PlayerController create() => PlayerController();
}

String _$playerControllerHash() => r'fa5cd49bfabc4fa92275ddcad1f37da68a0e6513';

abstract class _$PlayerController extends $StreamNotifier<PlaybackSnapshot> {
  Stream<PlaybackSnapshot> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<PlaybackSnapshot>, PlaybackSnapshot>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<PlaybackSnapshot>, PlaybackSnapshot>,
              AsyncValue<PlaybackSnapshot>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
