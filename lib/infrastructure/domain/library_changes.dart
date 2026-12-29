import 'package:flutter/foundation.dart';

/// What changed in a library, as the server said it — or several such
/// messages merged (`LibraryChangeFeed` batches them).
@immutable
final class LibraryChange {
  const LibraryChange({
    this.updated = const {},
    this.removed = const {},
    this.userData = const {},
    this.favourites = const {},
    this.listsChanged = false,
  });

  /// Items whose metadata changed (an edit, a refresh, new artwork): read
  /// them again.
  final Set<String> updated;

  /// Items that are gone.
  final Set<String> removed;

  /// Items whose play state or favourite flag changed for this user.
  final Set<String> userData;

  /// The server's new favourite flag, where the message said it (Jellyfin's
  /// user data does; Plex's events do not).
  final Map<String, bool> favourites;

  /// Items were added or removed, or a library scan ended: the lists of
  /// the library are out of date.
  final bool listsChanged;

  /// Whether [id] was updated, removed or had its user data changed.
  bool names(String id) =>
      updated.contains(id) || removed.contains(id) || userData.contains(id);

  /// Whether any of [ids] is [names]d.
  bool namesAny(Iterable<String> ids) => ids.any(names);

  bool get isEmpty =>
      updated.isEmpty &&
      removed.isEmpty &&
      userData.isEmpty &&
      favourites.isEmpty &&
      !listsChanged;

  /// [this] and [later] as one change; [later]'s favourite flags win.
  LibraryChange merge(LibraryChange later) => LibraryChange(
    updated: {...updated, ...later.updated},
    removed: {...removed, ...later.removed},
    userData: {...userData, ...later.userData},
    favourites: {...favourites, ...later.favourites},
    listsChanged: listsChanged || later.listsChanged,
  );

  @override
  bool operator ==(Object other) =>
      other is LibraryChange &&
      setEquals(other.updated, updated) &&
      setEquals(other.removed, removed) &&
      setEquals(other.userData, userData) &&
      mapEquals(other.favourites, favourites) &&
      other.listsChanged == listsChanged;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(updated),
    Object.hashAllUnordered(removed),
    Object.hashAllUnordered(userData),
    Object.hashAllUnordered(favourites.entries.map((e) => (e.key, e.value))),
    listsChanged,
  );

  @override
  String toString() =>
      'LibraryChange(updated: $updated, removed: $removed, '
      'userData: $userData, favourites: $favourites, '
      'listsChanged: $listsChanged)';
}
