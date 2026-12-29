import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/room/room_guest_view.dart';
import 'package:flumael/views/room/room_host_view.dart';
import 'package:flumael/views/room/room_join_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The player's Together page: the room this device hosts, or the one it is a
/// guest in, or the ways into one.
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
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: PageInset.of(context),
          vertical: FlumaelTokens.titleGap,
        ),
        children: [
          if (hosting)
            const RoomHostView()
          else if (guest)
            const RoomGuestView()
          else
            const RoomJoinView(),
        ],
      ),
    );
  }
}
