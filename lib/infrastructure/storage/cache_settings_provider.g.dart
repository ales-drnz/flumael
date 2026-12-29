// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cache_settings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// How much the app may save by itself of what is played ("Auto download"), in
/// GB; 0 is nothing. What the user asks for has no limit but the disk.
///
/// `DownloadService` listens: a smaller choice lets go at once what is beyond
/// it. Ask first, with `CacheController.autoSaveOver`.

@ProviderFor(AutoSaveGb)
final autoSaveGbProvider = AutoSaveGbProvider._();

/// How much the app may save by itself of what is played ("Auto download"), in
/// GB; 0 is nothing. What the user asks for has no limit but the disk.
///
/// `DownloadService` listens: a smaller choice lets go at once what is beyond
/// it. Ask first, with `CacheController.autoSaveOver`.
final class AutoSaveGbProvider extends $NotifierProvider<AutoSaveGb, int> {
  /// How much the app may save by itself of what is played ("Auto download"), in
  /// GB; 0 is nothing. What the user asks for has no limit but the disk.
  ///
  /// `DownloadService` listens: a smaller choice lets go at once what is beyond
  /// it. Ask first, with `CacheController.autoSaveOver`.
  AutoSaveGbProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'autoSaveGbProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$autoSaveGbHash();

  @$internal
  @override
  AutoSaveGb create() => AutoSaveGb();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$autoSaveGbHash() => r'b5c609bf5242066731fd2d7d85b266e89bc54653';

/// How much the app may save by itself of what is played ("Auto download"), in
/// GB; 0 is nothing. What the user asks for has no limit but the disk.
///
/// `DownloadService` listens: a smaller choice lets go at once what is beyond
/// it. Ask first, with `CacheController.autoSaveOver`.

abstract class _$AutoSaveGb extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// How much the covers may take, in MB: the app's own choice, since they come
/// back from the server by themselves.

@ProviderFor(coversLimitMb)
final coversLimitMbProvider = CoversLimitMbProvider._();

/// How much the covers may take, in MB: the app's own choice, since they come
/// back from the server by themselves.

final class CoversLimitMbProvider extends $FunctionalProvider<int, int, int>
    with $Provider<int> {
  /// How much the covers may take, in MB: the app's own choice, since they come
  /// back from the server by themselves.
  CoversLimitMbProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'coversLimitMbProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$coversLimitMbHash();

  @$internal
  @override
  $ProviderElement<int> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int create(Ref ref) {
    return coversLimitMb(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$coversLimitMbHash() => r'4473fe9ced5731edcdceceed64efa146daa81fab';
