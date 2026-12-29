import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/audio/services/playable_track_factory.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A [PlayableTrackFactory] for the user's own server in use now, with the
/// playback settings and the download index of this moment.
///
/// `PlayerController` builds every queue with it; a listening room's guest
/// rebuilds its own queue with it when it leaves (the tracks it put aside
/// on joining carry stream URLs — Plex transcode sessions — that did not
/// survive the room).
Future<PlayableTrackFactory> ownTrackFactory(Ref ref) async {
  final downloadService = ref.read(downloadServiceProvider.notifier);
  final settings = ref.read(playbackSettingsControllerProvider);
  return PlayableTrackFactory(
    service: ref.read(ownMusicServiceProvider),
    serverId: ref.read(ownServerIdProvider),
    wifiQuality: settings.wifiQuality,
    mobileQuality: settings.mobileQuality,
    transcodingBitrate: settings.transcodingBitrate,
    transcodingCodec: settings.transcodingCodec,
    isMobile: await isOnMobileData(),
    isDownloaded: downloadService.isDownloaded,
    localPath: downloadService.getLocalPath,
    savedTrack: downloadService.savedTrack,
  );
}

/// [ownTrackFactory] behind a provider, so a test can hand in its own
/// factory (the real one reads the download index, the playback settings
/// and the network type).
final ownTrackFactoryProvider =
    Provider<Future<PlayableTrackFactory> Function()>(
      (ref) =>
          () => ownTrackFactory(ref),
    );
