// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_counts.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// How many of a section's things the library in use holds.

@ProviderFor(libraryCount)
final libraryCountProvider = LibraryCountFamily._();

/// How many of a section's things the library in use holds.

final class LibraryCountProvider
    extends $FunctionalProvider<AsyncValue<int>, int, FutureOr<int>>
    with $FutureModifier<int>, $FutureProvider<int> {
  /// How many of a section's things the library in use holds.
  LibraryCountProvider._({
    required LibraryCountFamily super.from,
    required LibrarySortCategory super.argument,
  }) : super(
         retry: null,
         name: r'libraryCountProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$libraryCountHash();

  @override
  String toString() {
    return r'libraryCountProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<int> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<int> create(Ref ref) {
    final argument = this.argument as LibrarySortCategory;
    return libraryCount(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LibraryCountProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$libraryCountHash() => r'78c4c258cae457e9a644347b4eaae0099bf62e10';

/// How many of a section's things the library in use holds.

final class LibraryCountFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<int>, LibrarySortCategory> {
  LibraryCountFamily._()
    : super(
        retry: null,
        name: r'libraryCountProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// How many of a section's things the library in use holds.

  LibraryCountProvider call(LibrarySortCategory category) =>
      LibraryCountProvider._(argument: category, from: this);

  @override
  String toString() => r'libraryCountProvider';
}

/// Where each letter starts among the library's songs by name, or null where
/// the library in use does not say.

@ProviderFor(songLetters)
final songLettersProvider = SongLettersProvider._();

/// Where each letter starts among the library's songs by name, or null where
/// the library in use does not say.

final class SongLettersProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<LetterRun>?>,
          List<LetterRun>?,
          FutureOr<List<LetterRun>?>
        >
    with $FutureModifier<List<LetterRun>?>, $FutureProvider<List<LetterRun>?> {
  /// Where each letter starts among the library's songs by name, or null where
  /// the library in use does not say.
  SongLettersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'songLettersProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$songLettersHash();

  @$internal
  @override
  $FutureProviderElement<List<LetterRun>?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<LetterRun>?> create(Ref ref) {
    return songLetters(ref);
  }
}

String _$songLettersHash() => r'3b9ed112f3fad2d0ed38edcc9d31dc581051f594';
