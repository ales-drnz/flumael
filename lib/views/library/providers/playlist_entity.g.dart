// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist_entity.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// A playlist as the server has it, with this app's rename and favourite
/// over it.

@ProviderFor(playlistEntity)
final playlistEntityProvider = PlaylistEntityFamily._();

/// A playlist as the server has it, with this app's rename and favourite
/// over it.

final class PlaylistEntityProvider
    extends
        $FunctionalProvider<
          AsyncValue<MediaEntity?>,
          MediaEntity?,
          FutureOr<MediaEntity?>
        >
    with $FutureModifier<MediaEntity?>, $FutureProvider<MediaEntity?> {
  /// A playlist as the server has it, with this app's rename and favourite
  /// over it.
  PlaylistEntityProvider._({
    required PlaylistEntityFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'playlistEntityProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$playlistEntityHash();

  @override
  String toString() {
    return r'playlistEntityProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<MediaEntity?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<MediaEntity?> create(Ref ref) {
    final argument = this.argument as String;
    return playlistEntity(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PlaylistEntityProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$playlistEntityHash() => r'5f61afebf976ec5d910c3fabe27fc6da03915057';

/// A playlist as the server has it, with this app's rename and favourite
/// over it.

final class PlaylistEntityFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<MediaEntity?>, String> {
  PlaylistEntityFamily._()
    : super(
        retry: null,
        name: r'playlistEntityProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// A playlist as the server has it, with this app's rename and favourite
  /// over it.

  PlaylistEntityProvider call(String playlistId) =>
      PlaylistEntityProvider._(argument: playlistId, from: this);

  @override
  String toString() => r'playlistEntityProvider';
}
