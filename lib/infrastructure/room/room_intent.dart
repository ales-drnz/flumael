part of 'room_protocol.dart';

/// What a guest asks the host to do. Checked against the guest's
/// [RoomPermissions] by the host; a guest that is not allowed never sends
/// one (its controls are disabled), but the host does not trust that.
sealed class RoomIntent {
  const RoomIntent();

  /// The permission that allows it.
  bool allowedBy(RoomPermissions p);

  Map<String, dynamic> toJson();

  static RoomIntent? fromJson(Map<String, dynamic> j) {
    switch (j['op']) {
      case 'play':
        return const RoomPlay();
      case 'pause':
        return const RoomPause();
      case 'seek':
        final ms = wireInt(j['ms']);
        return ms == null ? null : RoomSeek(ms);
      case 'next':
        return const RoomNext();
      case 'prev':
        return const RoomPrevious();
      case 'jump':
        final k = j['k'];
        return k is String ? RoomJump(k) : null;
      case 'move':
        final k = j['k'];
        final to = wireInt(j['to']);
        return k is String && to != null ? RoomMove(k, to) : null;
      case 'remove':
        final k = j['k'];
        return k is String ? RoomRemove(k) : null;
      case 'clear':
        return const RoomClearUpcoming();
      case 'add':
        final list = _ids(j['ids']);
        return list.isEmpty ? null : RoomAdd(list);
      case 'addNext':
        final list = _ids(j['ids']);
        return list.isEmpty ? null : RoomAddNext(list);
      case 'playNow':
        final list = _ids(j['ids']);
        return list.isEmpty ? null : RoomPlayNow(list);
      case 'shuffle':
        return RoomShuffle(j['on'] == true);
      case 'repeat':
        return const RoomCycleRepeat();
    }
    return null;
  }
}

class RoomPlay extends RoomIntent {
  const RoomPlay();
  @override
  bool allowedBy(RoomPermissions p) => p.control;
  @override
  Map<String, dynamic> toJson() => {'op': 'play'};
}

class RoomPause extends RoomIntent {
  const RoomPause();
  @override
  bool allowedBy(RoomPermissions p) => p.control;
  @override
  Map<String, dynamic> toJson() => {'op': 'pause'};
}

class RoomSeek extends RoomIntent {
  final int ms;
  const RoomSeek(this.ms);
  @override
  bool allowedBy(RoomPermissions p) => p.control;
  @override
  Map<String, dynamic> toJson() => {'op': 'seek', 'ms': ms};
}

class RoomNext extends RoomIntent {
  const RoomNext();
  @override
  bool allowedBy(RoomPermissions p) => p.control;
  @override
  Map<String, dynamic> toJson() => {'op': 'next'};
}

class RoomPrevious extends RoomIntent {
  const RoomPrevious();
  @override
  bool allowedBy(RoomPermissions p) => p.control;
  @override
  Map<String, dynamic> toJson() => {'op': 'prev'};
}

/// Play the entry [key] now.
class RoomJump extends RoomIntent {
  final String key;
  const RoomJump(this.key);
  @override
  bool allowedBy(RoomPermissions p) => p.control;
  @override
  Map<String, dynamic> toJson() => {'op': 'jump', 'k': key};
}

/// Move the entry [key] so it ends up at index [to] of the queue as it
/// will be after the move.
class RoomMove extends RoomIntent {
  final String key;
  final int to;
  const RoomMove(this.key, this.to);
  @override
  bool allowedBy(RoomPermissions p) => p.queue;
  @override
  Map<String, dynamic> toJson() => {'op': 'move', 'k': key, 'to': to};
}

class RoomRemove extends RoomIntent {
  final String key;
  const RoomRemove(this.key);
  @override
  bool allowedBy(RoomPermissions p) => p.queue;
  @override
  Map<String, dynamic> toJson() => {'op': 'remove', 'k': key};
}

class RoomClearUpcoming extends RoomIntent {
  const RoomClearUpcoming();
  @override
  bool allowedBy(RoomPermissions p) => p.queue;
  @override
  Map<String, dynamic> toJson() => {'op': 'clear'};
}

/// Append the host's tracks [itemIds] (from a search of the host's
/// library) to the end of the queue.
class RoomAdd extends RoomIntent {
  final List<String> itemIds;
  const RoomAdd(this.itemIds);
  @override
  bool allowedBy(RoomPermissions p) => p.add;
  @override
  Map<String, dynamic> toJson() => {'op': 'add', 'ids': itemIds};
}

/// Put the host's tracks [itemIds] right after the one playing ("Play
/// next"). Room mode; an older host ignores it.
class RoomAddNext extends RoomIntent {
  final List<String> itemIds;
  const RoomAddNext(this.itemIds);
  @override
  bool allowedBy(RoomPermissions p) => p.add;
  @override
  Map<String, dynamic> toJson() => {'op': 'addNext', 'ids': itemIds};
}

/// Play the host's tracks [itemIds] now: right after the one playing, and
/// skip to the first of them. Changes what everyone hears, so it takes the
/// control permission. Room mode; an older host ignores it.
class RoomPlayNow extends RoomIntent {
  final List<String> itemIds;
  const RoomPlayNow(this.itemIds);
  @override
  bool allowedBy(RoomPermissions p) => p.control;
  @override
  Map<String, dynamic> toJson() => {'op': 'playNow', 'ids': itemIds};
}

class RoomShuffle extends RoomIntent {
  final bool on;
  const RoomShuffle(this.on);
  @override
  bool allowedBy(RoomPermissions p) => p.control;
  @override
  Map<String, dynamic> toJson() => {'op': 'shuffle', 'on': on};
}

class RoomCycleRepeat extends RoomIntent {
  const RoomCycleRepeat();
  @override
  bool allowedBy(RoomPermissions p) => p.control;
  @override
  Map<String, dynamic> toJson() => {'op': 'repeat'};
}

List<String> _ids(Object? ids) =>
    ids is List ? ids.whereType<String>().take(500).toList() : const [];
