/// [ids], each once, a few at a time: SQLite takes a limited number of values
/// in one statement, and a long list of songs is over it.
Iterable<List<String>> idGroups(Iterable<String> ids) sync* {
  const size = 500;
  final all = ids.toSet().toList();
  for (var i = 0; i < all.length; i += size) {
    yield all.sublist(i, (i + size).clamp(0, all.length));
  }
}
