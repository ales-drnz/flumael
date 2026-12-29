import 'package:flutter_riverpod/flutter_riverpod.dart';

/// App-wide set of entity IDs that have been locally deleted.
/// List widgets filter these out without a re-fetch.
final deletedEntityIdsProvider =
    NotifierProvider<_DeletedEntityIds, Set<String>>(_DeletedEntityIds.new);

class _DeletedEntityIds extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  void delete(String id) => state = {...state, id};

  void restore(String id) {
    if (state.contains(id)) {
      final copy = Set<String>.from(state);
      copy.remove(id);
      state = copy;
    }
  }
}
