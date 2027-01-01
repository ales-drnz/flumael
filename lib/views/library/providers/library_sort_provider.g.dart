// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_sort_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(LibrarySortController)
final librarySortControllerProvider = LibrarySortControllerFamily._();

final class LibrarySortControllerProvider
    extends $NotifierProvider<LibrarySortController, LibrarySortSettings> {
  LibrarySortControllerProvider._({
    required LibrarySortControllerFamily super.from,
    required LibrarySortCategory super.argument,
  }) : super(
         retry: null,
         name: r'librarySortControllerProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$librarySortControllerHash();

  @override
  String toString() {
    return r'librarySortControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  LibrarySortController create() => LibrarySortController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LibrarySortSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LibrarySortSettings>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LibrarySortControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$librarySortControllerHash() =>
    r'63a4de0a2e476619d3c9451e0eb589e812621aad';

final class LibrarySortControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          LibrarySortController,
          LibrarySortSettings,
          LibrarySortSettings,
          LibrarySortSettings,
          LibrarySortCategory
        > {
  LibrarySortControllerFamily._()
    : super(
        retry: null,
        name: r'librarySortControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  LibrarySortControllerProvider call(LibrarySortCategory category) =>
      LibrarySortControllerProvider._(argument: category, from: this);

  @override
  String toString() => r'librarySortControllerProvider';
}

abstract class _$LibrarySortController extends $Notifier<LibrarySortSettings> {
  late final _$args = ref.$arg as LibrarySortCategory;
  LibrarySortCategory get category => _$args;

  LibrarySortSettings build(LibrarySortCategory category);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LibrarySortSettings, LibrarySortSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LibrarySortSettings, LibrarySortSettings>,
              LibrarySortSettings,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
