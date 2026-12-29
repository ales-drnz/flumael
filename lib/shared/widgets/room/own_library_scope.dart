import 'package:flumael/player/room/room_library.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Marks a part of the app that always shows the user's own things,
/// whichever library is being browsed — the Download tab, Settings. Inside
/// it room mode changes nothing: a play is the user's own (and leaves the
/// room, once confirmed), the menus are the usual ones.
class OwnLibraryScope extends InheritedWidget {
  const OwnLibraryScope({super.key, required super.child});

  static bool isOwn(BuildContext context) =>
      context.getInheritedWidgetOfExactType<OwnLibraryScope>() != null;

  @override
  bool updateShouldNotify(OwnLibraryScope oldWidget) => false;
}

/// The room host's library, when what [context] shows comes from it (room
/// mode, outside an [OwnLibraryScope]) — for `build`.
RoomBrowse? watchHostLibrary(BuildContext context, WidgetRef ref) {
  if (OwnLibraryScope.isOwn(context)) return null;
  return ref.watch(activeRoomLibraryProvider);
}

/// [watchHostLibrary] for callbacks and menu builders.
RoomBrowse? readHostLibrary(BuildContext context, WidgetRef ref) {
  if (OwnLibraryScope.isOwn(context)) return null;
  return ref.read(activeRoomLibraryProvider);
}
