// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'offline_songs_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Per-server view of downloaded songs grouped by artist → album.
///
/// The controller is a family keyed by serverId so the storage settings
/// page can show one server's downloads at a time (current OR any other
/// registered server). Switching the family key gives a fresh load
/// from that server's rows of the `downloads` table — Riverpod caches
/// each per-server result independently so navigating back and forth
/// between server tiles in the picker is instant after the first load.

@ProviderFor(OfflineSongsController)
final offlineSongsControllerProvider = OfflineSongsControllerFamily._();

/// Per-server view of downloaded songs grouped by artist → album.
///
/// The controller is a family keyed by serverId so the storage settings
/// page can show one server's downloads at a time (current OR any other
/// registered server). Switching the family key gives a fresh load
/// from that server's rows of the `downloads` table — Riverpod caches
/// each per-server result independently so navigating back and forth
/// between server tiles in the picker is instant after the first load.
final class OfflineSongsControllerProvider
    extends $AsyncNotifierProvider<OfflineSongsController, List<ArtistGroup>> {
  /// Per-server view of downloaded songs grouped by artist → album.
  ///
  /// The controller is a family keyed by serverId so the storage settings
  /// page can show one server's downloads at a time (current OR any other
  /// registered server). Switching the family key gives a fresh load
  /// from that server's rows of the `downloads` table — Riverpod caches
  /// each per-server result independently so navigating back and forth
  /// between server tiles in the picker is instant after the first load.
  OfflineSongsControllerProvider._({
    required OfflineSongsControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'offlineSongsControllerProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$offlineSongsControllerHash();

  @override
  String toString() {
    return r'offlineSongsControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  OfflineSongsController create() => OfflineSongsController();

  @override
  bool operator ==(Object other) {
    return other is OfflineSongsControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$offlineSongsControllerHash() =>
    r'ace7c005516fcbe87335d821d685eacba07dad14';

/// Per-server view of downloaded songs grouped by artist → album.
///
/// The controller is a family keyed by serverId so the storage settings
/// page can show one server's downloads at a time (current OR any other
/// registered server). Switching the family key gives a fresh load
/// from that server's rows of the `downloads` table — Riverpod caches
/// each per-server result independently so navigating back and forth
/// between server tiles in the picker is instant after the first load.

final class OfflineSongsControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          OfflineSongsController,
          AsyncValue<List<ArtistGroup>>,
          List<ArtistGroup>,
          FutureOr<List<ArtistGroup>>,
          String
        > {
  OfflineSongsControllerFamily._()
    : super(
        retry: null,
        name: r'offlineSongsControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// Per-server view of downloaded songs grouped by artist → album.
  ///
  /// The controller is a family keyed by serverId so the storage settings
  /// page can show one server's downloads at a time (current OR any other
  /// registered server). Switching the family key gives a fresh load
  /// from that server's rows of the `downloads` table — Riverpod caches
  /// each per-server result independently so navigating back and forth
  /// between server tiles in the picker is instant after the first load.

  OfflineSongsControllerProvider call(String serverId) =>
      OfflineSongsControllerProvider._(argument: serverId, from: this);

  @override
  String toString() => r'offlineSongsControllerProvider';
}

/// Per-server view of downloaded songs grouped by artist → album.
///
/// The controller is a family keyed by serverId so the storage settings
/// page can show one server's downloads at a time (current OR any other
/// registered server). Switching the family key gives a fresh load
/// from that server's rows of the `downloads` table — Riverpod caches
/// each per-server result independently so navigating back and forth
/// between server tiles in the picker is instant after the first load.

abstract class _$OfflineSongsController
    extends $AsyncNotifier<List<ArtistGroup>> {
  late final _$args = ref.$arg as String;
  String get serverId => _$args;

  FutureOr<List<ArtistGroup>> build(String serverId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<ArtistGroup>>, List<ArtistGroup>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<ArtistGroup>>, List<ArtistGroup>>,
              AsyncValue<List<ArtistGroup>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
