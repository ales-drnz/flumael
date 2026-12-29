import 'dart:async';

/// The covers that wait to be fetched, [slots] at a time: **the newest first**.
/// What is asked for within [batch] is one screen, and goes in its own order.
///
/// A cover nobody looks at any more when its turn comes is let go, and costs no
/// request: a fling over a thousand covers asks for the ones it stops on.
class ArtworkQueue {
  ArtworkQueue({required this.slots});

  final int slots;

  static const batch = Duration(milliseconds: 100);

  int _busy = 0;
  final _groups = <({Duration since, List<ArtworkTicket> tickets})>[];
  final _clock = Stopwatch()..start();

  /// Waits for a slot. False when the ticket was let go: there is no slot to
  /// give back then.
  Future<bool> enter(ArtworkTicket ticket) {
    if (_busy < slots) {
      _busy++;
      return Future.value(true);
    }
    _add(ticket);
    return ticket._turn.future;
  }

  /// [ticket] was asked for again: with the newest, if it still waits.
  void raise(ArtworkTicket ticket) {
    for (final group in _groups) {
      if (!group.tickets.remove(ticket)) continue;
      if (group.tickets.isEmpty) _groups.remove(group);
      _add(ticket);
      return;
    }
  }

  void _add(ArtworkTicket ticket) {
    final now = _clock.elapsed;
    if (_groups.isEmpty || now - _groups.last.since > batch) {
      _groups.add((since: now, tickets: []));
    }
    _groups.last.tickets.add(ticket);
  }

  /// Gives a slot back, to the next that is still wanted.
  void leave() {
    while (_groups.isNotEmpty) {
      final tickets = _groups.last.tickets;
      final next = tickets.removeAt(0);
      if (tickets.isEmpty) _groups.removeLast();
      if (!next.isWanted) next._dropped = true;
      next._turn.complete(!next._dropped);
      if (!next._dropped) return;
    }
    _busy--;
  }
}

/// One cover in the [ArtworkQueue], and who wants it.
class ArtworkTicket {
  final _turn = Completer<bool>();
  final _wanted = <bool Function()>[];
  bool _must = false;
  bool _dropped = false;

  /// One more wants it: while [wanted] says so, or whatever happens when null.
  void join(bool Function()? wanted) {
    if (wanted == null) {
      _must = true;
    } else {
      _wanted.add(wanted);
    }
  }

  bool get isWanted => _must || _wanted.any((wanted) => wanted());

  /// Let go: who wants the cover now asks with a ticket of its own.
  bool get isDropped => _dropped;
}

/// Thrown to who asked for a cover with a `wanted` that said no when its turn
/// came. Not a failure: it is asked for again when it is looked at.
class ArtworkNotWanted implements Exception {
  const ArtworkNotWanted();
}
