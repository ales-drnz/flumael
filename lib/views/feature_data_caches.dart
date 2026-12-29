import 'package:flumael/shared/providers/cache_invalidation.dart';
import 'package:flumael/views/home/for_you/for_you_providers.dart';
import 'package:flumael/views/home/providers/home_providers.dart';

/// Hands Home's and For You's caches to [FeatureDataCaches], so that
/// [invalidateMusicDataCaches] — called from `MusicServiceController`,
/// which may not import `lib/views` — clears them too. Idempotent; runs
/// from `main()`.
void registerFeatureDataCaches() {
  // Home — data of its sections. Also refreshed by a library change heard
  // from the server (`FeatureDataCaches.live`).
  FeatureDataCaches.registerLive([
    recentlyAddedAlbumsProvider,
    favoriteAlbumsProvider,
    favoriteArtistsProvider,
    mostPlayedSongsProvider,
    recentlyPlayedSongsProvider,
    genreListProvider,
  ]);
  FeatureDataCaches.register([
    // For You — the whole feed is one provider, because the dedup ledger
    // requires every mix to be chosen against the same running record. The
    // taste profile goes with it: it is derived from the listening log, which
    // a re-index or a refresh may have changed underneath us.
    savedForYouFeedProvider,
    forYouFeedProvider,
    tasteProfileProvider,
    forYouCardsProvider,
    forYouMixByIdProvider,
  ]);
}

/// [invalidateMusicDataCaches] for the features' side: registers their
/// caches first, so it clears them even where `main()` never ran (tests).
void invalidateAllMusicDataCaches(InvalidateFn invalidate) {
  registerFeatureDataCaches();
  invalidateMusicDataCaches(invalidate);
}
