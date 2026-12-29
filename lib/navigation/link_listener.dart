import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/player/room/room_host.dart';
import 'package:flumael/player/room/room_notices.dart';
import 'package:flumael/shared/services/app_links.dart';
import 'package:flumael/views/friends/add_friend_sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens a `flumael://` link: a friend's on the page that adds one, a room's on
/// the player's page that joins one, each with the link in its field. What
/// comes next is the user's to do.
class LinkListener extends ConsumerStatefulWidget {
  final Widget child;

  const LinkListener({super.key, required this.child});

  @override
  ConsumerState<LinkListener> createState() => _LinkListenerState();
}

class _LinkListenerState extends ConsumerState<LinkListener> {
  late final AppLinks _links = ref.read(appLinksProvider);

  /// The page to add a friend is open from a link: another does not go on top.
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    // The pages are there to open over once the first frame is.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _links.listen(_open);
    });
  }

  @override
  void dispose() {
    _links.stop();
    super.dispose();
  }

  Future<void> _open(AppLink link) async {
    if (!mounted) return;
    switch (link.kind) {
      case AppLinkKind.friend:
        if (_adding) return;
        _adding = true;
        await showAddFriendSheet(context, link: link.text);
        _adding = false;
      case AppLinkKind.join:
        // In a room, its page says so: that one is left first.
        if (ref.read(roomHostProvider) == null &&
            ref.read(roomGuestProvider) == null) {
          ref.read(roomLinkProvider.notifier).ask(link.text);
        }
        requestPlayerView(PlayerView.room);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
