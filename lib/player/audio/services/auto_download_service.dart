import 'dart:async';

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/downloads/download_transfer.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/storage/cache_settings_provider.dart';
import 'package:flumael/infrastructure/storage/songs_in_use.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/audio/services/playback_reporter.dart';
import 'package:flumael/player/providers/replaced_queue.dart';
import 'package:flumael/player/services/queue_state_store.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells the storage which songs are in a queue: the one that plays, the one
/// Play took the place of, and those each server has on disk for its next time.
void initSongsInUse(Ref ref) {
  Iterable<DownloadKey> keysOf(List<PlayableTrack> tracks) => [
    for (final t in tracks)
      if (t.room == null)
        if (t.serverId ?? ref.read(ownServerIdProvider) case final server?)
          (serverId: server, itemId: t.itemId),
  ];
  final service = ref.read(playbackServiceProvider);
  final saved = QueueStateStore();
  final songs = ref.read(songsInUseProvider);
  ref
    ..onDispose(
      songs.register(
        () => keysOf([
          ...service.queue.value,
          ...?ref.read(replacedQueueProvider)?.tracks,
        ]),
      ),
    )
    ..onDispose(
      songs.registerSaved(
        (server) async => [
          for (final t
              in (await saved.load(server))?.tracks ?? const <MediaEntity>[])
            (serverId: server, itemId: t.id),
        ],
      ),
    );
}

/// Saves the songs listened to, where the user has given them room.
void initAutoDownloadService(Ref ref) {
  final service = ref.read(playbackServiceProvider);
  final saver = AutoSaver(
    current: service.current.stream,
    initial: service.current.value,
    audible: service.snapshot.stream.map((s) => s.playing).distinct(),
    save: (track, {required stillHeard}) =>
        _save(ref, track, stillHeard: stillHeard),
  );
  ref.onDispose(saver.dispose);
}

Future<void> _save(
  Ref ref,
  PlayableTrack track, {
  required bool Function() stillHeard,
}) async {
  // A listening room's track belongs to the host's library, and one
  // queued before a server switch to the previous server.
  if (!track.isFromOwnServer(ref.read(ownServerIdProvider))) return;

  // An indexed library's files are read directly (a folder, a share):
  // no download on play.
  final musicService = ref.read(ownMusicServiceProvider);
  if (musicService.capabilities.indexed) return;

  if (ref.read(autoSaveGbProvider) == 0) return;
  // Never on mobile data, the question to the server included.
  if (await ref.read(deviceNetworkProvider).onMobileData()) return;
  if (!ref.mounted) return;

  final downloads = ref.read(downloadServiceProvider.notifier);
  if (await downloads.isDownloaded(track.itemId) || !stillHeard()) return;
  try {
    final item = await musicService.getItem(track.itemId);
    if (item != null && stillHeard()) {
      await downloads.downloadAutomatically(item);
    }
  } catch (e, s) {
    ErrorReporter.reportOnce(
      e,
      s,
      source: 'downloads',
      key: 'auto-download',
      context: 'fetching ${track.itemId} for auto-download',
    );
  }
}

/// Says which songs are to be saved: those that sounded for
/// [minimumMeaningfulPlay], one at a time. What is skipped before that never
/// is, nor what is left while it waits for the one being saved.
class AutoSaver {
  AutoSaver({
    required Stream<PlayableTrack?> current,
    required Stream<bool> audible,
    required Future<void> Function(
      PlayableTrack track, {
      required bool Function() stillHeard,
    })
    save,
    PlayableTrack? initial,
  }) : _save = save,
       _track = initial {
    _subs
      ..add(current.listen(_onCurrent))
      ..add(audible.listen(_onAudible));
  }

  final Future<void> Function(
    PlayableTrack track, {
    required bool Function() stillHeard,
  })
  _save;
  final List<StreamSubscription<Object?>> _subs = [];

  PlayableTrack? _track;
  bool _audible = false;

  /// Counts the seconds in which [_track] sounded.
  Timer? _clock;
  int _seconds = 0;
  bool _heard = false;

  bool _saving = false;
  bool _disposed = false;

  void _onCurrent(PlayableTrack? track) {
    // A patch of the same entry (lyrics, artwork) is no other track.
    final same = track?.id == _track?.id;
    _track = track;
    if (same) return;
    _seconds = 0;
    _heard = false;
    _count();
  }

  void _onAudible(bool audible) {
    _audible = audible;
    _count();
  }

  void _count() {
    _clock?.cancel();
    _clock = null;
    if (!_audible || _heard || _track == null) return;
    _clock = Timer.periodic(const Duration(seconds: 1), (clock) {
      if (++_seconds < minimumMeaningfulPlay.inSeconds) return;
      clock.cancel();
      _heard = true;
      unawaited(_saveHeard());
    });
  }

  Future<void> _saveHeard() async {
    if (_saving) return;
    _saving = true;
    try {
      // What was heard meanwhile, if it is still there.
      String? last;
      while (!_disposed && _heard && _track!.id != last) {
        final track = _track!;
        last = track.id;
        await _save(
          track,
          stillHeard: () => !_disposed && _track?.id == track.id,
        );
      }
    } finally {
      _saving = false;
    }
  }

  void dispose() {
    _disposed = true;
    _clock?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
  }
}
