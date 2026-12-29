import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Local override map for item names (e.g. after rename).
final nameOverridesProvider =
    NotifierProvider<_NameOverrides, Map<String, String>>(_NameOverrides.new);

class _NameOverrides extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => {};

  void set(String id, String name) => state = {...state, id: name};
}

/// Bumped when a playlist is made here, for the lists of playlists on
/// screen.
final libraryMutationSignalProvider =
    NotifierProvider<_LibraryMutationSignal, int>(_LibraryMutationSignal.new);

class _LibraryMutationSignal extends Notifier<int> {
  @override
  int build() => 0;
  void notify() => state++;
}
