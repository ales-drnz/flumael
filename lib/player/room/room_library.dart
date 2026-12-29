import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_library_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Room mode: a guest browses the room host's library as if it were its
/// own. What this device can browse of it, while it can.
@immutable
class RoomBrowse {
  /// The library's virtual server id: the room's artwork namespace (a
  /// UUID), never persisted and never a registered server.
  final String serverId;
  final RoomLibraryService service;

  /// The host: "{hostName}'s library", its avatar.
  final String hostName;
  final int hostColor;

  /// Whether the host shares its playlists too.
  final bool playlists;

  const RoomBrowse({
    required this.serverId,
    required this.service,
    required this.hostName,
    required this.hostColor,
    required this.playlists,
  });

  @override
  bool operator ==(Object other) =>
      other is RoomBrowse &&
      other.serverId == serverId &&
      identical(other.service, service) &&
      other.hostName == hostName &&
      other.hostColor == hostColor &&
      other.playlists == playlists;

  @override
  int get hashCode =>
      Object.hash(serverId, service, hostName, hostColor, playlists);
}

/// The room host's library, when this device is a guest in a room whose host
/// lets its guests browse, whichever library the user picked. Null otherwise:
/// not in a room, a host that knows no room mode (no `caps`), or browsing
/// turned off by the host (the add sheet takes over).
final roomBrowseProvider = Provider<RoomBrowse?>((ref) {
  final v = ref.watch(
    roomGuestProvider.select((s) {
      if (s == null || !s.joined || s.library == null) return null;
      // The host's live setting wins over what `caps` said at the door.
      final share = s.room?.library ?? s.library!.share;
      if (!share.browse) return null;
      return (
        name: s.host?.name ?? '',
        color: s.host?.color ?? 0,
        playlists: share.playlists,
      );
    }),
  );
  if (v == null) return null;
  final service = ref.read(roomGuestProvider.notifier).libraryService;
  if (service == null) return null;
  return RoomBrowse(
    serverId: service.serverId,
    service: service,
    hostName: v.name,
    hostColor: v.color,
    playlists: v.playlists,
  );
});

/// Whether the artist and the album of a track of the room whose library is
/// [roomServerId] can be opened: their ids are the host's, so only while it is
/// the host's library this device browses.
final roomPagesOpenProvider = Provider.autoDispose.family<bool, String>(
  (ref, roomServerId) =>
      ref.watch(activeRoomLibraryProvider)?.serverId == roomServerId,
);

/// Which library a guest in room mode is browsing.
enum LibrarySource {
  /// The host's: what is chosen goes into the room.
  host,

  /// The user's own: browse only — playing from it leaves the room.
  own,
}

/// The guest's choice between the host's library and its own (the top
/// bar's switch), for the room it was made in: every new room starts on
/// the host's library. A room is told apart by its library service, which
/// `RoomGuest` makes anew on each join.
class RoomLibraryMode
    extends Notifier<({RoomLibraryService? room, LibrarySource source})> {
  @override
  ({RoomLibraryService? room, LibrarySource source}) build() =>
      (room: null, source: LibrarySource.host);

  void select(LibrarySource source) =>
      state = (room: ref.read(roomBrowseProvider)?.service, source: source);
}

final roomLibraryModeProvider =
    NotifierProvider<
      RoomLibraryMode,
      ({RoomLibraryService? room, LibrarySource source})
    >(RoomLibraryMode.new);

/// Which library the guest is browsing in the room it is in now (the host's
/// until it picks its own).
final roomLibrarySourceProvider = Provider<LibrarySource>((ref) {
  final browse = ref.watch(roomBrowseProvider);
  final mode = ref.watch(roomLibraryModeProvider);
  if (browse == null || !identical(mode.room, browse.service)) {
    return LibrarySource.host;
  }
  return mode.source;
});

/// The room host's library while the app browses it (room mode on, the
/// host's library picked) — what `musicServiceProvider` and
/// `currentServerIdProvider` stand for then. Null otherwise.
final activeRoomLibraryProvider = Provider<RoomBrowse?>((ref) {
  final browse = ref.watch(roomBrowseProvider);
  if (browse == null) return null;
  return ref.watch(roomLibrarySourceProvider) == LibrarySource.host
      ? browse
      : null;
});
