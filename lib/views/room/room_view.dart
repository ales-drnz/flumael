import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/views/room/room_guest_view.dart';
import 'package:flumael/views/room/room_host_view.dart';
import 'package:flumael/views/room/room_join_view.dart';
import 'package:flumael/views/room/room_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The player's Together page: the room this device hosts, or the one it is a
/// guest in, or the ways into one. One gives way to the next as a section
/// does.
class RoomView extends ConsumerWidget {
  const RoomView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hosting = ref.watch(roomHostProvider.select((s) => s != null));
    final guest = ref.watch(
      roomGuestProvider.select((s) => s?.joined ?? false),
    );
    return Padding(
      // The keyboard stands over the player: the page ends above it.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SectionChange(
        of: (hosting, guest && !hosting),
        place: hosting || guest ? 1 : 0,
        child: hosting
            ? const RoomPage(child: RoomHostView())
            : guest
            ? const RoomPage(child: RoomGuestView())
            : const RoomJoinView(),
      ),
    );
  }
}
