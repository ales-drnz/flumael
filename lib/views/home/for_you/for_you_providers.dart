import 'dart:async';

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/for_you/candidate_harvester.dart';
import 'package:flumael/infrastructure/for_you/feed_builder.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed_store.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_profile.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/player/providers/play_event_providers.dart';
import 'package:flumael/shared/providers/taste_answers_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'for_you_providers.g.dart';

/// Sidecar store for the persisted feed. See [ForYouFeedStore] for the
/// server-scoping contract.
@Riverpod(keepAlive: true)
ForYouFeedStore forYouFeedStore(Ref ref) {
  final store = ForYouFeedStore(() => ref.read(ownServerIdProvider));
  ref.listen(ownServerIdProvider, (previous, next) {
    if (previous == next) return;
    store.reset();
  });
  return store;
}

/// What the listener said they like: the answers of the first run and, where
/// the Library has only what they choose, what is in it. With it goes what
/// tells one set from another for the feed: a Library counts anew when it has
/// doubled, not at each album.
@Riverpod(keepAlive: true)
Future<(TasteAnswers, String)> tasteSaid(Ref ref) async {
  final doubled = ref.watch(
    collectionProvider.select(
      (c) => c.on && c.loaded ? c.pieces.length.bitLength : 0,
    ),
  );
  final answers = await ref.watch(tasteAnswersControllerProvider.future);
  if (doubled == 0) return (answers, answers.signature);
  return (
    answers.withPieces(ref.read(collectionProvider).pieces),
    '${answers.signature} c:$doubled',
  );
}

/// The user's taste, derived from the local listening log and, while that is
/// young, from what they said they like.
///
/// Rebuilds when the log crosses a revision boundary (once per listening
/// session, not per track) or when the active server changes.
@Riverpod(keepAlive: true)
Future<TasteProfile> tasteProfile(Ref ref) async {
  ref.watch(ownServerIdProvider);
  ref.watch(playEventRevisionProvider);

  final store = ref.watch(playEventStoreProvider);
  final (answers, _) = await ref.watch(tasteSaidProvider.future);
  final events = await store.recentEvents();
  return TasteProfile.fromEvents(events, answers: answers);
}

/// The mixes kept from before, null when there are none. Read from the disk in
/// a moment: Home shows them while the day's are on their way.
@Riverpod(keepAlive: true)
Future<ForYouFeed?> savedForYouFeed(Ref ref) {
  ref.watch(ownServerIdProvider);
  return ref.watch(forYouFeedStoreProvider).load();
}

/// The day's mixes.
///
/// Built once a day, on the first occasion after four in the morning, and
/// kept on disk: the same all day, offline too. While the log is young it is
/// also built again each time the listens have doubled
/// ([ForYouFeed.isFreshFor]), and at once when the answers of the first run
/// change. Nothing has to be pressed: while what is shown is not today's,
/// because the server did not answer, it is tried again every quarter of an
/// hour and whenever the device is back on a network.
@Riverpod(keepAlive: true)
Future<ForYouFeed> forYouFeed(Ref ref) async {
  final serverId = ref.watch(ownServerIdProvider);
  if (serverId == null) return ForYouFeed.empty;

  // Every dozen listens: an occasion to look, not to build.
  ref.watch(playEventRevisionProvider);
  final now = DateTime.now();
  final day = ForYouFeed.dayOf(now);
  // An app left open gets the new day's mixes by itself. It looks at the
  // clock now and then: one long timer stands still while a laptop sleeps.
  var ofToday = true;
  final clock = Timer.periodic(const Duration(minutes: 15), (_) {
    if (!ofToday || ForYouFeed.dayOf(DateTime.now()) != day) {
      ref.invalidateSelf();
    }
  });
  StreamSubscription<void>? connections;
  ref.onDispose(() {
    clock.cancel();
    unawaited(connections?.cancel());
  });
  void tryAgain() {
    if (!ref.mounted) return;
    ofToday = false;
    connections = ref
        .read(deviceNetworkProvider)
        .connections
        .listen(
          (_) => ref.invalidateSelf(),
          onError: (Object e, StackTrace s) => ErrorReporter.reportOnce(
            e,
            s,
            source: 'network',
            key: 'connections',
            context: 'waiting for a connection',
          ),
        );
  }

  final service = ref.watch(ownMusicServiceProvider);
  final store = ref.watch(forYouFeedStoreProvider);
  final log = ref.watch(playEventStoreProvider);
  final (answers, signature) = await ref.watch(tasteSaidProvider.future);
  final listens = await log.countEvents();
  final saved = await store.load();
  if (saved != null &&
      saved.isFreshFor(
        serverId: serverId,
        day: day,
        listens: listens,
        answers: signature,
      )) {
    return saved;
  }

  final harvester = CandidateHarvester(service);
  final mixes = await buildMixes(
    harvester: harvester,
    events: await log.recentEvents(),
    serverId: serverId,
    day: day,
    now: now,
    answers: answers,
  );
  debugPrint(
    'forYouFeed: ${mixes.length} mixes in ${harvester.requestCount} requests',
  );

  // A server that mostly did not answer: what is saved is better, and what
  // came out is not the day's. One artist that fails every time must not stop
  // the mixes for good, so a few failures are let through.
  final answered = harvester.failures * 2 <= harvester.requestCount;
  if (!answered) tryAgain();
  if (saved != null && (mixes.isEmpty || !answered)) return saved;
  final feed = ForYouFeed(
    mixes: mixes,
    serverId: serverId,
    day: answered ? day : 0,
    listens: listens,
    answers: signature,
  );
  if (mixes.isNotEmpty) await store.save(feed);
  return feed;
}

/// The mixes in sight: the day's or, while those are being made, the ones
/// kept from before.
@riverpod
ForYouFeed? forYouShown(Ref ref) {
  final server = ref.watch(ownServerIdProvider);
  final feed = ref.watch(forYouFeedProvider);
  // A provider that is built again keeps its last value: after a change of
  // server, the mixes of the one before.
  if (feed.value case final today?
      when !feed.isLoading || server == null || today.serverId == server) {
    return today;
  }
  final saved = ref.watch(savedForYouFeedProvider).value;
  return saved?.serverId == server ? saved : null;
}

/// Whether the first mixes ever are being made: a wait of its own, longer
/// than reading a file.
@riverpod
bool forYouFirstBuild(Ref ref) {
  final saved = ref.watch(savedForYouFeedProvider);
  return ref.watch(forYouFeedProvider).isLoading &&
      !saved.isLoading &&
      ref.watch(forYouShownProvider) == null;
}

// Generated providers have no `.select()`, so the two below stand in for it:
// each returns an object taken straight off the feed. An unchanged feed yields
// an identical instance, and consumers don't rebuild.

/// What the stage shows of each mix.
@riverpod
List<ForYouMixResult> forYouCards(Ref ref) =>
    ref.watch(forYouShownProvider)?.mixes ?? const <ForYouMixResult>[];

/// One mix, for the detail screen. Watching this rather than the feed keeps
/// an open detail screen from rebuilding when an unrelated mix changes.
@riverpod
ForYouMixResult? forYouMixById(Ref ref, String mixId) =>
    ref.watch(forYouShownProvider)?.mixById(mixId);
