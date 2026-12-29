import 'package:flumael/infrastructure/domain/service_roles.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Triggers lazy metadata extraction (genre, sample rate, bit depth, etc.)
/// when a track starts playing on local/samba servers.
void initLazyMetadataService(Ref ref) {
  String? lastTrackId;

  final subscription = ref.read(playbackServiceProvider).current.stream.listen((
    track,
  ) async {
    // A listening room's track belongs to the host's library, and one
    // queued before a server switch to the previous server.
    if (track == null ||
        !track.isFromOwnServer(ref.read(ownServerIdProvider))) {
      return;
    }

    final trackId = track.itemId;
    if (trackId == lastTrackId) return;
    lastTrackId = trackId;

    final Object musicService = ref.read(ownMusicServiceProvider);
    if (musicService is! IndexedLibrary) return;

    try {
      await musicService.enrichTrack(trackId);
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'metadata',
        key: 'enrich',
        context: 'reading the tags of $trackId',
      );
    }
  });

  ref.onDispose(() {
    subscription.cancel();
  });
}
