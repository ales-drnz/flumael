import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flutter/foundation.dart';

/// What the open player shows: the cover, or one of its pages. [room] is the
/// "Together" page: the room this device is in, or the ways into one.
enum PlayerView { cover, lyrics, queue, info, room }

/// Asks the shell to open the player on a view — from anywhere: a room made
/// or joined opens on its page. The shell (`AppNavigation`) listens.
final ValueNotifier<PlayerView?> playerViewRequests = ValueNotifier(null);

void requestPlayerView(PlayerView view) {
  if (view != PlayerView.info) infoTrack.value = null;
  // Null first, so the same view asked for twice still notifies.
  playerViewRequests.value = null;
  playerViewRequests.value = view;
}

/// A song whose details the player's Info page shows though it is not the one
/// playing.
@immutable
class InfoTrack {
  final MediaEntity track;
  final bool downloaded;

  /// Of the room host's library: its ids are the host's.
  final bool hostLibrary;

  const InfoTrack(
    this.track, {
    this.downloaded = false,
    this.hostLibrary = false,
  });
}

/// The one the Info page is about; null for what is playing. Let go when the
/// player shows another page.
final ValueNotifier<InfoTrack?> infoTrack = ValueNotifier(null);

/// Asks for the Info page on [about].
void requestTrackInfo(InfoTrack about) {
  infoTrack.value = about;
  requestPlayerView(PlayerView.info);
}
