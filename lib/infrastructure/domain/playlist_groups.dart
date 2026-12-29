/// A long list of songs is written to a playlist in groups: both servers read
/// the ids from the address, and an address has a length past which it is
/// refused whole.
library;

/// How many ids go in one request.
const playlistGroup = 100;

/// Only some of the songs reached the playlist: the first [added] of [total],
/// in their order. [cause] is why the rest did not.
class PartlyAdded implements Exception {
  final int added;
  final int total;
  final Object cause;

  const PartlyAdded(this.added, this.total, this.cause);

  @override
  String toString() => 'PartlyAdded($added of $total): $cause';
}

/// Sends [ids] a group at a time, each once the one before is in, so that they
/// land in order.
///
/// Throws what [send] threw when nothing was added, a [PartlyAdded] when some
/// was.
Future<void> sendInGroups<T>(
  List<T> ids,
  Future<void> Function(List<T> group) send,
) async {
  for (var at = 0; at < ids.length; at += playlistGroup) {
    final end = at + playlistGroup;
    try {
      await send(ids.sublist(at, end < ids.length ? end : ids.length));
    } catch (e, s) {
      if (at == 0) rethrow;
      Error.throwWithStackTrace(PartlyAdded(at, ids.length, e), s);
    }
  }
}
