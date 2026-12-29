import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/servers/shared/database/local_music_database.dart';
import 'package:flumael/player/services/play_event_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'play_event_providers.g.dart';

/// The listening-log store, scoped to whichever server is active.
///
/// `keepAlive` because the store is written from the track-change path and
/// re-allocating it there would reset the write counters that drive retention
/// and the feed's revision nudge.
///
/// Note it reads the server id through a **callback** rather than watching
/// `ownServerIdProvider`: watching would rebuild the store (and drop those
/// counters) on every server switch, while the callback lets a single
/// long-lived store follow the active server. The store's `reset()` is what
/// handles the switch, and the server-scoping rule is enforced inside every
/// query rather than by the provider's lifetime.
@Riverpod(keepAlive: true)
PlayEventStore playEventStore(Ref ref) {
  final db = ref.watch(localMusicDatabaseProvider);
  final store = PlayEventStore(db, () => ref.read(ownServerIdProvider));

  // The write counters mean "how much has happened since we last pruned /
  // nudged the feed", and that question restarts with a new server. Same
  // listen-and-reset shape `DownloadService` uses for its snapshot store.
  ref.listen(ownServerIdProvider, (previous, next) {
    if (previous == next) return;
    store.reset();
  });

  return store;
}

/// Monotonic counter bumped once per listening *session*, not per track.
///
/// The For You feed includes this in its freshness key. Rebuilding the whole
/// feed after every single track would be both wasteful (it costs server
/// round-trips) and disorienting — the cards would reshuffle under the user's
/// thumb. `PlayEventStore.revisionEvery` sets the granularity.
@Riverpod(keepAlive: true)
class PlayEventRevision extends _$PlayEventRevision {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}
